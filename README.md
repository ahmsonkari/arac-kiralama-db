# Şubeler Arası Tek Yön Araç Kiralama ve Transfer Yönetim Sistemi

BMÜ329 Veri Tabanı Sistemleri dönem projesi, Grup 13.

| Kişi | Sorumluluk |
|------|------------|
| Ahmad (lider) | ER diyagramı, şema, normalizasyon |
| Esma | Örnek veri, trigger'lar, kiralama ve iade akışı |
| Muhammed | Prosedürler, sorgular/view'lar, transfer ve rapor modülü |

## Veri tabanı (SQL Server)
SSMS'te dosyaları **bu sırayla** açıp F5 ile çalıştırın:

1. `sql/schema.sql` (veri tabanını ve tabloları kurar, tekrar çalışırsa verileri siler)
2. `sql/seed.sql`
3. `sql/views.sql`
4. `sql/triggers.sql`
5. `sql/kiralama_iade.sql`
6. `sql/procedures.sql`

- `sql/queries/` : gereksinim sorguları
- `sql/testler.sql` : yordam ve tetikleyici testleri (veriyi değiştirmez; bazı testler bilerek hata verir)
- `sql/transactions.sql` : COMMIT / ROLLBACK senaryoları (kayıt ekler)

## Uygulama
Python 3 ve "ODBC Driver 17 (veya 18) for SQL Server" gerekir.

```
pip install -r app/requirements.txt
copy .env.example .env
```

`.env` içindeki `DB_SERVER` değerine SSMS'te bağlandığınız sunucu adını yazın. Sonra:

```
cd app
python app.py
```

Tarayıcıda http://127.0.0.1:5000 adresini açın.
