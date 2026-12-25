-- Müşteri ekleme, güncelleme, silme ve arama
-- Gereksinim: FR-02
USE arac_kiralama;
GO

INSERT INTO musteri (ad, soyad, telefon, eposta, ehliyet_no, ehliyet_tarihi)
VALUES (N'Deniz', N'Koç', '05000000099', N'deniz.ornek@example.com', N'TEST-EHLIYET-099', '2020-05-01');

UPDATE musteri SET telefon = '05000000098' WHERE ehliyet_no = N'TEST-EHLIYET-099';

SELECT ad, soyad, telefon, eposta
FROM musteri
WHERE ad LIKE N'D%' OR soyad LIKE N'D%'
ORDER BY ad;

DELETE FROM musteri WHERE ehliyet_no = N'TEST-EHLIYET-099';
