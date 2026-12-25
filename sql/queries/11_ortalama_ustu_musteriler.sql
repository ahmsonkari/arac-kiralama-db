-- Ortalamanın üzerinde harcayan müşteriler (CTE)
-- Gereksinim: FR-14
USE arac_kiralama;
GO

WITH harcama AS (
    SELECT musteri_id, COUNT(*) AS adet, SUM(toplam_ucret) AS toplam
    FROM kiralama
    WHERE durum <> 'IPTAL'
    GROUP BY musteri_id
)
SELECT m.ad, m.soyad, h.adet, h.toplam
FROM harcama h
JOIN musteri m ON m.musteri_id = h.musteri_id
WHERE h.toplam > (SELECT AVG(toplam) FROM harcama)
ORDER BY h.toplam DESC;
