-- kiralama_iade.sql
-- Kiralama ve iade islemleri icin yardimci fonksiyonlar.
-- Once schema.sql ve triggers.sql dosyalarini calistirin.

-- Yeni kiralama kaydi olusturur ve aracin durumunu KIRADA yapar.
CREATE OR REPLACE FUNCTION fn_kiralama_baslat(
    p_musteri_id INT,
    p_arac_id INT,
    p_alis_sube_id INT,
    p_iade_sube_id INT,
    p_baslangic_tarihi DATE,
    p_bitis_tarihi DATE,
    p_toplam_ucret NUMERIC(10,2)
)
RETURNS INT
LANGUAGE plpgsql
AS $$
DECLARE
    v_kiralama_id INT;
    v_arac_sube_id INT;
    v_arac_durum VARCHAR(20);
    v_baslangic_km INT;
BEGIN
    IF p_bitis_tarihi < p_baslangic_tarihi THEN
        RAISE EXCEPTION 'Bitis tarihi baslangic tarihinden once olamaz.';
    END IF;

    SELECT mevcut_sube_id, durum, km
    INTO v_arac_sube_id, v_arac_durum, v_baslangic_km
    FROM arac
    WHERE arac_id = p_arac_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Arac bulunamadi.';
    END IF;

    IF v_arac_durum <> 'MUSAIT' THEN
        RAISE EXCEPTION 'Arac kiralama icin musait degil.';
    END IF;

    IF v_arac_sube_id <> p_alis_sube_id THEN
        RAISE EXCEPTION 'Arac secilen alis subesinde bulunmuyor.';
    END IF;

    INSERT INTO kiralama
        (musteri_id, arac_id, alis_sube_id, iade_sube_id,
         baslangic_tarihi, bitis_tarihi, baslangic_km,
         toplam_ucret, durum)
    VALUES
        (p_musteri_id, p_arac_id, p_alis_sube_id, p_iade_sube_id,
         p_baslangic_tarihi, p_bitis_tarihi, v_baslangic_km,
         p_toplam_ucret, 'AKTIF')
    RETURNING kiralama_id INTO v_kiralama_id;

    UPDATE arac
    SET durum = 'KIRADA'
    WHERE arac_id = p_arac_id;

    RETURN v_kiralama_id;
END;
$$;


-- Kiralamayi tamamlar. Arac bilgileri ve hareket kaydi
-- trg_iade_sonrasi_arac_guncelle tetikleyicisi tarafindan guncellenir.
CREATE OR REPLACE FUNCTION fn_kiralama_iade(
    p_kiralama_id INT,
    p_gercek_iade_tarihi DATE,
    p_bitis_km INT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_baslangic_km INT;
    v_durum VARCHAR(20);
BEGIN
    SELECT baslangic_km, durum
    INTO v_baslangic_km, v_durum
    FROM kiralama
    WHERE kiralama_id = p_kiralama_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Kiralama kaydi bulunamadi.';
    END IF;

    IF v_durum <> 'AKTIF' THEN
        RAISE EXCEPTION 'Sadece aktif kiralama iade edilebilir.';
    END IF;

    IF p_gercek_iade_tarihi IS NULL THEN
        RAISE EXCEPTION 'Iade tarihi bos olamaz.';
    END IF;

    IF p_bitis_km IS NULL OR p_bitis_km < v_baslangic_km THEN
        RAISE EXCEPTION 'Iade kilometresi baslangic kilometresinden kucuk olamaz.';
    END IF;

    UPDATE kiralama
    SET gercek_iade_tarihi = p_gercek_iade_tarihi,
        bitis_km = p_bitis_km,
        durum = 'TAMAMLANDI'
    WHERE kiralama_id = p_kiralama_id;
END;
$$;


-- Transfer islemini tamamlar.
-- Araci hedef subeye aktarir ve hareket kaydi olusturur.
CREATE OR REPLACE FUNCTION fn_transfer_tamamla(
    p_transfer_id INT
)
RETURNS VOID
LANGUAGE plpgsql
AS $$
DECLARE
    v_arac_id INT;
    v_kaynak_sube_id INT;
    v_hedef_sube_id INT;
    v_transfer_durum VARCHAR(20);
    v_arac_sube_id INT;
    v_arac_durum VARCHAR(20);
    v_km INT;
BEGIN
    SELECT arac_id, kaynak_sube_id, hedef_sube_id, durum
    INTO v_arac_id, v_kaynak_sube_id,
         v_hedef_sube_id, v_transfer_durum
    FROM transfer_talebi
    WHERE transfer_id = p_transfer_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Transfer talebi bulunamadi.';
    END IF;

    IF v_transfer_durum NOT IN ('BEKLIYOR', 'YOLDA') THEN
        RAISE EXCEPTION 'Transfer tamamlanamaz. Gecersiz durum.';
    END IF;

    SELECT mevcut_sube_id, durum, km
    INTO v_arac_sube_id, v_arac_durum, v_km
    FROM arac
    WHERE arac_id = v_arac_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Arac bulunamadi.';
    END IF;

    IF v_arac_durum <> 'TRANSFERDE'
       OR v_arac_sube_id <> v_kaynak_sube_id THEN
        RAISE EXCEPTION 'Arac transfer icin uygun durumda degil.';
    END IF;

    UPDATE arac
    SET mevcut_sube_id = v_hedef_sube_id,
        durum = 'MUSAIT'
    WHERE arac_id = v_arac_id;

    UPDATE transfer_talebi
    SET durum = 'TAMAMLANDI',
        tamamlanma_tarihi = CURRENT_DATE
    WHERE transfer_id = p_transfer_id;

    INSERT INTO arac_hareket
        (arac_id, kaynak_sube_id, hedef_sube_id,
         hareket_tipi, kiralama_id, transfer_id,
         hareket_tarihi, km)
    VALUES
        (v_arac_id, v_kaynak_sube_id, v_hedef_sube_id,
         'TRANSFER', NULL, p_transfer_id,
         CURRENT_DATE, v_km);
END;
$$;


-- Ornek kullanim:
-- SELECT fn_kiralama_baslat(1, 1, 1, 1, DATE '2027-01-10', DATE '2027-01-12', 2000.00);
-- SELECT fn_kiralama_iade(4, DATE '2027-01-12', 25200);
