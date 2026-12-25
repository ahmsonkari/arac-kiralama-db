-- Minimum stoğun altındaki şube ve sınıflar
-- Gereksinim: FR-09
USE arac_kiralama;
GO

SELECT sube, sinif, minimum_adet, musait, gelen, eksik
FROM vw_sube_stok_durumu
WHERE eksik > 0
ORDER BY eksik DESC, sube;
