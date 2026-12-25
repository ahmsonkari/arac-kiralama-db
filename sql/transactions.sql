-- transactions.sql : COMMIT ve ROLLBACK senaryoları
-- Senaryo: Kiralama açma. Dört değişiklik ya hep birlikte olur ya hiç olmaz:
--   1) kiralama kaydı  2) araç KIRADA  3) peşinat  4) gerekiyorsa otomatik transfer
-- DİKKAT: Başarılı senaryo kalıcı kayıt ekler. Tekrar denemek için
--         schema.sql ve seed.sql yeniden çalıştırılır.
-- ====================================================================
USE arac_kiralama;
GO
--@ once
SELECT (SELECT COUNT(*) FROM kiralama) AS kiralama, (SELECT COUNT(*) FROM odeme) AS odeme,
       (SELECT COUNT(*) FROM transfer_talebi) AS transfer,
       (SELECT durum FROM arac WHERE arac_id = 8) AS arac_8;
GO
--@ hata
-- 'CEK' geçerli bir ödeme türü değildir. Hata EN SON adımda (ödeme) oluşur;
-- o ana kadar yazılan kiralama, araç durumu ve transfer de geri alınmalıdır.
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO kiralama (musteri_id, arac_id, alis_sube_id, iade_sube_id,
                          baslangic_tarihi, bitis_tarihi, baslangic_km, toplam_ucret)
    VALUES (2, 8, 1, 3, '2027-01-10', '2027-01-12', 30900,
            dbo.fn_fiyat_hesapla(8, 1, 3, '2027-01-10', '2027-01-12'));
    DECLARE @id INT = SCOPE_IDENTITY();

    UPDATE arac SET durum = 'KIRADA' WHERE arac_id = 8;

    SELECT N'Hatadan hemen önce' AS an, (SELECT COUNT(*) FROM kiralama) AS kiralama,
           (SELECT COUNT(*) FROM odeme) AS odeme,
           (SELECT COUNT(*) FROM transfer_talebi) AS transfer,
           (SELECT durum FROM arac WHERE arac_id = 8) AS arac_8;

    INSERT INTO odeme (kiralama_id, tutar, odeme_turu) VALUES (@id, 1000, 'CEK');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    DECLARE @no INT = ERROR_NUMBER();
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    SELECT @no AS hata_no, N'ROLLBACK yapıldı' AS sonuc;
END CATCH;
GO
--@ hata_sonra
SELECT (SELECT COUNT(*) FROM kiralama) AS kiralama, (SELECT COUNT(*) FROM odeme) AS odeme,
       (SELECT COUNT(*) FROM transfer_talebi) AS transfer,
       (SELECT durum FROM arac WHERE arac_id = 8) AS arac_8;
GO
--@ basarili
SET XACT_ABORT ON;
BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO kiralama (musteri_id, arac_id, alis_sube_id, iade_sube_id,
                          baslangic_tarihi, bitis_tarihi, baslangic_km, toplam_ucret)
    VALUES (2, 8, 1, 3, '2027-01-10', '2027-01-12', 30900,
            dbo.fn_fiyat_hesapla(8, 1, 3, '2027-01-10', '2027-01-12'));
    DECLARE @id INT = SCOPE_IDENTITY();

    UPDATE arac SET durum = 'KIRADA' WHERE arac_id = 8;

    INSERT INTO odeme (kiralama_id, tutar, odeme_turu) VALUES (@id, 1000, 'KART');

    COMMIT TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;
GO
--@ basarili_sonra
SELECT (SELECT COUNT(*) FROM kiralama) AS kiralama, (SELECT COUNT(*) FROM odeme) AS odeme,
       (SELECT COUNT(*) FROM transfer_talebi) AS transfer,
       (SELECT durum FROM arac WHERE arac_id = 8) AS arac_8;
SELECT TOP (1) plaka, alis_subesi, iade_subesi, toplam_ucret, odenen, kalan
FROM vw_kiralama_detay ORDER BY kiralama_id DESC;
SELECT plaka, kaynak, hedef, durum, olusturma_nedeni FROM vw_transfer_detay;
GO
