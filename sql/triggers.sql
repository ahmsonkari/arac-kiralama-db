-- triggers.sql : Tetikleyiciler
-- Sorumlu: Esma
-- SQL Server'da tetikleyici satır başına değil KOMUT başına çalışır. Bu yüzden
-- inserted / deleted tabloları küme olarak işlenir.
-- ====================================================================
USE arac_kiralama;
GO

-- 1. Aynı araca çakışan tarihlerde ikinci aktif kiralamayı engeller.
CREATE OR ALTER TRIGGER trg_kiralama_tarih_kontrol
ON kiralama
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN kiralama k
          ON k.arac_id = i.arac_id
         AND k.kiralama_id <> i.kiralama_id
         AND k.baslangic_tarihi <= i.bitis_tarihi
         AND k.bitis_tarihi >= i.baslangic_tarihi
        WHERE i.durum = 'AKTIF' AND k.durum = 'AKTIF'
    )
        -- Tetikleyicide THROW bütün işlemi geri aldırır.
        THROW 50001, N'Bu araç seçilen tarihlerde başka bir aktif kiralamaya ayrılmıştır.', 1;
END;
GO

-- 2. Kiralama TAMAMLANDI olunca hareket kaydı düşer; aracın şubesini, km'sini ve
--    durumunu günceller.
CREATE OR ALTER TRIGGER trg_iade_sonrasi_arac_guncelle
ON kiralama
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF NOT EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON d.kiralama_id = i.kiralama_id
        WHERE i.durum = 'TAMAMLANDI' AND d.durum <> 'TAMAMLANDI')
        RETURN;

    -- Önce hareket yazılır: aracın eski şubesi henüz değişmemiştir.
    INSERT INTO arac_hareket
        (arac_id, kaynak_sube_id, hedef_sube_id, hareket_tipi, kiralama_id, hareket_tarihi, km)
    SELECT i.arac_id, a.mevcut_sube_id, i.iade_sube_id, 'KIRALAMA_IADE',
           i.kiralama_id, i.gercek_iade_tarihi, i.bitis_km
    FROM inserted i
    JOIN deleted d ON d.kiralama_id = i.kiralama_id
    JOIN arac a    ON a.arac_id = i.arac_id
    WHERE i.durum = 'TAMAMLANDI' AND d.durum <> 'TAMAMLANDI';

    UPDATE a
    SET a.mevcut_sube_id = i.iade_sube_id,
        a.km             = i.bitis_km,
        a.durum          = 'MUSAIT'
    FROM arac a
    JOIN inserted i ON i.arac_id = a.arac_id
    JOIN deleted d  ON d.kiralama_id = i.kiralama_id
    WHERE i.durum = 'TAMAMLANDI' AND d.durum <> 'TAMAMLANDI';
END;
GO

-- 3. Araç kiralanınca şubedeki müsait sayı minimumun altına düştüyse, fazlası
--    olan başka bir şubeden otomatik transfer talebi açar.
CREATE OR ALTER TRIGGER trg_minimum_stok_transfer
ON arac
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    DECLARE @hedef INT, @sinif INT, @arac INT, @kaynak INT;

    DECLARE eksikler CURSOR LOCAL STATIC FOR
        SELECT DISTINCT v.sube_id, v.sinif_id
        FROM inserted i
        JOIN deleted d ON d.arac_id = i.arac_id
        JOIN vw_sube_stok_durumu v
          ON v.sube_id = i.mevcut_sube_id AND v.sinif_id = i.sinif_id
        WHERE i.durum = 'KIRADA' AND d.durum <> 'KIRADA' AND v.eksik > 0;

    OPEN eksikler;
    FETCH NEXT FROM eksikler INTO @hedef, @sinif;

    WHILE @@FETCH_STATUS = 0
    BEGIN
        SELECT @arac = NULL, @kaynak = NULL;

        SELECT TOP (1) @arac = a.arac_id, @kaynak = a.mevcut_sube_id
        FROM arac a
        JOIN vw_sube_stok_durumu f
          ON f.sube_id = a.mevcut_sube_id AND f.sinif_id = a.sinif_id
        WHERE a.sinif_id = @sinif
          AND a.durum = 'MUSAIT'
          AND a.mevcut_sube_id <> @hedef
          AND f.musait > f.minimum_adet          -- kaynak şube eksiğe düşmesin
        ORDER BY f.musait - f.minimum_adet DESC, a.km, a.arac_id;

        IF @arac IS NOT NULL
        BEGIN
            INSERT INTO transfer_talebi (arac_id, kaynak_sube_id, hedef_sube_id, olusturma_nedeni)
            VALUES (@arac, @kaynak, @hedef, 'OTOMATIK');

            UPDATE arac SET durum = 'TRANSFERDE' WHERE arac_id = @arac;
        END;

        FETCH NEXT FROM eksikler INTO @hedef, @sinif;
    END;

    CLOSE eksikler;
    DEALLOCATE eksikler;
END;
GO
