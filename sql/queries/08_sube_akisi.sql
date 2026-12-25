-- Tek yön kiralamalarda şubelerin araç dengesi
-- Gereksinim: FR-14
USE arac_kiralama;
GO

SELECT sube, giden, gelen, net
FROM vw_sube_akis
ORDER BY net, sube;
