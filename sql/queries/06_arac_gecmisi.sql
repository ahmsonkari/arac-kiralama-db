-- Bir aracın şube geçmişi
-- Gereksinim: FR-13
USE arac_kiralama;
GO

SELECT hareket_tarihi, hareket_tipi, kaynak, hedef, km
FROM vw_arac_gecmisi
WHERE plaka = N'34 TST 004'
ORDER BY hareket_id;
