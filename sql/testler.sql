-- testler.sql : Saklı yordam ve tetikleyici testleri
-- Her test ROLLBACK ile biter; örnek veriler değişmez (yalnızca IDENTITY sayaçları ilerler).
-- ====================================================================
USE arac_kiralama;
GO
--@ olustur_ok
BEGIN TRANSACTION;
DECLARE @id INT;
EXEC usp_kiralama_olustur @musteri_id = 1, @arac_id = 5, @iade_sube_id = 2,
     @baslangic = '2027-01-10', @bitis = '2027-01-13', @pesinat = 2000, @kiralama_id = @id OUTPUT;
SELECT plaka, alis_subesi, iade_subesi, toplam_ucret, odenen, kalan, durum
FROM vw_kiralama_detay WHERE kiralama_id = @id;
SELECT plaka, durum FROM arac WHERE arac_id = 5;
ROLLBACK;
GO
--@ olustur_hata1
EXEC usp_kiralama_olustur 1, 1, 2, '2027-01-10', '2027-01-13';
GO
--@ olustur_hata2
EXEC usp_kiralama_olustur 1, 5, 2, '2027-01-13', '2027-01-10';
GO
--@ iade_ok
BEGIN TRANSACTION;
EXEC usp_kiralama_iade @kiralama_id = 13, @iade_tarihi = '2026-12-25', @bitis_km = 26100;
SELECT kiralama_id, gercek_iade_tarihi, durum FROM kiralama WHERE kiralama_id = 13;
SELECT a.plaka, s.ad AS sube, a.km, a.durum
FROM arac a JOIN sube s ON s.sube_id = a.mevcut_sube_id WHERE a.arac_id = 1;
ROLLBACK;
GO
--@ iade_hata1
EXEC usp_kiralama_iade 13, '2026-12-25', 100;
GO
--@ iade_hata2
EXEC usp_kiralama_iade 1, '2026-12-25', 30000;
GO
--@ iptal_ok
BEGIN TRANSACTION;
DECLARE @id INT;
EXEC usp_kiralama_olustur 1, 5, 1, '2027-01-10', '2027-01-13', @kiralama_id = @id OUTPUT;
EXEC usp_kiralama_iptal @id;
SELECT k.durum AS kiralama_durumu, a.durum AS arac_durumu
FROM kiralama k JOIN arac a ON a.arac_id = k.arac_id WHERE k.kiralama_id = @id;
ROLLBACK;
GO
--@ iptal_hata
EXEC usp_kiralama_iptal 13;
GO
--@ odeme_ok
BEGIN TRANSACTION;
EXEC usp_odeme_ekle @kiralama_id = 13, @tutar = 3250, @odeme_turu = 'NAKIT';
SELECT kiralama_id, toplam_ucret, odenen, kalan FROM vw_kiralama_detay WHERE kiralama_id = 13;
ROLLBACK;
GO
--@ odeme_hata
EXEC usp_odeme_ekle 13, 5000, 'NAKIT';
GO
--@ tr_olustur_ok
BEGIN TRANSACTION;
DECLARE @t INT;
EXEC usp_transfer_olustur @arac_id = 10, @hedef_sube_id = 3, @transfer_id = @t OUTPUT;
SELECT plaka, kaynak, hedef, durum, olusturma_nedeni FROM vw_transfer_detay WHERE transfer_id = @t;
ROLLBACK;
GO
--@ tr_olustur_hata1
EXEC usp_transfer_olustur 9, 1;
GO
--@ tr_olustur_hata2
EXEC usp_transfer_olustur 10, 2;
GO
--@ tr_yola_ok
BEGIN TRANSACTION;
DECLARE @t INT;
EXEC usp_transfer_olustur 10, 3, @transfer_id = @t OUTPUT;
EXEC usp_transfer_yola_cikar @t;
SELECT plaka, kaynak, hedef, durum FROM vw_transfer_detay WHERE transfer_id = @t;
ROLLBACK;
GO
--@ tr_yola_hata
EXEC usp_transfer_yola_cikar 9999;
GO
--@ tr_tamam_ok
BEGIN TRANSACTION;
DECLARE @t INT;
EXEC usp_transfer_olustur 10, 3, @transfer_id = @t OUTPUT;
EXEC usp_transfer_yola_cikar @t;
EXEC usp_transfer_tamamla @t;
SELECT t.durum AS transfer_durumu, a.durum AS arac_durumu, s.ad AS yeni_sube
FROM transfer_talebi t JOIN arac a ON a.arac_id = t.arac_id
JOIN sube s ON s.sube_id = a.mevcut_sube_id WHERE t.transfer_id = @t;
SELECT hareket_tarihi, hareket_tipi, kaynak, hedef, km
FROM vw_arac_gecmisi WHERE arac_id = 10 ORDER BY hareket_id;
ROLLBACK;
GO
--@ tr_tamam_hata
EXEC usp_transfer_tamamla 9999;
GO
--@ tr_iptal_ok
BEGIN TRANSACTION;
DECLARE @t INT;
EXEC usp_transfer_olustur 10, 3, @transfer_id = @t OUTPUT;
EXEC usp_transfer_iptal @t;
SELECT t.durum AS transfer_durumu, a.durum AS arac_durumu
FROM transfer_talebi t JOIN arac a ON a.arac_id = t.arac_id WHERE t.transfer_id = @t;
ROLLBACK;
GO
--@ tr_iptal_hata
EXEC usp_transfer_iptal 9999;
GO
--@ dengele_ok
BEGIN TRANSACTION;
SELECT sube, sinif, minimum_adet, musait, gelen, eksik FROM vw_sube_stok_durumu WHERE eksik > 0 ORDER BY sube;
DECLARE @n INT;
EXEC usp_stok_dengele @acilan = @n OUTPUT;
SELECT @n AS acilan_transfer;
SELECT plaka, sinif, kaynak, hedef, durum, olusturma_nedeni FROM vw_transfer_detay ORDER BY transfer_id;
SELECT sube, sinif, minimum_adet, musait, gelen, eksik FROM vw_sube_stok_durumu WHERE eksik > 0;
ROLLBACK;
GO
--@ trg_cakisma
INSERT INTO kiralama (musteri_id, arac_id, alis_sube_id, iade_sube_id,
                      baslangic_tarihi, bitis_tarihi, baslangic_km, toplam_ucret)
VALUES (2, 9, 3, 3, '2026-12-30', '2027-01-05', 14300, 21000);
GO
--@ trg_cakisma_ok
BEGIN TRANSACTION;
INSERT INTO kiralama (musteri_id, arac_id, alis_sube_id, iade_sube_id,
                      baslangic_tarihi, bitis_tarihi, baslangic_km, toplam_ucret)
VALUES (2, 9, 3, 3, '2027-01-04', '2027-01-06', 14300, 7000);
SELECT arac_id, baslangic_tarihi, bitis_tarihi, durum
FROM kiralama WHERE arac_id = 9 AND durum = 'AKTIF' ORDER BY baslangic_tarihi;
ROLLBACK;
GO
--@ trg_iade
BEGIN TRANSACTION;
SELECT s.ad AS sube, a.km, a.durum FROM arac a JOIN sube s ON s.sube_id = a.mevcut_sube_id WHERE a.arac_id = 1;
UPDATE kiralama
SET durum = 'TAMAMLANDI', gercek_iade_tarihi = '2026-12-25', bitis_km = 26100
WHERE kiralama_id = 13;
SELECT s.ad AS sube, a.km, a.durum FROM arac a JOIN sube s ON s.sube_id = a.mevcut_sube_id WHERE a.arac_id = 1;
SELECT TOP (1) plaka, hareket_tipi, kaynak, hedef, km FROM vw_arac_gecmisi WHERE arac_id = 1 ORDER BY hareket_id DESC;
ROLLBACK;
GO
--@ trg_stok
BEGIN TRANSACTION;
SELECT sube, sinif, minimum_adet, musait, gelen, eksik FROM vw_sube_stok_durumu WHERE sube_id = 1 AND sinif_id = 1;
EXEC usp_kiralama_olustur 2, 8, 1, '2027-01-10', '2027-01-12';
SELECT plaka, kaynak, hedef, durum, olusturma_nedeni FROM vw_transfer_detay;
SELECT sube, sinif, minimum_adet, musait, gelen, eksik FROM vw_sube_stok_durumu WHERE sube_id = 1 AND sinif_id = 1;
ROLLBACK;
GO
--@ trg_stok_yok
BEGIN TRANSACTION;
EXEC usp_kiralama_olustur 2, 7, 2, '2027-01-10', '2027-01-12';
SELECT COUNT(*) AS acilan_transfer FROM transfer_talebi;
ROLLBACK;
GO
