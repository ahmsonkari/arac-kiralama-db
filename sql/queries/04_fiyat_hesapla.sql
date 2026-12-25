-- Kiralama öncesi fiyat: 3 gün, Elazığ'dan İstanbul'a, SUV
-- Gereksinim: FR-04
USE arac_kiralama;
GO

SELECT a.plaka, c.gunluk_ucret, 3 AS gun, t.ek_ucret,
       dbo.fn_fiyat_hesapla(a.arac_id, 1, 2, '2027-01-10', '2027-01-13') AS toplam
FROM arac a
JOIN arac_sinifi c ON c.sinif_id = a.sinif_id
JOIN tek_yon_ucreti t ON t.kaynak_sube_id = 1 AND t.hedef_sube_id = 2
WHERE a.plaka = N'34 TST 005';
