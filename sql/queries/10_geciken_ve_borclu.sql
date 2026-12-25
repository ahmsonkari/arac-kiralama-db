-- Geciken iadeler ve borcu kalan kiralamalar
-- Gereksinim: FR-15
USE arac_kiralama;
GO

SELECT kiralama_id, musteri, telefon, plaka, bitis_tarihi, gecikme_gun, kalan
FROM vw_kiralama_detay
WHERE gecikme_gun > 0 OR kalan > 0
ORDER BY gecikme_gun DESC, kalan DESC;
