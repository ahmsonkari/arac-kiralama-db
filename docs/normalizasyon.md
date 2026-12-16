# Normalizasyon Açıklaması

Proje: Şubeler Arası Tek Yön Araç Kiralama ve Transfer Yönetim Sistemi
Sorumlu: Ahmet (lider)
Kaynak: `sql/schema.sql`, `docs/er-diyagrami/er-taslak.md`

## 1. Normalizasyon neden yapıldı?

Aynı bilgi birden fazla yerde tutulursa üç tür sorun çıkar:

- **Güncelleme anomalisi:** Bir şubenin adı değişirse binlerce kiralama satırında tek tek düzeltmek gerekir. Birinde unutulursa veri tutarsız olur.
- **Ekleme anomalisi:** Henüz hiç kiralanmamış bir araç, kiralama tablosu olmadan sisteme eklenemez.
- **Silme anomalisi:** Bir şubenin tek kiralama kaydı silinirse şubenin bilgisi de kaybolur.

### Normalleştirmeden önceki hâl (örnek)

Her şeyi tek tabloda tutan bir tasarım şöyle olurdu:

| kiralama_id | musteri_ad | musteri_ehliyet | plaka | marka | model | sinif_ad | gunluk_ucret | alis_sube_ad | alis_sehir | iade_sube_ad | iade_sehir | tutar |
|---|---|---|---|---|---|---|---|---|---|---|---|---|

Bu tabloda müşteri, araç, sınıf ve şube bilgileri her kiralamada tekrar eder. Yukarıdaki üç anomalinin üçü de yaşanır. Bunu aşağıdaki tablolara ayırarak çözdük:

`MUSTERI`, `ARAC`, `ARAC_SINIFI`, `SUBE`, `KIRALAMA`, `ODEME`, `TEK_YON_UCRETI`, `SUBE_STOK`, `TRANSFER_TALEBI`, `ARAC_HAREKET`

## 2. Normal formların kısa tanımı

| Form | Koşul |
|---|---|
| **1NF** | Her sütun tek (bölünmez) değer taşır, tekrarlayan sütun grupları yoktur, birincil anahtar vardır. |
| **2NF** | 1NF sağlanır ve hiçbir sütun, **bileşik** anahtarın yalnızca bir kısmına bağlı değildir. |
| **3NF** | 2NF sağlanır ve anahtar olmayan sütunlar birbirine bağlı değildir (A → B → C zinciri yoktur). |
| **BCNF** | Her fonksiyonel bağımlılığın sol tarafı bir aday anahtardır. |

## 3. Tablo tablo analiz

Gösterim: `A → B` "A değeri B değerini belirler" demektir.

### SUBE
- Bağımlılık: `sube_id → ad, sehir, adres, havalimani_mi, park_kapasitesi`
- **1NF:** Tüm sütunlar tek değerli. **2NF:** Anahtar tek sütun, kısmi bağımlılık olamaz.
- **3NF:** Anahtar olmayan sütunlar birbirini belirlemez (şehir, başka bir sütunu belirlemez). Sağlanır.

### ARAC_SINIFI
- Bağımlılık: `sinif_id → ad, gunluk_ucret` (`ad` de UNIQUE, ikinci aday anahtar)
- 1NF, 2NF, 3NF, BCNF sağlanır.

### ARAC
- Bağımlılık: `arac_id → plaka, marka, model, yil, sinif_id, mevcut_sube_id, km, durum` (`plaka` UNIQUE, aday anahtar)
- **1NF, 2NF:** Sağlanır.
- **3NF:** `sinif_id` ve `mevcut_sube_id` yabancı anahtar olarak ayrı tablolarda tutulur; sınıf adı ve şube bilgisi burada tekrarlanmaz.
- **Bilinen taviz:** Gerçekte `model → marka` (Egea modeli her zaman Fiat'tır). Bu, `arac_id → model → marka` biçiminde bir geçişli bağımlılıktır ve katı 3NF'ye göre `MARKA` ve `MODEL` tablolarına ayrılması gerekir. Proje kapsamını sade tutmak için marka ve model aracın üzerinde bırakıldı. İstenirse `MODEL(model_id, marka, model)` tablosu eklenip `ARAC.model_id` kullanılabilir.

### MUSTERI
- Bağımlılık: `musteri_id → ad, soyad, telefon, eposta, ehliyet_no, ehliyet_tarihi`
- Aday anahtarlar: `eposta`, `ehliyet_no`. `ehliyet_no → ehliyet_tarihi` bağımlılığının sol tarafı bir aday anahtar olduğu için 3NF ve BCNF bozulmaz.
- 1NF, 2NF, 3NF sağlanır.

### KIRALAMA
- Bağımlılık: `kiralama_id → musteri_id, arac_id, alis_sube_id, iade_sube_id, baslangic_tarihi, bitis_tarihi, gercek_iade_tarihi, baslangic_km, bitis_km, toplam_ucret, durum`
- Müşteri, araç ve şube bilgileri yalnızca yabancı anahtarla tutulur, bu yüzden tekrar yoktur.
- `alis_sube_id` ve `iade_sube_id` aynı tabloya (SUBE) iki ayrı rolle bağlanır. Bu tasarım tek yön kiralamayı mümkün kılar.
- 1NF, 2NF, 3NF sağlanır. `toplam_ucret` için bkz. bölüm 4.

### ODEME
- Bağımlılık: `odeme_id → kiralama_id, tutar, odeme_turu, odeme_tarihi`
- Bir kiralamaya birden fazla ödeme bağlanabildiği için ayrı tablodur (tekrarlayan sütun grubu olan `odeme1, odeme2...` yaklaşımı 1NF'yi bozardı).
- 1NF, 2NF, 3NF sağlanır.

### TEK_YON_UCRETI
- Bağımlılık: `ucret_id → kaynak_sube_id, hedef_sube_id, ek_ucret`
- Aday anahtar: `(kaynak_sube_id, hedef_sube_id)` (UNIQUE). Ek ücret şube **çiftine** bağlı olduğu için `SUBE` ya da `KIRALAMA` içine konulamaz; konulursa tekrar eder.
- 1NF, 2NF, 3NF, BCNF sağlanır.

### SUBE_STOK
- Birincil anahtar bileşik: `(sube_id, sinif_id)`. Bağımlılık: `(sube_id, sinif_id) → minimum_adet`
- **2NF:** `minimum_adet` hem şubeye hem sınıfa birlikte bağlıdır, tek başına birine bağlı değildir. Kısmi bağımlılık yok.
- Bu tablo, SUBE ile ARAC_SINIFI arasındaki **N:M** ilişkiyi çözen ara tablodur.
- 1NF, 2NF, 3NF sağlanır.

### TRANSFER_TALEBI
- Bağımlılık: `transfer_id → arac_id, kaynak_sube_id, hedef_sube_id, talep_tarihi, tamamlanma_tarihi, durum, olusturma_nedeni`
- 1NF, 2NF, 3NF sağlanır.

### ARAC_HAREKET
- Bağımlılık: `hareket_id → arac_id, kaynak_sube_id, hedef_sube_id, hareket_tipi, kiralama_id, transfer_id, hareket_tarihi, km`
- 1NF, 2NF, 3NF teknik olarak sağlanır. Ancak bu tabloda bilinçli bir tekrar vardır, bkz. bölüm 4.

## 4. Bilinçli olarak bırakılan tekrarlar (kontrollü denormalizasyon)

Aşağıdaki noktalar normalizasyonu bozmaz ama bilginin bir kısmı başka tablodan türetilebilir. Her biri için gerekçemiz var:

| Sütun | Neden tutuluyor? |
|---|---|
| `ARAC.mevcut_sube_id` | Aracın şu anki şubesi aslında `ARAC_HAREKET` içindeki son harekettir. Her sorguda geçmişi taramamak ve "şu an hangi araç hangi şubede" sorusunu hızlı yanıtlamak için doğrudan tutuyoruz. Tutarlılık trigger ile sağlanır. |
| `KIRALAMA.toplam_ucret` | Fiyat, sınıf ücretinden ve tek yön ücretinden hesaplanabilir. Ancak bu ücretler zamanla değişir; kiralama anındaki fiyatın **tarihsel kaydı** korunmalıdır. |
| `KIRALAMA.baslangic_km`, `bitis_km` | Kiralama anındaki kilometre; `ARAC.km` ise sürekli güncellenir. Tarihsel kayıt için ayrı tutulur. |
| `ARAC_HAREKET.kaynak/hedef_sube_id` | Bu bilgi `KIRALAMA` ya da `TRANSFER_TALEBI` içinde de vardır. Aracın tüm şube geçmişini tek tabloda tek sorguyla görebilmek için günlük (log) tablosu olarak tutulur. |

**Bilinçli olarak tutulmayan:** Şube ve sınıf bazında **mevcut araç sayısı**. `SUBE_STOK` yalnızca `minimum_adet` tutar; mevcut sayı `ARAC` tablosundan `COUNT` ile bir VIEW üzerinden hesaplanır. Sayıyı ayrıca saklasaydık her kiralama ve transferde iki tabloyu güncellemek gerekir, biri unutulursa veri tutarsız olurdu.

## 5. Hocanın sorabileceği sorular

**Bu veritabanı hangi normal formda?**
Tüm tablolar 3NF'dedir. Tek bilinen istisna `ARAC` içindeki `model → marka` bağımlılığıdır; proje kapsamını sade tutmak için bilinçli bırakılmıştır.

**SUBE_STOK neden ayrı bir tablo?**
Şube ve sınıf arasında çoktan çoğa ilişki vardır. Bu tür ilişki tek tabloya sığmaz, ara tablo gerekir. Bileşik anahtar `(sube_id, sinif_id)` her çifti bir kez tutar.

**Neden mevcut araç sayısını SUBE_STOK'a koymadınız?**
Bu sayı `ARAC` tablosundan zaten hesaplanabilir. İkinci bir yerde saklamak veri tutarsızlığına yol açar.

**KIRALAMA'da neden iki şube sütunu var?**
Alış ve iade şubesi farklı olabilir (tek yön). İkisi de SUBE tablosuna bağlanır, ikinci bir şube tablosu gerekmez.

**toplam_ucret zaten hesaplanabiliyorsa neden saklanıyor?**
Fiyatlar zamanla değişir. Geçmiş bir kiralamanın o günkü tutarını koruyabilmek için saklanır.

**ARAC_HAREKET neden var, mevcut_sube_id yetmez mi?**
`mevcut_sube_id` yalnızca son durumu gösterir. Aracın geçmişte hangi şubelerden geçtiğini bilmek (rapor ve denetim için) günlük tablosu gerektirir.

**Tek tabloda tutsaydınız ne olurdu?**
Müşteri, araç ve şube bilgileri her kiralamada tekrarlanır; güncelleme, ekleme ve silme anomalileri oluşurdu (bölüm 1).
