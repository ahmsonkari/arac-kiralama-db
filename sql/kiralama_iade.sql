-- kiralama_iade.sql : Fiyat fonksiyonu, kiralama, iade, iptal ve ödeme yordamları
-- Sorumlu: Esma (kiralama ve iade akışı), Muhammed (fiyat hesabı)
-- ====================================================================
USE arac_kiralama;
GO

-- Fiyat = günlük ücret x gün + (şubeler farklıysa) tek yön ücreti
-- Aynı gün iade 1 gün sayılır. Araç, tarife yoksa ya da tarih hatalıysa NULL döner.
CREATE OR ALTER FUNCTION dbo.fn_fiyat_hesapla (
    @arac_id INT, @alis_sube_id INT, @iade_sube_id INT,
    @baslangic DATE, @bitis DATE
)
RETURNS DECIMAL(10,2)
AS
BEGIN
    DECLARE @gunluk DECIMAL(10,2), @ek DECIMAL(10,2) = 0, @gun INT;

    IF @bitis < @baslangic RETURN NULL;

    SELECT @gunluk = c.gunluk_ucret
    FROM arac a JOIN arac_sinifi c ON c.sinif_id = a.sinif_id
    WHERE a.arac_id = @arac_id;

    SET @gun = DATEDIFF(DAY, @baslangic, @bitis);
    IF @gun = 0 SET @gun = 1;

    IF @alis_sube_id <> @iade_sube_id
        SET @ek = (SELECT ek_ucret FROM tek_yon_ucreti
                   WHERE kaynak_sube_id = @alis_sube_id
                     AND hedef_sube_id = @iade_sube_id);

    RETURN @gunluk * @gun + @ek;
END;
GO

-- 1. Kiralama açar, peşinatı kaydeder, aracı KIRADA yapar. Hepsi tek transaction.
CREATE OR ALTER PROCEDURE usp_kiralama_olustur
    @musteri_id INT, @arac_id INT, @iade_sube_id INT,
    @baslangic DATE, @bitis DATE,
    @pesinat DECIMAL(10,2) = NULL, @odeme_turu VARCHAR(20) = 'KART',
    @kiralama_id INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @sube INT, @durum VARCHAR(20), @km INT, @ucret DECIMAL(10,2);

    BEGIN TRY
        BEGIN TRANSACTION;

        IF @baslangic IS NULL OR @bitis IS NULL OR @bitis < @baslangic
            THROW 50010, N'Bitiş tarihi başlangıç tarihinden önce olamaz.', 1;

        -- UPDLOCK: iki kişi aynı aracı aynı anda kiralayamasın.
        SELECT @sube = mevcut_sube_id, @durum = durum, @km = km
        FROM arac WITH (UPDLOCK, HOLDLOCK)
        WHERE arac_id = @arac_id;

        IF @durum IS NULL
            THROW 50011, N'Araç bulunamadı.', 1;
        IF @durum <> 'MUSAIT'
            THROW 50012, N'Araç kiralama için müsait değil.', 1;

        SET @ucret = dbo.fn_fiyat_hesapla(@arac_id, @sube, @iade_sube_id, @baslangic, @bitis);
        IF @ucret IS NULL
            THROW 50013, N'Bu şube çifti için tek yön ücreti tanımlı değil.', 1;
        IF @pesinat > @ucret
            THROW 50014, N'Peşinat toplam ücretten büyük olamaz.', 1;

        INSERT INTO kiralama (musteri_id, arac_id, alis_sube_id, iade_sube_id,
                              baslangic_tarihi, bitis_tarihi, baslangic_km, toplam_ucret)
        VALUES (@musteri_id, @arac_id, @sube, @iade_sube_id,
                @baslangic, @bitis, @km, @ucret);
        SET @kiralama_id = SCOPE_IDENTITY();

        UPDATE arac SET durum = 'KIRADA' WHERE arac_id = @arac_id;

        IF @pesinat IS NOT NULL
            INSERT INTO odeme (kiralama_id, tutar, odeme_turu)
            VALUES (@kiralama_id, @pesinat, @odeme_turu);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        SET @kiralama_id = NULL;
        THROW;
    END CATCH;
END;
GO

-- 2. Kiralamayı tamamlar. Araç ve hareket kaydını tetikleyici günceller.
CREATE OR ALTER PROCEDURE usp_kiralama_iade
    @kiralama_id INT, @iade_tarihi DATE, @bitis_km INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @durum VARCHAR(20), @bas_km INT, @bas_tarih DATE;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @durum = durum, @bas_km = baslangic_km, @bas_tarih = baslangic_tarihi
        FROM kiralama WITH (UPDLOCK, HOLDLOCK)
        WHERE kiralama_id = @kiralama_id;

        IF @durum IS NULL
            THROW 50020, N'Kiralama kaydı bulunamadı.', 1;
        IF @durum <> 'AKTIF'
            THROW 50021, N'Sadece aktif kiralama iade edilebilir.', 1;
        IF @iade_tarihi IS NULL OR @iade_tarihi < @bas_tarih
            THROW 50022, N'İade tarihi başlangıç tarihinden önce olamaz.', 1;
        IF @bitis_km IS NULL OR @bitis_km < @bas_km
            THROW 50023, N'İade kilometresi başlangıç kilometresinden küçük olamaz.', 1;

        UPDATE kiralama
        SET gercek_iade_tarihi = @iade_tarihi, bitis_km = @bitis_km, durum = 'TAMAMLANDI'
        WHERE kiralama_id = @kiralama_id;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- 3. Henüz ödemesi alınmamış aktif kiralamayı iptal eder, aracı serbest bırakır.
CREATE OR ALTER PROCEDURE usp_kiralama_iptal
    @kiralama_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @arac INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @arac = arac_id
        FROM kiralama WITH (UPDLOCK, HOLDLOCK)
        WHERE kiralama_id = @kiralama_id AND durum = 'AKTIF';

        IF @arac IS NULL
            THROW 50030, N'İptal edilebilecek aktif kiralama bulunamadı.', 1;
        IF EXISTS (SELECT 1 FROM odeme WHERE kiralama_id = @kiralama_id)
            THROW 50031, N'Ödemesi alınmış kiralama iptal edilemez.', 1;

        UPDATE kiralama SET durum = 'IPTAL' WHERE kiralama_id = @kiralama_id;
        UPDATE arac SET durum = 'MUSAIT' WHERE arac_id = @arac;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- 4. Ödeme ekler. Kalan borçtan fazlası alınamaz.
CREATE OR ALTER PROCEDURE usp_odeme_ekle
    @kiralama_id INT, @tutar DECIMAL(10,2), @odeme_turu VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @ucret DECIMAL(10,2), @odenen DECIMAL(10,2);

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @ucret = toplam_ucret
        FROM kiralama WITH (UPDLOCK, HOLDLOCK)
        WHERE kiralama_id = @kiralama_id AND durum <> 'IPTAL';

        IF @ucret IS NULL
            THROW 50040, N'Ödeme alınabilecek kiralama bulunamadı.', 1;

        SELECT @odenen = ISNULL(SUM(tutar), 0) FROM odeme WHERE kiralama_id = @kiralama_id;
        IF @tutar > @ucret - @odenen
            THROW 50041, N'Ödeme kalan borçtan büyük olamaz.', 1;

        INSERT INTO odeme (kiralama_id, tutar, odeme_turu)
        VALUES (@kiralama_id, @tutar, @odeme_turu);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO
