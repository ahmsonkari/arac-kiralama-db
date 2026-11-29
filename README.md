# Şubeler Arası Tek Yön Araç Kiralama ve Transfer Yönetim Sistemi

Veri Tabanı Sistemleri dersi dönem projesi (2026).

## Proje Özeti
Araçların bir şubeden alınıp başka bir şubeye bırakılabildiği (tek yön) kiralama sistemi.
Şubeler arası araç dengesizliği oluştuğunda transfer talepleri üretilir ve takip edilir.

## Ekip
| Kişi | Sorumluluk | Rol |
|------|------------|-----|
| Ahmet (lider) | ER diyagramı, şema, müşteri/araç/şube modülü | Lider |
| Asma | Örnek veri, trigger'lar, kiralama ve iade akışı | Üye |
| Muhammed | Prosedürler, sorgular/view'lar, transfer ve rapor modülü | Üye |

> İsimleri buraya yazın.

## Klasör Yapısı
```
docs/            ER diyagramı, normalizasyon, rapor, sunum
sql/             schema, seed, triggers, procedures, queries
app/             uygulama kodu
.env.example     ayar dosyası örneği (gerçek .env GitHub'a gitmez)
```

## Kurulum
1. `.env.example` dosyasını `.env` olarak kopyalayın ve değerleri doldurun.
2. SQL dosyalarını sırayla çalıştırın: `schema.sql` → `seed.sql` → `triggers.sql` → `procedures.sql`
3. Uygulama kurulumu: `app/README.md`

## Tablolar
_Tablo listesi kesinleşince her tablo için bir cümlelik açıklama yazılacak._

## Çalışma Kuralları
Bkz. `docs/CALISMA_KURALLARI.md`
