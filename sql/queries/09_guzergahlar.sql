-- Tek yön güzergahların kiralama sayısı ve geliri
-- Gereksinim: FR-14
USE arac_kiralama;
GO

SELECT al.ad AS alis, ia.ad AS iade, COUNT(*) AS adet, SUM(k.toplam_ucret) AS gelir
FROM kiralama k
JOIN sube al ON al.sube_id = k.alis_sube_id
JOIN sube ia ON ia.sube_id = k.iade_sube_id
WHERE k.alis_sube_id <> k.iade_sube_id AND k.durum <> 'IPTAL'
GROUP BY al.ad, ia.ad
ORDER BY adet DESC, gelir DESC;
