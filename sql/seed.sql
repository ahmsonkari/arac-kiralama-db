-- seed.sql : Örnek veriler (kişiler ve plakalar uydurmadır)
-- Sorumlu: Esma
-- schema.sql'den hemen sonra, boş tablolara bir kez çalıştırılır.
-- Ücretler tarifeyle, araçların şube ve km bilgisi hareket geçmişiyle uyumludur.
-- ====================================================================
USE arac_kiralama;
GO

INSERT INTO sube
    (ad, sehir, adres, havalimani_mi, park_kapasitesi)
VALUES
    (N'Elazığ Merkez', N'Elazığ', N'Gazi Caddesi No:12', 0, 30),
    (N'İstanbul Havalimanı', N'İstanbul', N'Dış Hatlar Geliş Katı', 1, 50),
    (N'Ankara Merkez', N'Ankara', N'Kızılay Meydanı No:5', 0, 40),
    (N'Erzurum Merkez', N'Erzurum', N'Cumhuriyet Caddesi No:8', 0, 20),
    (N'Kars Havalimanı', N'Kars', N'Terminal Binası', 1, 15);
GO

INSERT INTO arac_sinifi
    (ad, gunluk_ucret)
VALUES
    (N'Ekonomi', 1000.00),
    (N'SUV', 2000.00),
    (N'Lüks', 3500.00);
GO

INSERT INTO musteri
    (ad, soyad, telefon, eposta, ehliyet_no, ehliyet_tarihi)
VALUES
    (N'Ali', N'Yılmaz', '05000000001', N'ali.ornek1@example.com', N'TEST-EHLIYET-001', '2018-06-15'),
    (N'Ayşe', N'Demir', '05000000002', N'ayse.ornek2@example.com', N'TEST-EHLIYET-002', '2020-03-10'),
    (N'Mehmet', N'Kaya', '05000000003', N'mehmet.ornek3@example.com', N'TEST-EHLIYET-003', '2016-09-22'),
    (N'Zeynep', N'Çelik', '05000000004', N'zeynep.ornek4@example.com', N'TEST-EHLIYET-004', '2021-01-05'),
    (N'Can', N'Aydın', '05000000005', N'can.ornek5@example.com', N'TEST-EHLIYET-005', '2019-11-30'),
    (N'Elif', N'Şahin', '05000000006', N'elif.ornek6@example.com', N'TEST-EHLIYET-006', '2015-04-18'),
    (N'Burak', N'Öztürk', '05000000007', N'burak.ornek7@example.com', N'TEST-EHLIYET-007', '2022-07-01'),
    (N'Selin', N'Arslan', '05000000008', N'selin.ornek8@example.com', N'TEST-EHLIYET-008', '2017-02-14');
GO

-- Şube ve km: aşağıdaki kiralamalar tamamlandıktan sonraki son durum
INSERT INTO arac
    (plaka, marka, model, yil, sinif_id, mevcut_sube_id, km, durum)
VALUES
    (N'23 TST 001', N'Fiat', N'Egea', 2022, 1, 1, 24800, 'KIRADA'),
    (N'23 TST 002', N'Dacia', N'Duster', 2023, 2, 2, 12250, 'MUSAIT'),
    (N'23 TST 003', N'Renault', N'Clio', 2023, 1, 4, 9400, 'MUSAIT'),
    (N'34 TST 004', N'Renault', N'Clio', 2023, 1, 3, 17950, 'MUSAIT'),
    (N'34 TST 005', N'Nissan', N'Qashqai', 2024, 2, 1, 8300, 'MUSAIT'),
    (N'34 TST 006', N'Hyundai', N'i20', 2024, 1, 3, 5520, 'MUSAIT'),
    (N'34 TST 007', N'Mercedes', N'C200', 2024, 3, 2, 6150, 'MUSAIT'),
    (N'06 TST 008', N'Toyota', N'Corolla', 2022, 1, 1, 30900, 'MUSAIT'),
    (N'06 TST 009', N'BMW', N'320i', 2023, 3, 3, 14300, 'KIRADA'),
    (N'06 TST 010', N'Peugeot', N'3008', 2023, 2, 2, 16700, 'MUSAIT'),
    (N'25 TST 011', N'Fiat', N'Egea', 2021, 1, 4, 42000, 'MUSAIT'),
    (N'36 TST 012', N'Dacia', N'Duster', 2022, 2, 4, 28240, 'MUSAIT');
GO

INSERT INTO sube_stok
    (sube_id, sinif_id, minimum_adet)
VALUES
    (1, 1, 1),
    (1, 2, 1),
    (1, 3, 0),
    (2, 1, 1),
    (2, 2, 1),
    (2, 3, 1),
    (3, 1, 1),
    (3, 2, 0),
    (3, 3, 1),
    (4, 1, 1),
    (4, 2, 0),
    (4, 3, 0),
    (5, 1, 0),
    (5, 2, 1),
    (5, 3, 0);
GO

INSERT INTO tek_yon_ucreti
    (kaynak_sube_id, hedef_sube_id, ek_ucret)
VALUES
    (1, 2, 750.00),
    (1, 3, 500.00),
    (1, 4, 350.00),
    (1, 5, 550.00),
    (2, 1, 750.00),
    (2, 3, 600.00),
    (2, 4, 900.00),
    (2, 5, 1100.00),
    (3, 1, 500.00),
    (3, 2, 600.00),
    (3, 4, 650.00),
    (3, 5, 850.00),
    (4, 1, 350.00),
    (4, 2, 900.00),
    (4, 3, 650.00),
    (4, 5, 250.00),
    (5, 1, 550.00),
    (5, 2, 1100.00),
    (5, 3, 850.00),
    (5, 4, 250.00);
GO

-- 1-11 tamamlandı, 12 iptal, 13 gecikmiş, 14 sürüyor
INSERT INTO kiralama
    (musteri_id, arac_id, alis_sube_id, iade_sube_id, baslangic_tarihi, bitis_tarihi,
     gercek_iade_tarihi, baslangic_km, bitis_km, toplam_ucret, durum)
VALUES
    (1, 1, 1, 1, '2026-10-01', '2026-10-04', '2026-10-04', 24000, 24800, 3000.00, 'TAMAMLANDI'),
    (2, 4, 2, 3, '2026-10-05', '2026-10-08', '2026-10-08', 17000, 17950, 3600.00, 'TAMAMLANDI'),
    (3, 2, 1, 2, '2026-10-10', '2026-10-13', '2026-10-13', 11000, 12250, 6750.00, 'TAMAMLANDI'),
    (4, 12, 5, 4, '2026-10-12', '2026-10-14', '2026-10-14', 28000, 28240, 4250.00, 'TAMAMLANDI'),
    (5, 8, 3, 1, '2026-10-20', '2026-10-25', '2026-10-25', 30000, 30900, 5500.00, 'TAMAMLANDI'),
    (6, 7, 2, 2, '2026-11-02', '2026-11-04', '2026-11-04', 6000, 6150, 7000.00, 'TAMAMLANDI'),
    (1, 10, 3, 2, '2026-11-05', '2026-11-10', '2026-11-10', 16000, 16700, 10600.00, 'TAMAMLANDI'),
    (7, 3, 1, 4, '2026-11-12', '2026-11-15', '2026-11-15', 9000, 9400, 3350.00, 'TAMAMLANDI'),
    (2, 9, 3, 3, '2026-11-18', '2026-11-20', '2026-11-20', 14000, 14300, 7000.00, 'TAMAMLANDI'),
    (3, 5, 2, 1, '2026-12-01', '2026-12-05', '2026-12-05', 7000, 8300, 8750.00, 'TAMAMLANDI'),
    (8, 6, 2, 3, '2026-12-08', '2026-12-11', '2026-12-11', 5000, 5520, 3600.00, 'TAMAMLANDI'),
    (5, 11, 4, 1, '2026-12-10', '2026-12-12', NULL, 42000, NULL, 2350.00, 'IPTAL'),
    (4, 1, 1, 2, '2026-12-18', '2026-12-22', NULL, 24800, NULL, 4750.00, 'AKTIF'),
    (6, 9, 3, 3, '2026-12-23', '2027-01-03', NULL, 14300, NULL, 38500.00, 'AKTIF');
GO

INSERT INTO odeme
    (kiralama_id, tutar, odeme_turu, odeme_tarihi)
VALUES
    (1, 3000.00, 'HAVALE', '2026-10-01'),
    (2, 3600.00, 'KART', '2026-10-05'),
    (3, 2025.00, 'KART', '2026-10-10'),
    (3, 4725.00, 'NAKIT', '2026-10-13'),
    (4, 4250.00, 'KART', '2026-10-12'),
    (5, 5500.00, 'HAVALE', '2026-10-20'),
    (6, 2100.00, 'KART', '2026-11-02'),
    (6, 4900.00, 'NAKIT', '2026-11-04'),
    (7, 10600.00, 'HAVALE', '2026-11-05'),
    (8, 3350.00, 'KART', '2026-11-12'),
    (9, 2100.00, 'KART', '2026-11-18'),
    (9, 4900.00, 'NAKIT', '2026-11-20'),
    (10, 8750.00, 'KART', '2026-12-01'),
    (11, 3600.00, 'HAVALE', '2026-12-08'),
    (13, 1500.00, 'KART', '2026-12-18'),
    (14, 10000.00, 'KART', '2026-12-23');
GO

INSERT INTO arac_hareket
    (arac_id, kaynak_sube_id, hedef_sube_id, hareket_tipi, kiralama_id, hareket_tarihi, km)
VALUES
    (1, 1, 1, 'KIRALAMA_IADE', 1, '2026-10-04', 24800),
    (4, 2, 3, 'KIRALAMA_IADE', 2, '2026-10-08', 17950),
    (2, 1, 2, 'KIRALAMA_IADE', 3, '2026-10-13', 12250),
    (12, 5, 4, 'KIRALAMA_IADE', 4, '2026-10-14', 28240),
    (8, 3, 1, 'KIRALAMA_IADE', 5, '2026-10-25', 30900),
    (7, 2, 2, 'KIRALAMA_IADE', 6, '2026-11-04', 6150),
    (10, 3, 2, 'KIRALAMA_IADE', 7, '2026-11-10', 16700),
    (3, 1, 4, 'KIRALAMA_IADE', 8, '2026-11-15', 9400),
    (9, 3, 3, 'KIRALAMA_IADE', 9, '2026-11-20', 14300),
    (5, 2, 1, 'KIRALAMA_IADE', 10, '2026-12-05', 8300),
    (6, 2, 3, 'KIRALAMA_IADE', 11, '2026-12-11', 5520);
GO

-- transfer_talebi: kayıtlar tetikleyici ve yordamlar çalışınca oluşur.
