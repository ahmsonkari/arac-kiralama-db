-- Bir şubede belirli sınıftaki müsait araçlar
-- Gereksinim: FR-03
USE arac_kiralama;
GO

SELECT plaka, marka, model, km, gunluk_ucret
FROM vw_musait_araclar
WHERE sube = N'İstanbul Havalimanı' AND sinif = N'SUV'
ORDER BY km;
