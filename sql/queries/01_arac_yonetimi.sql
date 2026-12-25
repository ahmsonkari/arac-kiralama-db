-- Araç ekleme, güncelleme, silme ve listeleme
-- Gereksinim: FR-01
USE arac_kiralama;
GO

INSERT INTO arac (plaka, marka, model, yil, sinif_id, mevcut_sube_id, km)
VALUES (N'23 TST 099', N'Opel', N'Corsa', 2024, 1, 1, 100);

UPDATE arac SET durum = 'BAKIMDA', km = 150 WHERE plaka = N'23 TST 099';

SELECT a.plaka, a.marka, a.model, c.ad AS sinif, s.ad AS sube, a.km, a.durum
FROM arac a
JOIN arac_sinifi c ON c.sinif_id = a.sinif_id
JOIN sube s ON s.sube_id = a.mevcut_sube_id
WHERE s.ad = N'Elazığ Merkez'
ORDER BY a.plaka;

DELETE FROM arac WHERE plaka = N'23 TST 099';
