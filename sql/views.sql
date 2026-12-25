-- views.sql : VIEW'lar
-- Sorumlu: Muhammed
-- ====================================================================
USE arac_kiralama;
GO

-- 1. Şube + sınıf stok durumu. Mevcut sayı tabloda tutulmaz, burada sayılır.
--    CROSS JOIN: hiç aracı olmayan şube/sınıf da 0 olarak görünsün diye.
CREATE OR ALTER VIEW vw_sube_stok_durumu AS
SELECT x.sube_id, x.sube, x.sinif_id, x.sinif, x.minimum_adet, x.musait, x.gelen,
       CASE WHEN x.minimum_adet > x.musait + x.gelen
            THEN x.minimum_adet - x.musait - x.gelen ELSE 0 END AS eksik
FROM (
    SELECT s.sube_id, s.ad AS sube, c.sinif_id, c.ad AS sinif,
           ISNULL(st.minimum_adet, 0) AS minimum_adet,
           (SELECT COUNT(*) FROM arac a
            WHERE a.mevcut_sube_id = s.sube_id AND a.sinif_id = c.sinif_id
              AND a.durum = 'MUSAIT') AS musait,
           (SELECT COUNT(*) FROM transfer_talebi t
            JOIN arac a ON a.arac_id = t.arac_id
            WHERE t.hedef_sube_id = s.sube_id AND a.sinif_id = c.sinif_id
              AND t.durum IN ('BEKLIYOR', 'YOLDA')) AS gelen
    FROM sube s
    CROSS JOIN arac_sinifi c
    LEFT JOIN sube_stok st ON st.sube_id = s.sube_id AND st.sinif_id = c.sinif_id
) x;
GO

-- 2. Şu an kiralanabilecek araçlar
CREATE OR ALTER VIEW vw_musait_araclar AS
SELECT a.arac_id, a.plaka, a.marka, a.model, a.yil, a.km,
       c.sinif_id, c.ad AS sinif, c.gunluk_ucret, s.sube_id, s.ad AS sube
FROM arac a
JOIN arac_sinifi c ON c.sinif_id = a.sinif_id
JOIN sube s        ON s.sube_id  = a.mevcut_sube_id
WHERE a.durum = 'MUSAIT';
GO

-- 3. Kiralama listesi: ödenen, kalan ve gecikme günü ile
CREATE OR ALTER VIEW vw_kiralama_detay AS
SELECT k.kiralama_id, m.ad + N' ' + m.soyad AS musteri, m.telefon, a.plaka,
       al.ad AS alis_subesi, ia.ad AS iade_subesi,
       k.baslangic_tarihi, k.bitis_tarihi, k.gercek_iade_tarihi,
       k.baslangic_km, k.durum, k.toplam_ucret, o.odenen,
       CASE WHEN k.durum = 'IPTAL' THEN 0 ELSE k.toplam_ucret - o.odenen END AS kalan,
       CASE WHEN k.durum = 'AKTIF' AND k.bitis_tarihi < CAST(GETDATE() AS DATE)
            THEN DATEDIFF(DAY, k.bitis_tarihi, GETDATE()) ELSE 0 END AS gecikme_gun
FROM kiralama k
JOIN musteri m ON m.musteri_id = k.musteri_id
JOIN arac a    ON a.arac_id    = k.arac_id
JOIN sube al   ON al.sube_id   = k.alis_sube_id
JOIN sube ia   ON ia.sube_id   = k.iade_sube_id
CROSS APPLY (SELECT ISNULL(SUM(tutar), 0) AS odenen
             FROM odeme WHERE kiralama_id = k.kiralama_id) o;
GO

-- 4. Transfer takip listesi
CREATE OR ALTER VIEW vw_transfer_detay AS
SELECT t.transfer_id, a.plaka, c.ad AS sinif, ks.ad AS kaynak, hs.ad AS hedef,
       t.durum, t.olusturma_nedeni, t.talep_tarihi, t.tamamlanma_tarihi
FROM transfer_talebi t
JOIN arac a        ON a.arac_id  = t.arac_id
JOIN arac_sinifi c ON c.sinif_id = a.sinif_id
JOIN sube ks       ON ks.sube_id = t.kaynak_sube_id
JOIN sube hs       ON hs.sube_id = t.hedef_sube_id;
GO

-- 5. Aracın şube geçmişi
CREATE OR ALTER VIEW vw_arac_gecmisi AS
SELECT h.hareket_id, h.arac_id, a.plaka, h.hareket_tarihi, h.hareket_tipi,
       ks.ad AS kaynak, hs.ad AS hedef, h.km
FROM arac_hareket h
JOIN arac a  ON a.arac_id  = h.arac_id
JOIN sube ks ON ks.sube_id = h.kaynak_sube_id
JOIN sube hs ON hs.sube_id = h.hedef_sube_id;
GO

-- 6. Alış şubesi ve başlangıç ayına göre gelir (iptaller hariç)
CREATE OR ALTER VIEW vw_sube_aylik_gelir AS
SELECT s.sube_id, s.ad AS sube,
       DATEFROMPARTS(YEAR(k.baslangic_tarihi), MONTH(k.baslangic_tarihi), 1) AS ay,
       COUNT(*) AS kiralama_sayisi, SUM(k.toplam_ucret) AS gelir
FROM kiralama k
JOIN sube s ON s.sube_id = k.alis_sube_id
WHERE k.durum <> 'IPTAL'
GROUP BY s.sube_id, s.ad, DATEFROMPARTS(YEAR(k.baslangic_tarihi), MONTH(k.baslangic_tarihi), 1);
GO

-- 7. Tek yön akışı. net < 0 : şube araç kaybediyor
CREATE OR ALTER VIEW vw_sube_akis AS
SELECT x.sube_id, x.sube, x.giden, x.gelen, x.gelen - x.giden AS net
FROM (
    SELECT s.sube_id, s.ad AS sube,
           (SELECT COUNT(*) FROM kiralama k
            WHERE k.alis_sube_id = s.sube_id AND k.iade_sube_id <> s.sube_id
              AND k.durum = 'TAMAMLANDI') AS giden,
           (SELECT COUNT(*) FROM kiralama k
            WHERE k.iade_sube_id = s.sube_id AND k.alis_sube_id <> s.sube_id
              AND k.durum = 'TAMAMLANDI') AS gelen
    FROM sube s
) x;
GO
