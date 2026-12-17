-- seed.sql
-- Ornek veriler
-- Calistirmadan once schema.sql dosyasini calistirin.
-- Bu dosya bos ve yeni olusturulmus bir veritabani icin hazirlanmistir.

INSERT INTO sube (ad, sehir, adres, havalimani_mi, park_kapasitesi)
VALUES
    ('Elazig Merkez', 'Elazig', 'Merkez', FALSE, 30),
    ('Istanbul Havalimani', 'Istanbul', 'Istanbul Airport', TRUE, 50),
    ('Ankara Merkez', 'Ankara', 'Kizilay', FALSE, 40);

INSERT INTO arac_sinifi (ad, gunluk_ucret)
VALUES
    ('Ekonomi', 1000.00),
    ('SUV', 2000.00),
    ('Luks', 3500.00);

INSERT INTO musteri (ad, soyad, telefon, eposta, ehliyet_no, ehliyet_tarihi)
VALUES
    ('Ali', 'Yilmaz', '05000000001', 'ali.ornek1@example.com', 'TEST-EHLIYET-001', DATE '2018-06-15'),
    ('Ayse', 'Demir', '05000000002', 'ayse.ornek2@example.com', 'TEST-EHLIYET-002', DATE '2020-03-10'),
    ('Mehmet', 'Kaya', '05000000003', 'mehmet.ornek3@example.com', 'TEST-EHLIYET-003', DATE '2016-09-22'),
    ('Zeynep', 'Celik', '05000000004', 'zeynep.ornek4@example.com', 'TEST-EHLIYET-004', DATE '2021-01-05'),
    ('Can', 'Aydin', '05000000005', 'can.ornek5@example.com', 'TEST-EHLIYET-005', DATE '2019-11-30');

-- Yeni veritabaninda SERIAL alanlari 1'den baslar.
INSERT INTO arac
    (plaka, marka, model, yil, sinif_id, mevcut_sube_id, km, durum)
VALUES
    ('23 TEST 001', 'Fiat', 'Egea', 2022, 1, 1, 25000, 'MUSAIT'),
    ('34 TEST 002', 'Renault', 'Clio', 2023, 1, 2, 18000, 'MUSAIT'),
    ('06 TEST 003', 'Toyota', 'Corolla', 2022, 1, 3, 30000, 'MUSAIT'),
    ('23 TEST 004', 'Dacia', 'Duster', 2023, 2, 1, 12000, 'MUSAIT'),
    ('34 TEST 005', 'Nissan', 'Qashqai', 2024, 2, 2, 8000, 'MUSAIT'),
    ('06 TEST 006', 'BMW', '320i', 2023, 3, 3, 15000, 'MUSAIT');

INSERT INTO sube_stok (sube_id, sinif_id, minimum_adet)
VALUES
    (1, 1, 1), (1, 2, 1), (1, 3, 0),
    (2, 1, 1), (2, 2, 1), (2, 3, 0),
    (3, 1, 1), (3, 2, 0), (3, 3, 1);

INSERT INTO tek_yon_ucreti (kaynak_sube_id, hedef_sube_id, ek_ucret)
VALUES
    (1, 2, 750.00),
    (1, 3, 500.00),
    (2, 1, 750.00),
    (2, 3, 600.00),
    (3, 1, 500.00),
    (3, 2, 600.00);

-- Tamamlanmis ornek kiralamalar
INSERT INTO kiralama
    (musteri_id, arac_id, alis_sube_id, iade_sube_id,
     baslangic_tarihi, bitis_tarihi, gercek_iade_tarihi,
     baslangic_km, bitis_km, toplam_ucret, durum)
VALUES
    (1, 1, 1, 1, DATE '2026-10-01', DATE '2026-10-04',
     DATE '2026-10-04', 24000, 25000, 3000.00, 'TAMAMLANDI'),
    (2, 2, 2, 3, DATE '2026-10-05', DATE '2026-10-08',
     DATE '2026-10-08', 17000, 18000, 6750.00, 'TAMAMLANDI'),
    (3, 4, 1, 2, DATE '2026-10-10', DATE '2026-10-13',
     DATE '2026-10-13', 11000, 12000, 6750.00, 'TAMAMLANDI');

INSERT INTO odeme (kiralama_id, tutar, odeme_turu, odeme_tarihi)
VALUES
    (1, 3000.00, 'KART', DATE '2026-10-01'),
    (2, 6750.00, 'NAKIT', DATE '2026-10-05'),
    (3, 6750.00, 'HAVALE', DATE '2026-10-10');

-- transfer_talebi ve arac_hareket tablolarina kayitlar,
-- ilgili transfer ve iade islemleri sirasinda eklenir.
