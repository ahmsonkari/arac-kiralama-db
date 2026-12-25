-- schema.sql : Veri tabanı, tablolar, anahtarlar ve kısıtlar (SQL Server / T-SQL)
-- Sorumlu: Ahmad
-- DİKKAT: Tekrar çalıştırılırsa tablolar silinip yeniden oluşturulur.
-- Kurulum sırası: schema -> seed -> views -> triggers -> kiralama_iade -> procedures
-- ====================================================================
IF DB_ID(N'arac_kiralama') IS NULL
    CREATE DATABASE arac_kiralama;
GO
USE arac_kiralama;
GO

-- Yabancı anahtarlar nedeniyle ters sırada silinir.
DROP TABLE IF EXISTS arac_hareket;
DROP TABLE IF EXISTS transfer_talebi;
DROP TABLE IF EXISTS sube_stok;
DROP TABLE IF EXISTS tek_yon_ucreti;
DROP TABLE IF EXISTS odeme;
DROP TABLE IF EXISTS kiralama;
DROP TABLE IF EXISTS musteri;
DROP TABLE IF EXISTS arac;
DROP TABLE IF EXISTS arac_sinifi;
DROP TABLE IF EXISTS sube;
GO

-- 1. SUBE : Kiralama noktaları
CREATE TABLE sube (
    sube_id          INT IDENTITY(1,1) NOT NULL,
    ad               NVARCHAR(100) NOT NULL,
    sehir            NVARCHAR(50)  NOT NULL,
    adres            NVARCHAR(255) NULL,
    havalimani_mi    BIT           NOT NULL CONSTRAINT df_sube_havalimani DEFAULT 0,
    park_kapasitesi  INT           NOT NULL,
    CONSTRAINT pk_sube PRIMARY KEY (sube_id),
    CONSTRAINT uq_sube_ad UNIQUE (ad),
    CONSTRAINT ck_sube_kapasite CHECK (park_kapasitesi > 0)
);

-- 2. ARAC_SINIFI : Ekonomi, SUV, Lüks ve günlük taban ücret
CREATE TABLE arac_sinifi (
    sinif_id      INT IDENTITY(1,1) NOT NULL,
    ad            NVARCHAR(50)  NOT NULL,
    gunluk_ucret  DECIMAL(10,2) NOT NULL,
    CONSTRAINT pk_arac_sinifi PRIMARY KEY (sinif_id),
    CONSTRAINT uq_arac_sinifi_ad UNIQUE (ad),
    CONSTRAINT ck_arac_sinifi_ucret CHECK (gunluk_ucret > 0)
);

-- 3. ARAC : mevcut_sube_id aracın ŞU AN bağlı olduğu şubedir
CREATE TABLE arac (
    arac_id         INT IDENTITY(1,1) NOT NULL,
    plaka           NVARCHAR(15) NOT NULL,
    marka           NVARCHAR(50) NOT NULL,
    model           NVARCHAR(50) NOT NULL,
    yil             INT          NOT NULL,
    sinif_id        INT          NOT NULL,
    mevcut_sube_id  INT          NOT NULL,
    km              INT          NOT NULL CONSTRAINT df_arac_km DEFAULT 0,
    durum           VARCHAR(20)  NOT NULL CONSTRAINT df_arac_durum DEFAULT 'MUSAIT',
    CONSTRAINT pk_arac PRIMARY KEY (arac_id),
    CONSTRAINT uq_arac_plaka UNIQUE (plaka),
    CONSTRAINT fk_arac_sinif FOREIGN KEY (sinif_id) REFERENCES arac_sinifi(sinif_id),
    CONSTRAINT fk_arac_sube FOREIGN KEY (mevcut_sube_id) REFERENCES sube(sube_id),
    CONSTRAINT ck_arac_yil CHECK (yil BETWEEN 1990 AND 2100),
    CONSTRAINT ck_arac_km CHECK (km >= 0),
    CONSTRAINT ck_arac_durum CHECK (durum IN ('MUSAIT', 'KIRADA', 'BAKIMDA', 'TRANSFERDE'))
);

-- 4. MUSTERI : eposta ve ehliyet_no aday anahtardır
CREATE TABLE musteri (
    musteri_id      INT IDENTITY(1,1) NOT NULL,
    ad              NVARCHAR(50)  NOT NULL,
    soyad           NVARCHAR(50)  NOT NULL,
    telefon         VARCHAR(20)   NULL,
    eposta          NVARCHAR(100) NOT NULL,
    ehliyet_no      NVARCHAR(30)  NOT NULL,
    ehliyet_tarihi  DATE          NOT NULL,
    CONSTRAINT pk_musteri PRIMARY KEY (musteri_id),
    CONSTRAINT uq_musteri_eposta UNIQUE (eposta),
    CONSTRAINT uq_musteri_ehliyet UNIQUE (ehliyet_no)
);

-- 5. KIRALAMA : Alış ve iade şubesi ayrı tutulur (tek yön kiralama)
CREATE TABLE kiralama (
    kiralama_id         INT IDENTITY(1,1) NOT NULL,
    musteri_id          INT           NOT NULL,
    arac_id             INT           NOT NULL,
    alis_sube_id        INT           NOT NULL,
    iade_sube_id        INT           NOT NULL,
    baslangic_tarihi    DATE          NOT NULL,
    bitis_tarihi        DATE          NOT NULL,
    gercek_iade_tarihi  DATE          NULL,
    baslangic_km        INT           NOT NULL,
    bitis_km            INT           NULL,
    toplam_ucret        DECIMAL(10,2) NOT NULL,
    durum               VARCHAR(20)   NOT NULL CONSTRAINT df_kiralama_durum DEFAULT 'AKTIF',
    CONSTRAINT pk_kiralama PRIMARY KEY (kiralama_id),
    CONSTRAINT fk_kiralama_musteri FOREIGN KEY (musteri_id) REFERENCES musteri(musteri_id),
    CONSTRAINT fk_kiralama_arac FOREIGN KEY (arac_id) REFERENCES arac(arac_id),
    CONSTRAINT fk_kiralama_alis FOREIGN KEY (alis_sube_id) REFERENCES sube(sube_id),
    CONSTRAINT fk_kiralama_iade FOREIGN KEY (iade_sube_id) REFERENCES sube(sube_id),
    CONSTRAINT ck_kiralama_tarih CHECK (bitis_tarihi >= baslangic_tarihi),
    CONSTRAINT ck_kiralama_iade_tarihi CHECK (gercek_iade_tarihi >= baslangic_tarihi),
    CONSTRAINT ck_kiralama_km CHECK (baslangic_km >= 0 AND bitis_km >= baslangic_km),
    CONSTRAINT ck_kiralama_ucret CHECK (toplam_ucret >= 0),
    CONSTRAINT ck_kiralama_durum CHECK (durum IN ('AKTIF', 'TAMAMLANDI', 'IPTAL')),
    -- Tamamlanan kiralamada iade tarihi ve km boş kalamaz.
    CONSTRAINT ck_kiralama_tamam CHECK (durum <> 'TAMAMLANDI'
        OR (gercek_iade_tarihi IS NOT NULL AND bitis_km IS NOT NULL))
);

-- 6. ODEME : Bir kiralamanın birden fazla ödemesi olabilir
CREATE TABLE odeme (
    odeme_id      INT IDENTITY(1,1) NOT NULL,
    kiralama_id   INT           NOT NULL,
    tutar         DECIMAL(10,2) NOT NULL,
    odeme_turu    VARCHAR(20)   NOT NULL,
    odeme_tarihi  DATE          NOT NULL CONSTRAINT df_odeme_tarih DEFAULT CAST(GETDATE() AS DATE),
    CONSTRAINT pk_odeme PRIMARY KEY (odeme_id),
    CONSTRAINT fk_odeme_kiralama FOREIGN KEY (kiralama_id) REFERENCES kiralama(kiralama_id),
    CONSTRAINT ck_odeme_tutar CHECK (tutar > 0),
    CONSTRAINT ck_odeme_turu CHECK (odeme_turu IN ('NAKIT', 'KART', 'HAVALE'))
);

-- 7. TEK_YON_UCRETI : Şube çifti bazında ek ücret
CREATE TABLE tek_yon_ucreti (
    ucret_id        INT IDENTITY(1,1) NOT NULL,
    kaynak_sube_id  INT           NOT NULL,
    hedef_sube_id   INT           NOT NULL,
    ek_ucret        DECIMAL(10,2) NOT NULL,
    CONSTRAINT pk_tek_yon_ucreti PRIMARY KEY (ucret_id),
    CONSTRAINT uq_tek_yon_cift UNIQUE (kaynak_sube_id, hedef_sube_id),
    CONSTRAINT fk_tek_yon_kaynak FOREIGN KEY (kaynak_sube_id) REFERENCES sube(sube_id),
    CONSTRAINT fk_tek_yon_hedef FOREIGN KEY (hedef_sube_id) REFERENCES sube(sube_id),
    CONSTRAINT ck_tek_yon_ucret CHECK (ek_ucret >= 0),
    CONSTRAINT ck_tek_yon_farkli CHECK (kaynak_sube_id <> hedef_sube_id)
);

-- 8. SUBE_STOK : Şube + sınıf için MİNİMUM araç sayısı (N:M ara tablosu)
CREATE TABLE sube_stok (
    sube_id       INT NOT NULL,
    sinif_id      INT NOT NULL,
    minimum_adet  INT NOT NULL,
    CONSTRAINT pk_sube_stok PRIMARY KEY (sube_id, sinif_id),
    CONSTRAINT fk_stok_sube FOREIGN KEY (sube_id) REFERENCES sube(sube_id),
    CONSTRAINT fk_stok_sinif FOREIGN KEY (sinif_id) REFERENCES arac_sinifi(sinif_id),
    CONSTRAINT ck_stok_minimum CHECK (minimum_adet >= 0)
);

-- 9. TRANSFER_TALEBI : Şubeler arası boş araç taşıma isteği
CREATE TABLE transfer_talebi (
    transfer_id        INT IDENTITY(1,1) NOT NULL,
    arac_id            INT         NOT NULL,
    kaynak_sube_id     INT         NOT NULL,
    hedef_sube_id      INT         NOT NULL,
    talep_tarihi       DATE        NOT NULL CONSTRAINT df_transfer_tarih DEFAULT CAST(GETDATE() AS DATE),
    tamamlanma_tarihi  DATE        NULL,
    durum              VARCHAR(20) NOT NULL CONSTRAINT df_transfer_durum DEFAULT 'BEKLIYOR',
    olusturma_nedeni   VARCHAR(20) NOT NULL CONSTRAINT df_transfer_neden DEFAULT 'MANUEL',
    CONSTRAINT pk_transfer PRIMARY KEY (transfer_id),
    CONSTRAINT fk_transfer_arac FOREIGN KEY (arac_id) REFERENCES arac(arac_id),
    CONSTRAINT fk_transfer_kaynak FOREIGN KEY (kaynak_sube_id) REFERENCES sube(sube_id),
    CONSTRAINT fk_transfer_hedef FOREIGN KEY (hedef_sube_id) REFERENCES sube(sube_id),
    CONSTRAINT ck_transfer_durum CHECK (durum IN ('BEKLIYOR', 'YOLDA', 'TAMAMLANDI', 'IPTAL')),
    CONSTRAINT ck_transfer_neden CHECK (olusturma_nedeni IN ('OTOMATIK', 'MANUEL')),
    CONSTRAINT ck_transfer_farkli CHECK (kaynak_sube_id <> hedef_sube_id),
    CONSTRAINT ck_transfer_tarih CHECK (tamamlanma_tarihi >= talep_tarihi)
);

-- 10. ARAC_HAREKET : Aracın şube geçmişi. Tipe göre kiralama_id ya da transfer_id doludur.
CREATE TABLE arac_hareket (
    hareket_id      INT IDENTITY(1,1) NOT NULL,
    arac_id         INT         NOT NULL,
    kaynak_sube_id  INT         NOT NULL,
    hedef_sube_id   INT         NOT NULL,
    hareket_tipi    VARCHAR(20) NOT NULL,
    kiralama_id     INT         NULL,
    transfer_id     INT         NULL,
    hareket_tarihi  DATE        NOT NULL CONSTRAINT df_hareket_tarih DEFAULT CAST(GETDATE() AS DATE),
    km              INT         NULL,
    CONSTRAINT pk_arac_hareket PRIMARY KEY (hareket_id),
    CONSTRAINT fk_hareket_arac FOREIGN KEY (arac_id) REFERENCES arac(arac_id),
    CONSTRAINT fk_hareket_kaynak FOREIGN KEY (kaynak_sube_id) REFERENCES sube(sube_id),
    CONSTRAINT fk_hareket_hedef FOREIGN KEY (hedef_sube_id) REFERENCES sube(sube_id),
    CONSTRAINT fk_hareket_kiralama FOREIGN KEY (kiralama_id) REFERENCES kiralama(kiralama_id),
    CONSTRAINT fk_hareket_transfer FOREIGN KEY (transfer_id) REFERENCES transfer_talebi(transfer_id),
    CONSTRAINT ck_hareket_km CHECK (km >= 0),
    CONSTRAINT ck_hareket_tip CHECK (
        (hareket_tipi = 'KIRALAMA_IADE' AND kiralama_id IS NOT NULL AND transfer_id IS NULL)
     OR (hareket_tipi = 'TRANSFER'      AND transfer_id IS NOT NULL AND kiralama_id IS NULL))
);
GO

-- İNDEKSLER : Sık kullanılan birleştirme ve filtre sütunları
CREATE INDEX ix_arac_sube_sinif   ON arac(mevcut_sube_id, sinif_id, durum);
CREATE INDEX ix_kiralama_arac     ON kiralama(arac_id, baslangic_tarihi, bitis_tarihi);
CREATE INDEX ix_kiralama_musteri  ON kiralama(musteri_id);
CREATE INDEX ix_odeme_kiralama    ON odeme(kiralama_id);
CREATE INDEX ix_hareket_arac      ON arac_hareket(arac_id);
CREATE INDEX ix_transfer_durum    ON transfer_talebi(durum, hedef_sube_id);
GO
