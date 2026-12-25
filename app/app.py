"""Araç kiralama Web API'si. Çalıştırma: python app.py -> http://127.0.0.1:5000"""
import pyodbc
from flask import Flask, abort, jsonify, request

from db import calistir, hata_coz

app = Flask(__name__, static_folder="static", static_url_path="")
app.json.ensure_ascii = False
app.json.sort_keys = False


@app.errorhandler(pyodbc.Error)
def veritabani_hatasi(hata):
    kod, mesaj = hata_coz(hata)
    if kod == 500:
        app.logger.error("Veri tabanı hatası: %s", hata)
    return jsonify(hata=mesaj), kod


@app.errorhandler(400)
@app.errorhandler(404)
def istek_hatasi(hata):
    return jsonify(hata=hata.description), hata.code


def govde(*alanlar):
    """JSON gövdesinden istenen alanları sırayla alır; eksik alan varsa 400 döner."""
    veri = request.get_json(silent=True)
    if not isinstance(veri, dict):
        abort(400, "JSON gövdesi gerekli.")
    eksik = [a for a in alanlar if veri.get(a) in (None, "")]
    if eksik:
        abort(400, "Eksik alan: " + ", ".join(eksik))
    return [veri[a] for a in alanlar]


def bul(satirlar):
    if not satirlar:
        abort(404, "Kayıt bulunamadı.")
    return jsonify(satirlar[0])


@app.get("/")
def ana_sayfa():
    return app.send_static_file("index.html")


# ---------- Tanımlar ----------
@app.get("/api/subeler")
def subeler():
    return jsonify(calistir("SELECT sube_id, ad, sehir FROM sube ORDER BY ad"))


@app.get("/api/siniflar")
def siniflar():
    return jsonify(calistir("SELECT sinif_id, ad, gunluk_ucret FROM arac_sinifi ORDER BY gunluk_ucret"))


# ---------- Araçlar (FR-01, FR-03, FR-13) ----------
@app.get("/api/araclar")
def araclar():
    kosul, degerler = "1 = 1", []
    if request.args.get("sube", type=int):
        kosul += " AND a.mevcut_sube_id = ?"
        degerler.append(request.args.get("sube", type=int))
    if request.args.get("durum"):
        kosul += " AND a.durum = ?"
        degerler.append(request.args["durum"])
    return jsonify(calistir("""
        SELECT a.arac_id, a.plaka, a.marka, a.model, a.yil, c.ad AS sinif,
               s.ad AS sube, a.km, a.durum
        FROM arac a
        JOIN arac_sinifi c ON c.sinif_id = a.sinif_id
        JOIN sube s ON s.sube_id = a.mevcut_sube_id
        WHERE """ + kosul + " ORDER BY a.plaka", *degerler))


@app.post("/api/araclar")
def arac_ekle():
    d = govde("plaka", "marka", "model", "yil", "sinif_id", "mevcut_sube_id", "km")
    return jsonify(calistir("""
        INSERT INTO arac (plaka, marka, model, yil, sinif_id, mevcut_sube_id, km)
        VALUES (?, ?, ?, ?, ?, ?, ?);
        SELECT CAST(SCOPE_IDENTITY() AS INT) AS arac_id""", *d)[0]), 201


@app.put("/api/araclar/<int:arac_id>")
def arac_guncelle(arac_id):
    km, durum = govde("km", "durum")
    if durum not in ("MUSAIT", "BAKIMDA"):
        abort(400, "Durum yalnızca MUSAIT veya BAKIMDA yapılabilir.")
    # Kiradaki ya da transferdeki aracın durumu elle değiştirilemez.
    satir = calistir("""
        UPDATE arac SET km = ?, durum = ?
        WHERE arac_id = ? AND durum IN ('MUSAIT', 'BAKIMDA');
        SELECT arac_id, km, durum FROM arac WHERE arac_id = ? AND @@ROWCOUNT = 1""",
        km, durum, arac_id, arac_id)
    if not satir:
        abort(400, "Araç bulunamadı ya da kirada/transferde.")
    return jsonify(satir[0])


@app.delete("/api/araclar/<int:arac_id>")
def arac_sil(arac_id):
    return bul(calistir("DELETE FROM arac WHERE arac_id = ?; SELECT 1 AS silindi WHERE @@ROWCOUNT = 1", arac_id))


@app.get("/api/araclar/<int:arac_id>/gecmis")
def arac_gecmisi(arac_id):
    return jsonify(calistir("""
        SELECT hareket_tarihi, hareket_tipi, kaynak, hedef, km
        FROM vw_arac_gecmisi WHERE arac_id = ? ORDER BY hareket_id""", arac_id))


# ---------- Müşteriler (FR-02) ----------
@app.get("/api/musteriler")
def musteriler():
    ara = "%" + request.args.get("ara", "") + "%"
    return jsonify(calistir("""
        SELECT musteri_id, ad, soyad, telefon, eposta, ehliyet_no, ehliyet_tarihi
        FROM musteri WHERE ad + N' ' + soyad LIKE ? ORDER BY ad, soyad""", ara))


@app.post("/api/musteriler")
def musteri_ekle():
    d = govde("ad", "soyad", "telefon", "eposta", "ehliyet_no", "ehliyet_tarihi")
    return jsonify(calistir("""
        INSERT INTO musteri (ad, soyad, telefon, eposta, ehliyet_no, ehliyet_tarihi)
        OUTPUT inserted.musteri_id VALUES (?, ?, ?, ?, ?, ?)""", *d)[0]), 201


@app.put("/api/musteriler/<int:musteri_id>")
def musteri_guncelle(musteri_id):
    telefon, eposta = govde("telefon", "eposta")
    return bul(calistir("""
        UPDATE musteri SET telefon = ?, eposta = ?
        OUTPUT inserted.musteri_id, inserted.telefon, inserted.eposta
        WHERE musteri_id = ?""", telefon, eposta, musteri_id))


@app.delete("/api/musteriler/<int:musteri_id>")
def musteri_sil(musteri_id):
    return bul(calistir("DELETE FROM musteri OUTPUT 1 AS silindi WHERE musteri_id = ?", musteri_id))


# ---------- Kiralama (FR-04 .. FR-08) ----------
@app.get("/api/fiyat")
def fiyat():
    a = request.args
    satir = calistir("""
        SELECT dbo.fn_fiyat_hesapla(arac_id, mevcut_sube_id, ?, ?, ?) AS toplam
        FROM arac WHERE arac_id = ?""",
        a.get("iade_sube_id", type=int), a.get("baslangic") or None,
        a.get("bitis") or None, a.get("arac_id", type=int))
    if not satir or satir[0]["toplam"] is None:
        abort(400, "Fiyat hesaplanamadı. Araç, şube ve tarihleri kontrol edin.")
    return jsonify(satir[0])


@app.get("/api/kiralamalar")
def kiralamalar():
    return jsonify(calistir("SELECT * FROM vw_kiralama_detay ORDER BY kiralama_id DESC"))


@app.post("/api/kiralamalar")
def kiralama_olustur():
    d = govde("musteri_id", "arac_id", "iade_sube_id", "baslangic", "bitis")
    veri = request.get_json()
    return jsonify(calistir("""
        DECLARE @id INT;
        EXEC usp_kiralama_olustur ?, ?, ?, ?, ?, ?, ?, @kiralama_id = @id OUTPUT;
        SELECT kiralama_id, toplam_ucret, kalan FROM vw_kiralama_detay WHERE kiralama_id = @id""",
        *d, veri.get("pesinat") or None, veri.get("odeme_turu") or "KART")[0]), 201


@app.post("/api/kiralamalar/<int:kiralama_id>/iade")
def kiralama_iade(kiralama_id):
    calistir("EXEC usp_kiralama_iade ?, ?, ?", kiralama_id, *govde("iade_tarihi", "bitis_km"))
    return jsonify(durum="TAMAMLANDI")


@app.post("/api/kiralamalar/<int:kiralama_id>/iptal")
def kiralama_iptal(kiralama_id):
    calistir("EXEC usp_kiralama_iptal ?", kiralama_id)
    return jsonify(durum="IPTAL")


@app.post("/api/kiralamalar/<int:kiralama_id>/odemeler")
def odeme_ekle(kiralama_id):
    calistir("EXEC usp_odeme_ekle ?, ?, ?", kiralama_id, *govde("tutar", "odeme_turu"))
    return jsonify(durum="KAYDEDILDI"), 201


# ---------- Transfer (FR-09 .. FR-12) ----------
@app.get("/api/transferler")
def transferler():
    return jsonify(calistir("SELECT * FROM vw_transfer_detay ORDER BY transfer_id DESC"))


@app.post("/api/transferler")
def transfer_olustur():
    return jsonify(calistir("""
        DECLARE @id INT;
        EXEC usp_transfer_olustur ?, ?, @transfer_id = @id OUTPUT;
        SELECT @id AS transfer_id""", *govde("arac_id", "hedef_sube_id"))[0]), 201


TRANSFER_ISLEMLERI = {
    "yola-cikar": "EXEC usp_transfer_yola_cikar ?",
    "tamamla": "EXEC usp_transfer_tamamla ?",
    "iptal": "EXEC usp_transfer_iptal ?",
}


@app.post("/api/transferler/<int:transfer_id>/<islem>")
def transfer_islemi(transfer_id, islem):
    if islem not in TRANSFER_ISLEMLERI:
        abort(404, "Bilinmeyen işlem.")
    calistir(TRANSFER_ISLEMLERI[islem], transfer_id)
    return bul(calistir("SELECT transfer_id, durum FROM transfer_talebi WHERE transfer_id = ?", transfer_id))


@app.post("/api/transferler/dengele")
def stok_dengele():
    return jsonify(calistir("""
        DECLARE @n INT; EXEC usp_stok_dengele @n OUTPUT; SELECT @n AS acilan""")[0])


# ---------- Raporlar (FR-09, FR-14, FR-15) ----------
RAPORLAR = {
    "stok": "SELECT sube, sinif, minimum_adet, musait, gelen, eksik FROM vw_sube_stok_durumu ORDER BY eksik DESC, sube, sinif",
    "gelir": "SELECT ay, sube, kiralama_sayisi, gelir FROM vw_sube_aylik_gelir ORDER BY ay DESC, gelir DESC",
    "akis": "SELECT sube, giden, gelen, net FROM vw_sube_akis ORDER BY net, sube",
    "guzergah": "SELECT al.ad AS alis_subesi, ia.ad AS iade_subesi, COUNT(*) AS kiralama_sayisi, "
                "SUM(k.toplam_ucret) AS gelir FROM kiralama k "
                "JOIN sube al ON al.sube_id = k.alis_sube_id JOIN sube ia ON ia.sube_id = k.iade_sube_id "
                "WHERE k.alis_sube_id <> k.iade_sube_id AND k.durum <> 'IPTAL' "
                "GROUP BY al.ad, ia.ad ORDER BY kiralama_sayisi DESC, gelir DESC",
    "musteri": "WITH h AS (SELECT musteri_id, COUNT(*) AS kiralama_sayisi, SUM(toplam_ucret) AS gelir "
               "FROM kiralama WHERE durum <> 'IPTAL' GROUP BY musteri_id) "
               "SELECT m.ad + N' ' + m.soyad AS musteri, h.kiralama_sayisi, h.gelir "
               "FROM h JOIN musteri m ON m.musteri_id = h.musteri_id "
               "WHERE h.gelir > (SELECT AVG(gelir) FROM h) ORDER BY h.gelir DESC",
    "takip": "SELECT kiralama_id, musteri, telefon, plaka, bitis_tarihi, gecikme_gun, kalan "
             "FROM vw_kiralama_detay WHERE gecikme_gun > 0 OR kalan > 0 ORDER BY gecikme_gun DESC, kalan DESC",
}


@app.get("/api/raporlar/<ad>")
def rapor(ad):
    if ad not in RAPORLAR:
        abort(404, "Rapor bulunamadı.")
    return jsonify(calistir(RAPORLAR[ad]))


if __name__ == "__main__":
    app.run(host="127.0.0.1", port=5000)
