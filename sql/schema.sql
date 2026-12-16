-- schema.sql : Tablo tanımları, birincil/yabancı anahtarlar, kısıtlar
-- Sorumlu: Ahmet
-- ====================================================================

-- Yeniden çalıştırılabilsin diye önce tablolar (ters sırayla) silinir.
DROP TABLE IF EXISTS arac_hareket     CASCADE;
DROP TABLE IF EXISTS transfer_talebi  CASCADE;
DROP TABLE IF EXISTS sube_stok        CASCADE;
DROP TABLE IF EXISTS tek_yon_ucreti   CASCADE;
DROP TABLE IF EXISTS odeme            CASCADE;
DROP TABLE IF EXISTS kiralama         CASCADE;
DROP TABLE IF EXISTS musteri          CASCADE;
DROP TABLE IF EXISTS arac             CASCADE;
DROP TABLE IF EXISTS arac_sinifi      CASCADE;
DROP TABLE IF EXISTS sube             CASCADE;

-- ---------------------------------------------------------------------
-- 1. SUBE : Kiralama noktaları (havalimanı olabilir)
-- ---------------------------------------------------------------------
CREATE TABLE sube (
    sube_id          SERIAL        PRIMARY KEY,
    ad               VARCHAR(100)  NOT NULL,
    sehir            VARCHAR(50)   NOT NULL,
    adres            VARCHAR(255),
    havalimani_mi    BOOLEAN       NOT NULL DEFAULT FALSE,
    park_kapasitesi  INT           NOT NULL CHECK (park_kapasitesi > 0)
);

-- ---------------------------------------------------------------------
-- 2. ARAC_SINIFI : Ekonomi, SUV, lüks... ve günlük taban ücret
-- ---------------------------------------------------------------------
CREATE TABLE arac_sinifi (
    sinif_id      SERIAL         PRIMARY KEY,
    ad            VARCHAR(50)    NOT NULL UNIQUE,
    gunluk_ucret  NUMERIC(10,2)  NOT NULL CHECK (gunluk_ucret > 0)
);

-- ---------------------------------------------------------------------
-- 3. ARAC : Filodaki araçlar. mevcut_sube_id aracın ŞU AN bulunduğu şubedir.
--    Geçmiş hareketler arac_hareket tablosunda tutulur.
-- ---------------------------------------------------------------------
CREATE TABLE arac (
    arac_id          SERIAL       PRIMARY KEY,
    plaka            VARCHAR(15)  NOT NULL UNIQUE,
    marka            VARCHAR(50)  NOT NULL,
    model            VARCHAR(50)  NOT NULL,
    yil              INT          NOT NULL CHECK (yil BETWEEN 1990 AND 2100),
    sinif_id         INT          NOT NULL REFERENCES arac_sinifi(sinif_id),
    mevcut_sube_id   INT          NOT NULL REFERENCES sube(sube_id),
    km               INT          NOT NULL DEFAULT 0 CHECK (km >= 0),
    durum            VARCHAR(20)  NOT NULL DEFAULT 'MUSAIT'
                     CHECK (durum IN ('MUSAIT', 'KIRADA', 'BAKIMDA', 'TRANSFERDE'))
);

-- ---------------------------------------------------------------------
-- 4. MUSTERI : Kiralayan kişiler
-- ---------------------------------------------------------------------
CREATE TABLE musteri (
    musteri_id      SERIAL        PRIMARY KEY,
    ad              VARCHAR(50)   NOT NULL,
    soyad           VARCHAR(50)   NOT NULL,
    telefon         VARCHAR(20),
    eposta          VARCHAR(100)  UNIQUE,
    ehliyet_no      VARCHAR(30)   NOT NULL UNIQUE,
    ehliyet_tarihi  DATE          NOT NULL
);

-- ---------------------------------------------------------------------
-- 5. KIRALAMA : Alış şubesi ve iade şubesi ayrı tutulur (tek yön kiralama).
--    iade_sube_id <> alis_sube_id ise tek yön ücreti uygulanır.
--    NOT: Aynı araca çakışan tarihli kiralama engeli triggers.sql içinde (B).
-- ---------------------------------------------------------------------
CREATE TABLE kiralama (
    kiralama_id         SERIAL         PRIMARY KEY,
    musteri_id          INT            NOT NULL REFERENCES musteri(musteri_id),
    arac_id             INT            NOT NULL REFERENCES arac(arac_id),
    alis_sube_id        INT            NOT NULL REFERENCES sube(sube_id),
    iade_sube_id        INT            NOT NULL REFERENCES sube(sube_id),
    baslangic_tarihi    DATE           NOT NULL,
    bitis_tarihi        DATE           NOT NULL,
    gercek_iade_tarihi  DATE,
    baslangic_km        INT            CHECK (baslangic_km >= 0),
    bitis_km            INT,
    toplam_ucret        NUMERIC(10,2)  CHECK (toplam_ucret >= 0),
    durum               VARCHAR(20)    NOT NULL DEFAULT 'AKTIF'
                        CHECK (durum IN ('AKTIF', 'TAMAMLANDI', 'IPTAL')),
    CHECK (bitis_tarihi >= baslangic_tarihi),
    CHECK (bitis_km IS NULL OR bitis_km >= baslangic_km)
);

-- ---------------------------------------------------------------------
-- 6. ODEME : Bir kiralamaya ait ödemeler (peşinat, kalan, depozito vb.)
-- ---------------------------------------------------------------------
CREATE TABLE odeme (
    odeme_id      SERIAL         PRIMARY KEY,
    kiralama_id   INT            NOT NULL REFERENCES kiralama(kiralama_id),
    tutar         NUMERIC(10,2)  NOT NULL CHECK (tutar > 0),
    odeme_turu    VARCHAR(20)    NOT NULL
                  CHECK (odeme_turu IN ('NAKIT', 'KART', 'HAVALE')),
    odeme_tarihi  DATE           NOT NULL DEFAULT CURRENT_DATE
);

-- ---------------------------------------------------------------------
-- 7. TEK_YON_UCRETI : Şube çifti bazında ek ücret (örn. Kars -> Erzurum)
-- ---------------------------------------------------------------------
CREATE TABLE tek_yon_ucreti (
    ucret_id         SERIAL         PRIMARY KEY,
    kaynak_sube_id   INT            NOT NULL REFERENCES sube(sube_id),
    hedef_sube_id    INT            NOT NULL REFERENCES sube(sube_id),
    ek_ucret         NUMERIC(10,2)  NOT NULL CHECK (ek_ucret >= 0),
    UNIQUE (kaynak_sube_id, hedef_sube_id),
    CHECK (kaynak_sube_id <> hedef_sube_id)
);

-- ---------------------------------------------------------------------
-- 8. SUBE_STOK : Şube + sınıf için MİNİMUM araç sayısı (N:M ara tablosu).
--    Mevcut araç sayısı burada tutulmaz; arac tablosundan VIEW ile hesaplanır
--    (aynı bilgi iki yerde durmasın diye).
-- ---------------------------------------------------------------------
CREATE TABLE sube_stok (
    sube_id      INT  NOT NULL REFERENCES sube(sube_id),
    sinif_id     INT  NOT NULL REFERENCES arac_sinifi(sinif_id),
    minimum_adet INT  NOT NULL CHECK (minimum_adet >= 0),
    PRIMARY KEY (sube_id, sinif_id)
);

-- ---------------------------------------------------------------------
-- 9. TRANSFER_TALEBI : Şubeler arası boş araç taşıma isteği
-- ---------------------------------------------------------------------
CREATE TABLE transfer_talebi (
    transfer_id        SERIAL       PRIMARY KEY,
    arac_id            INT          NOT NULL REFERENCES arac(arac_id),
    kaynak_sube_id     INT          NOT NULL REFERENCES sube(sube_id),
    hedef_sube_id      INT          NOT NULL REFERENCES sube(sube_id),
    talep_tarihi       DATE         NOT NULL DEFAULT CURRENT_DATE,
    tamamlanma_tarihi  DATE,
    durum              VARCHAR(20)  NOT NULL DEFAULT 'BEKLIYOR'
                       CHECK (durum IN ('BEKLIYOR', 'YOLDA', 'TAMAMLANDI', 'IPTAL')),
    olusturma_nedeni   VARCHAR(20)  NOT NULL DEFAULT 'MANUEL'
                       CHECK (olusturma_nedeni IN ('OTOMATIK', 'MANUEL')),
    CHECK (kaynak_sube_id <> hedef_sube_id),
    CHECK (tamamlanma_tarihi IS NULL OR tamamlanma_tarihi >= talep_tarihi)
);

-- ---------------------------------------------------------------------
-- 10. ARAC_HAREKET : Aracın şubeler arası geçmişi
--     hareket_tipi KIRALAMA_IADE ise kiralama_id dolu, transfer_id boş;
--     TRANSFER ise transfer_id dolu, kiralama_id boş.
-- ---------------------------------------------------------------------
CREATE TABLE arac_hareket (
    hareket_id       SERIAL       PRIMARY KEY,
    arac_id          INT          NOT NULL REFERENCES arac(arac_id),
    kaynak_sube_id   INT          NOT NULL REFERENCES sube(sube_id),
    hedef_sube_id    INT          NOT NULL REFERENCES sube(sube_id),
    hareket_tipi     VARCHAR(20)  NOT NULL
                     CHECK (hareket_tipi IN ('KIRALAMA_IADE', 'TRANSFER')),
    kiralama_id      INT          REFERENCES kiralama(kiralama_id),
    transfer_id      INT          REFERENCES transfer_talebi(transfer_id),
    hareket_tarihi   DATE         NOT NULL DEFAULT CURRENT_DATE,
    km               INT          CHECK (km >= 0),
    CHECK (
        (hareket_tipi = 'KIRALAMA_IADE' AND kiralama_id IS NOT NULL AND transfer_id IS NULL)
        OR
        (hareket_tipi = 'TRANSFER'      AND transfer_id IS NOT NULL AND kiralama_id IS NULL)
    )
);

-- ---------------------------------------------------------------------
-- İNDEKSLER : Sık kullanılan birleştirme ve filtreleme sütunları
-- ---------------------------------------------------------------------
CREATE INDEX idx_arac_mevcut_sube  ON arac(mevcut_sube_id);
CREATE INDEX idx_arac_durum        ON arac(durum);
CREATE INDEX idx_kiralama_arac     ON kiralama(arac_id, baslangic_tarihi, bitis_tarihi);
CREATE INDEX idx_kiralama_musteri  ON kiralama(musteri_id);
CREATE INDEX idx_hareket_arac      ON arac_hareket(arac_id);
CREATE INDEX idx_transfer_durum    ON transfer_talebi(durum);
