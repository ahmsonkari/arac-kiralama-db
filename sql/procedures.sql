-- procedures.sql : Transfer modülünün yordamları
-- Sorumlu: Muhammed (usp_transfer_tamamla: Esma)
-- ====================================================================
USE arac_kiralama;
GO

-- Boş park yeri = kapasite - şubede duran araçlar - gelmekte olan transferler
CREATE OR ALTER FUNCTION dbo.fn_sube_bos_park (@sube_id INT)
RETURNS INT
AS
BEGIN
    RETURN (
        SELECT s.park_kapasitesi
             - (SELECT COUNT(*) FROM arac a
                WHERE a.mevcut_sube_id = s.sube_id AND a.durum <> 'KIRADA')
             - (SELECT COUNT(*) FROM transfer_talebi t
                WHERE t.hedef_sube_id = s.sube_id AND t.durum IN ('BEKLIYOR', 'YOLDA'))
        FROM sube s WHERE s.sube_id = @sube_id);
END;
GO

-- 5. Transfer talebi açar ve aracı TRANSFERDE yapar.
CREATE OR ALTER PROCEDURE usp_transfer_olustur
    @arac_id INT, @hedef_sube_id INT,
    @neden VARCHAR(20) = 'MANUEL', @transfer_id INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @kaynak INT, @durum VARCHAR(20), @hedef INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @kaynak = mevcut_sube_id, @durum = durum
        FROM arac WITH (UPDLOCK, HOLDLOCK)
        WHERE arac_id = @arac_id;

        IF @durum IS NULL
            THROW 50050, N'Araç bulunamadı.', 1;
        IF @durum <> 'MUSAIT'
            THROW 50051, N'Sadece müsait araç transfer edilebilir.', 1;

        -- Hedef şube kilitlenir: iki işlem son park yerini birlikte almasın.
        SELECT @hedef = sube_id FROM sube WITH (UPDLOCK, HOLDLOCK)
        WHERE sube_id = @hedef_sube_id;

        IF @hedef IS NULL
            THROW 50052, N'Hedef şube bulunamadı.', 1;
        IF @kaynak = @hedef
            THROW 50053, N'Araç zaten hedef şubede.', 1;
        IF dbo.fn_sube_bos_park(@hedef) <= 0
            THROW 50054, N'Hedef şubede boş park yeri yok.', 1;

        INSERT INTO transfer_talebi (arac_id, kaynak_sube_id, hedef_sube_id, olusturma_nedeni)
        VALUES (@arac_id, @kaynak, @hedef, @neden);
        SET @transfer_id = SCOPE_IDENTITY();

        UPDATE arac SET durum = 'TRANSFERDE' WHERE arac_id = @arac_id;

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        SET @transfer_id = NULL;
        THROW;
    END CATCH;
END;
GO

-- 6. BEKLIYOR -> YOLDA
CREATE OR ALTER PROCEDURE usp_transfer_yola_cikar
    @transfer_id INT
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE transfer_talebi SET durum = 'YOLDA'
    WHERE transfer_id = @transfer_id AND durum = 'BEKLIYOR';

    IF @@ROWCOUNT = 0
        THROW 50060, N'Bekleyen transfer talebi bulunamadı.', 1;
END;
GO

-- 7. Transferi tamamlar: araç hedef şubeye geçer, hareket kaydı düşer.
CREATE OR ALTER PROCEDURE usp_transfer_tamamla
    @transfer_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @arac INT, @kaynak INT, @hedef INT, @durum VARCHAR(20), @km INT;

    BEGIN TRY
        BEGIN TRANSACTION;

        SELECT @arac = arac_id, @kaynak = kaynak_sube_id, @hedef = hedef_sube_id, @durum = durum
        FROM transfer_talebi WITH (UPDLOCK, HOLDLOCK)
        WHERE transfer_id = @transfer_id;

        IF @durum IS NULL
            THROW 50070, N'Transfer talebi bulunamadı.', 1;
        IF @durum NOT IN ('BEKLIYOR', 'YOLDA')
            THROW 50071, N'Transfer bu durumda tamamlanamaz.', 1;

        UPDATE arac
        SET @km = km, mevcut_sube_id = @hedef, durum = 'MUSAIT'
        WHERE arac_id = @arac AND durum = 'TRANSFERDE' AND mevcut_sube_id = @kaynak;

        IF @@ROWCOUNT = 0
            THROW 50072, N'Araç transfer için uygun durumda değil.', 1;

        UPDATE transfer_talebi
        SET durum = 'TAMAMLANDI', tamamlanma_tarihi = CAST(GETDATE() AS DATE)
        WHERE transfer_id = @transfer_id;

        INSERT INTO arac_hareket
            (arac_id, kaynak_sube_id, hedef_sube_id, hareket_tipi, transfer_id, km)
        VALUES (@arac, @kaynak, @hedef, 'TRANSFER', @transfer_id, @km);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- 8. BEKLIYOR -> IPTAL, araç tekrar MUSAIT. Yola çıkmış transfer iptal edilemez.
CREATE OR ALTER PROCEDURE usp_transfer_iptal
    @transfer_id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    BEGIN TRY
        BEGIN TRANSACTION;

        UPDATE transfer_talebi SET durum = 'IPTAL'
        WHERE transfer_id = @transfer_id AND durum = 'BEKLIYOR';

        IF @@ROWCOUNT = 0
            THROW 50080, N'Sadece bekleyen transfer iptal edilebilir.', 1;

        UPDATE arac SET durum = 'MUSAIT'
        WHERE arac_id = (SELECT arac_id FROM transfer_talebi WHERE transfer_id = @transfer_id);

        COMMIT TRANSACTION;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        THROW;
    END CATCH;
END;
GO

-- 9. Minimumun altındaki her şube/sınıf için fazlası olan şubeden transfer açar.
--    Tetikleyici yalnızca kiralama ANINDA çalışır; o an uygun araç yoksa ya da araç
--    bakıma girdiyse eksik kalır. Bu yordam kalan eksikleri toplar.
CREATE OR ALTER PROCEDURE usp_stok_dengele
    @acilan INT = 0 OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    DECLARE @arac INT, @hedef INT;
    SET @acilan = 0;

    WHILE 1 = 1
    BEGIN
        SELECT @arac = NULL, @hedef = NULL;

        SELECT TOP (1) @arac = a.arac_id, @hedef = e.sube_id
        FROM vw_sube_stok_durumu e                     -- eksiği olan şube
        JOIN vw_sube_stok_durumu f                     -- fazlası olan şube
          ON f.sinif_id = e.sinif_id AND f.sube_id <> e.sube_id
         AND f.musait > f.minimum_adet
        JOIN arac a
          ON a.mevcut_sube_id = f.sube_id AND a.sinif_id = f.sinif_id
         AND a.durum = 'MUSAIT'
        WHERE e.eksik > 0 AND dbo.fn_sube_bos_park(e.sube_id) > 0
        ORDER BY e.eksik DESC, f.musait - f.minimum_adet DESC, a.km, a.arac_id;

        -- Her transfer "gelen" sayısını artırır, eksik azalır, döngü biter.
        IF @arac IS NULL BREAK;

        EXEC usp_transfer_olustur @arac, @hedef, 'OTOMATIK';
        SET @acilan += 1;
    END;
END;
GO
