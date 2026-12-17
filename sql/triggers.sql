-- triggers.sql
-- Proje tetikleyicileri
-- Calistirmadan once schema.sql dosyasini calistirin.

-- 1. Ayni arac icin cakisan aktif kiralamalari engeller.
CREATE OR REPLACE FUNCTION fn_kiralama_tarih_kontrol()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.durum = 'AKTIF' AND EXISTS (
        SELECT 1
        FROM kiralama k
        WHERE k.arac_id = NEW.arac_id
          AND k.durum = 'AKTIF'
          AND k.kiralama_id IS DISTINCT FROM NEW.kiralama_id
          AND k.baslangic_tarihi <= NEW.bitis_tarihi
          AND k.bitis_tarihi >= NEW.baslangic_tarihi
    ) THEN
        RAISE EXCEPTION
            'Bu arac secilen tarihlerde baska bir aktif kiralamaya ayrilmistir.';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_kiralama_tarih_kontrol ON kiralama;

CREATE TRIGGER trg_kiralama_tarih_kontrol
BEFORE INSERT OR UPDATE OF arac_id, baslangic_tarihi, bitis_tarihi, durum
ON kiralama
FOR EACH ROW
EXECUTE FUNCTION fn_kiralama_tarih_kontrol();


-- 2. Kiralama tamamlandiginda aracin iade subesini ve kilometre bilgisini gunceller.
-- Ayrica arac_hareket tablosuna iade hareketi ekler.
CREATE OR REPLACE FUNCTION fn_iade_sonrasi_arac_guncelle()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_eski_sube_id INT;
BEGIN
    IF OLD.durum IS DISTINCT FROM 'TAMAMLANDI'
       AND NEW.durum = 'TAMAMLANDI'
       AND NEW.gercek_iade_tarihi IS NOT NULL THEN

        SELECT mevcut_sube_id
        INTO v_eski_sube_id
        FROM arac
        WHERE arac_id = NEW.arac_id
        FOR UPDATE;

        UPDATE arac
        SET mevcut_sube_id = NEW.iade_sube_id,
            km = COALESCE(NEW.bitis_km, km),
            durum = 'MUSAIT'
        WHERE arac_id = NEW.arac_id;

        INSERT INTO arac_hareket
            (arac_id, kaynak_sube_id, hedef_sube_id,
             hareket_tipi, kiralama_id, transfer_id,
             hareket_tarihi, km)
        VALUES
            (NEW.arac_id, v_eski_sube_id, NEW.iade_sube_id,
             'KIRALAMA_IADE', NEW.kiralama_id, NULL,
             NEW.gercek_iade_tarihi, NEW.bitis_km);
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_iade_sonrasi_arac_guncelle ON kiralama;

CREATE TRIGGER trg_iade_sonrasi_arac_guncelle
AFTER UPDATE OF durum ON kiralama
FOR EACH ROW
EXECUTE FUNCTION fn_iade_sonrasi_arac_guncelle();


-- 3. Musait arac sayisi minimum stok miktarinin altina dusunce
-- baska bir subeden otomatik transfer talebi olusturur.
CREATE OR REPLACE FUNCTION fn_minimum_stok_transfer()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_minimum INT;
    v_musait_sayisi INT;
    v_transfer_arac_id INT;
    v_kaynak_sube_id INT;
BEGIN
    IF NEW.durum <> 'KIRADA'
       OR OLD.durum IS NOT DISTINCT FROM NEW.durum THEN
        RETURN NEW;
    END IF;

    SELECT COALESCE(minimum_adet, 0)
    INTO v_minimum
    FROM sube_stok
    WHERE sube_id = NEW.mevcut_sube_id
      AND sinif_id = NEW.sinif_id;

    IF NOT FOUND THEN
        v_minimum := 0;
    END IF;

    SELECT COUNT(*)
    INTO v_musait_sayisi
    FROM arac
    WHERE mevcut_sube_id = NEW.mevcut_sube_id
      AND sinif_id = NEW.sinif_id
      AND durum = 'MUSAIT';

    IF v_musait_sayisi < v_minimum THEN
        SELECT a.arac_id, a.mevcut_sube_id
        INTO v_transfer_arac_id, v_kaynak_sube_id
        FROM arac a
        WHERE a.sinif_id = NEW.sinif_id
          AND a.durum = 'MUSAIT'
          AND a.mevcut_sube_id <> NEW.mevcut_sube_id
          AND (
              SELECT COUNT(*)
              FROM arac b
              WHERE b.mevcut_sube_id = a.mevcut_sube_id
                AND b.sinif_id = a.sinif_id
                AND b.durum = 'MUSAIT'
          ) > COALESCE((
              SELECT s.minimum_adet
              FROM sube_stok s
              WHERE s.sube_id = a.mevcut_sube_id
                AND s.sinif_id = a.sinif_id
          ), 0)
        ORDER BY a.arac_id
        LIMIT 1
        FOR UPDATE OF a SKIP LOCKED;

        IF v_transfer_arac_id IS NOT NULL THEN
            INSERT INTO transfer_talebi
                (arac_id, kaynak_sube_id, hedef_sube_id,
                 talep_tarihi, durum, olusturma_nedeni)
            VALUES
                (v_transfer_arac_id, v_kaynak_sube_id,
                 NEW.mevcut_sube_id, CURRENT_DATE,
                 'BEKLIYOR', 'OTOMATIK');

            UPDATE arac
            SET durum = 'TRANSFERDE'
            WHERE arac_id = v_transfer_arac_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_minimum_stok_transfer ON arac;

CREATE TRIGGER trg_minimum_stok_transfer
AFTER UPDATE OF durum ON arac
FOR EACH ROW
EXECUTE FUNCTION fn_minimum_stok_transfer();
