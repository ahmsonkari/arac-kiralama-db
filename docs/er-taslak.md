# ER Taslağı: Şubeler Arası Tek Yön Araç Kiralama ve Transfer Yönetim Sistemi

> Bu bir ilk taslaktır. Ekip olarak inceleyip tablo/sütun ekleyip çıkarın.
> Onaylanınca `sql/schema.sql` bu belgeye göre yazılır.
> Dosyayı repoda `docs/er-diyagrami/er-taslak.md` olarak saklayın.

## 1. ER Diyagramı (Mermaid)

GitHub bu bloğu otomatik çizer. Ayrıca mermaid.live sitesine yapıştırıp PNG/SVG alabilirsiniz.

```mermaid
erDiagram
    SUBE ||--o{ ARAC : "mevcut sube"
    ARAC_SINIFI ||--o{ ARAC : "sinifi"
    ARAC_SINIFI ||--o{ SUBE_STOK : "stok sinifi"
    SUBE ||--o{ SUBE_STOK : "stok subesi"
    MUSTERI ||--o{ KIRALAMA : "yapar"
    ARAC ||--o{ KIRALAMA : "kiralanir"
    SUBE ||--o{ KIRALAMA : "alis subesi"
    SUBE ||--o{ KIRALAMA : "iade subesi"
    KIRALAMA ||--o{ ODEME : "odenir"
    SUBE ||--o{ TEK_YON_UCRETI : "kaynak sube"
    SUBE ||--o{ TEK_YON_UCRETI : "hedef sube"
    ARAC ||--o{ TRANSFER_TALEBI : "transfer edilir"
    SUBE ||--o{ TRANSFER_TALEBI : "kaynak sube"
    SUBE ||--o{ TRANSFER_TALEBI : "hedef sube"
    ARAC ||--o{ ARAC_HAREKET : "hareket eder"
    SUBE ||--o{ ARAC_HAREKET : "kaynak sube"
    SUBE ||--o{ ARAC_HAREKET : "hedef sube"
    KIRALAMA o|--o{ ARAC_HAREKET : "iade hareketi"
    TRANSFER_TALEBI o|--o{ ARAC_HAREKET : "transfer hareketi"

    SUBE {
        int sube_id PK
        string ad
        string sehir
        string adres
        boolean havalimani_mi
        int park_kapasitesi
    }
    ARAC_SINIFI {
        int sinif_id PK
        string ad
        decimal gunluk_ucret
    }
    ARAC {
        int arac_id PK
        string plaka UK
        string marka
        string model
        int yil
        int sinif_id FK
        int mevcut_sube_id FK
        int km
        string durum
    }
    MUSTERI {
        int musteri_id PK
        string ad
        string soyad
        string telefon
        string eposta UK
        string ehliyet_no UK
        date ehliyet_tarihi
    }
    KIRALAMA {
        int kiralama_id PK
        int musteri_id FK
        int arac_id FK
        int alis_sube_id FK
        int iade_sube_id FK
        date baslangic_tarihi
        date bitis_tarihi
        date gercek_iade_tarihi
        int baslangic_km
        int bitis_km
        decimal toplam_ucret
        string durum
    }
    ODEME {
        int odeme_id PK
        int kiralama_id FK
        decimal tutar
        string odeme_turu
        date odeme_tarihi
    }
    TEK_YON_UCRETI {
        int ucret_id PK
        int kaynak_sube_id FK
        int hedef_sube_id FK
        decimal ek_ucret
    }
    SUBE_STOK {
        int sube_id PK, FK
        int sinif_id PK, FK
        int minimum_adet
    }
    TRANSFER_TALEBI {
        int transfer_id PK
        int arac_id FK
        int kaynak_sube_id FK
        int hedef_sube_id FK
        date talep_tarihi
        date tamamlanma_tarihi
        string durum
        string olusturma_nedeni
    }
    ARAC_HAREKET {
        int hareket_id PK
        int arac_id FK
        int kaynak_sube_id FK
        int hedef_sube_id FK
        string hareket_tipi
        int kiralama_id FK
        int transfer_id FK
        date hareket_tarihi
        int km
    }
```

## 2. Tablo Açıklamaları ve Kısıtlar

| Tablo | Ne tutar | Önemli kısıtlar |
|---|---|---|
| **SUBE** | Şehirdeki kiralama noktası (havalimanı olabilir) | `park_kapasitesi > 0` |
| **ARAC_SINIFI** | Ekonomi, SUV, lüks vb. ve günlük taban ücret | `gunluk_ucret > 0` |
| **ARAC** | Filodaki her araç ve **şu an bulunduğu şube** | `plaka` UNIQUE; `durum` ∈ MUSAIT, KIRADA, BAKIMDA, TRANSFERDE |
| **MUSTERI** | Kiralayan kişi ve ehliyet bilgisi | `eposta`, `ehliyet_no` UNIQUE |
| **KIRALAMA** | Kiralama kaydı: alış şubesi ve iade şubesi ayrı | `iade_sube_id` ≠ `alis_sube_id` olabilir (tek yön); `bitis_tarihi >= baslangic_tarihi`; `durum` ∈ AKTIF, TAMAMLANDI, IPTAL |
| **ODEME** | Bir kiralamaya ait ödemeler | `tutar > 0` |
| **TEK_YON_UCRETI** | Şube çifti için ek ücret (örn. Kars → Erzurum) | UNIQUE(`kaynak_sube_id`, `hedef_sube_id`); `kaynak_sube_id` ≠ `hedef_sube_id` |
| **SUBE_STOK** | Şube + sınıf için **minimum** araç sayısı | Bileşik PK (`sube_id`, `sinif_id`) |
| **TRANSFER_TALEBI** | Şubeler arası boş araç taşıma isteği | `durum` ∈ BEKLIYOR, YOLDA, TAMAMLANDI, IPTAL; `olusturma_nedeni` ∈ OTOMATIK, MANUEL |
| **ARAC_HAREKET** | Aracın şubeler arası geçmişi | `hareket_tipi` ∈ KIRALAMA_IADE, TRANSFER; `kiralama_id` ve `transfer_id` boş olabilir (hangisi geçerliyse dolu) |

## 3. İlişkiler (özet)

| İlişki | Kardinalite | Not |
|---|---|---|
| SUBE → ARAC | 1 : N | Araç bir anda tek şubede |
| ARAC_SINIFI → ARAC | 1 : N | |
| MUSTERI → KIRALAMA | 1 : N | |
| ARAC → KIRALAMA | 1 : N | Aynı araç farklı zamanlarda birçok kez kiralanır |
| SUBE → KIRALAMA | 1 : N **iki kez** | Alış şubesi ve iade şubesi |
| KIRALAMA → ODEME | 1 : N | Peşinat + kalan gibi birden fazla ödeme |
| SUBE → TEK_YON_UCRETI | 1 : N **iki kez** | Kaynak ve hedef |
| SUBE ↔ ARAC_SINIFI | N : M | SUBE_STOK ara tablosuyla çözüldü |
| ARAC → TRANSFER_TALEBI | 1 : N | |
| ARAC → ARAC_HAREKET | 1 : N | |

## 4. Tasarım Kararları (hocaya anlatabilmeniz için)

1. **Stok sayısını tabloda tutmadık.** `SUBE_STOK` yalnızca `minimum_adet` tutar. Mevcut araç sayısı `ARAC` tablosundan `COUNT` ile bir **VIEW** üzerinden hesaplanır. Böylece aynı bilgi iki yerde durmaz (normalizasyon, veri tutarsızlığı riski yok).
2. **SUBE_STOK ara tablodur.** SUBE ile ARAC_SINIFI arasındaki N:M ilişkiyi çözer. Bileşik birincil anahtar kullanır.
3. **ARAC_HAREKET geçmiş tablosudur.** `ARAC.mevcut_sube_id` yalnızca son durumu gösterir. Geçmiş burada tutulur.
4. **Tek yön ücreti ayrı tablodadır.** Ücret şube çiftine bağlı olduğu için `SUBE` ya da `KIRALAMA` içine konulursa tekrar eder.
5. **Kiralamada `toplam_ucret` hesaplanmış bir değerdir.** Hoca sorarsa: tarihsel kayıt için saklıyoruz, çünkü günlük ücret ve tek yön ücreti sonradan değişebilir.

## 5. Trigger ve Prosedürlerle Eşleşme

| Kural | Etkilenen tablolar |
|---|---|
| İade tamamlanınca aracın şubesi güncellensin, hareket kaydı düşsün | KIRALAMA → ARAC, ARAC_HAREKET |
| Şube stoğu minimumun altına inince otomatik transfer talebi | ARAC, SUBE_STOK → TRANSFER_TALEBI |
| Aynı araç çakışan tarihlerde iki kez kiralanamasın | KIRALAMA |
| Transfer tamamlanınca araç hedef şubeye geçsin | TRANSFER_TALEBI → ARAC, ARAC_HAREKET |
| Fiyat hesabı: günlük ücret × gün + tek yön ücreti | ARAC_SINIFI, TEK_YON_UCRETI, KIRALAMA |

## 6. Ekibin Karar Vermesi Gerekenler

- [ ] Tablo ve sütun adları **Türkçe mi İngilizce mi** olacak? (Şu an Türkçe, aksansız.)
- [ ] Hoca belirli bir ER **gösterimi** (Chen, crow's foot, UML) istiyor mu?
- [ ] Çalışan/personel tablosu gerekli mi? (Şu an yok, kapsamı küçük tutmak için.)
- [ ] Sigorta ve hasar takibi eklenecek mi? (Şu an yok.)
- [ ] Veritabanı: PostgreSQL, MySQL veya SQLite?
