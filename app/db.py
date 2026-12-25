"""SQL Server bağlantısı ve sorgu yardımcıları."""
import os
import re
from contextlib import closing
from datetime import date
from decimal import Decimal
from pathlib import Path

import pyodbc
from dotenv import load_dotenv

# Hata sonrası yarım kalan bağlantı sonraki isteğe verilmesin diye havuz kapalıdır.
pyodbc.pooling = False

load_dotenv(Path(__file__).resolve().parent.parent / ".env")


def _baglanti_metni():
    parcalar = [
        "DRIVER={%s}" % os.getenv("DB_DRIVER", "ODBC Driver 17 for SQL Server"),
        "SERVER=" + os.getenv("DB_SERVER", "localhost"),
        "DATABASE=" + os.getenv("DB_NAME", "arac_kiralama"),
        "TrustServerCertificate=yes",
    ]
    if os.getenv("DB_USER"):
        parcalar += ["UID=" + os.environ["DB_USER"], "PWD=" + os.getenv("DB_PASSWORD", "")]
    else:
        parcalar.append("Trusted_Connection=yes")
    return ";".join(parcalar)


def _json_deger(v):
    if isinstance(v, Decimal):
        return float(v)
    if isinstance(v, date):
        return v.isoformat()
    return v


def calistir(sql, *parametreler):
    """Komutu çalıştırır, varsa sonuç satırlarını sözlük listesi olarak döndürür.

    Değerler her zaman ? parametresiyle gider; SQL metnine eklenmez
    (SQL enjeksiyonuna karşı).
    """
    with closing(pyodbc.connect(_baglanti_metni(), autocommit=True, timeout=5)) as con:
        cur = con.cursor()
        cur.execute("SET NOCOUNT ON; " + sql, parametreler)
        while cur.description is None:
            if not cur.nextset():
                return []
        sutunlar = [s[0] for s in cur.description]
        satirlar = [dict(zip(sutunlar, map(_json_deger, satir))) for satir in cur.fetchall()]
        while cur.nextset():  # sonraki komutlarda hata varsa burada ortaya çıkar
            pass
        return satirlar


def hata_coz(hata):
    """pyodbc hatasını (HTTP kodu, kullanıcı mesajı) çiftine çevirir."""
    metin = str(hata.args[1]) if len(hata.args) > 1 else str(hata)
    no = re.search(r"\((\d+)\)", metin)
    no = int(no.group(1)) if no else 0
    if no >= 50000:  # yordam ve tetikleyicilerdeki THROW mesajları
        mesaj = re.sub(r"^(\[[^\]]*\]\s*)+", "", metin)
        return 400, re.split(r"\s*\(\d+\)", mesaj)[0]
    if no in (2601, 2627):
        return 409, "Bu kayıt zaten var (plaka, e-posta veya ehliyet no)."
    if no == 547:
        return 409, "Kayıt başka kayıtlara bağlı ya da değer kurallara uymuyor."
    if no in (241, 245, 295, 8114, 8115):
        return 400, "Tarih veya sayı biçimi hatalı."
    return 500, "Veri tabanı hatası oluştu."
