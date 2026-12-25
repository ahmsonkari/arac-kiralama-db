-- Her ay şubelerin gelir sıralaması (pencere fonksiyonu)
-- Gereksinim: FR-14
USE arac_kiralama;
GO

SELECT ay, sube, kiralama_sayisi, gelir,
       RANK() OVER (PARTITION BY ay ORDER BY gelir DESC) AS sira
FROM vw_sube_aylik_gelir
ORDER BY ay, sira;
