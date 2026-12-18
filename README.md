# diskci — Pardus için Disk Analiz ve Temizlik Aracı

BLM0365 Linux Araçları ve Kabuk Programlama dersi, 2026-2027 Güz dönemi projesi.
Seçilen modül: **3.4 Disk Analiz ve Temizlik Aracı**.

diskci, tamamen Bash ile yazılmış bir disk yönetim aracıdır. Bir dizindeki en büyük
dosyaları bulur, içeriği aynı olan dosyaları tespit edip sert link ile birleştirir,
eski geçici dosyaları ve boş dizinleri onay alarak siler, disk ve inode doluluk
raporu üretir. Aynı fonksiyonlar üç farklı arayüzden kullanılabilir:

| Kip | Komut | Araç |
|---|---|---|
| Grafik arayüz (GUI) | `./arac.sh --gui` | Zenity |
| Terminal arayüzü (TUI) | `./arac.sh --tui` | whiptail |
| Komut satırı (CLI) | `./arac.sh --rapor`, `--buyuk`, ... | — (cron ile zamanlanabilir) |

**Tanıtım videosu:** [YouTube'da izle](https://www.youtube.com/watch?v=i4xKqX3axro) (kurulum ve üç kipin kullanımı)

---

## Özellikler

- **En büyük dosya ve dizinler:** Bir dizin ağacındaki en büyük N dosyayı ve en büyük alt dizinleri listeler.
- **Yinelenen dosyalar:** İçeriği aynı olan dosyaları md5 özetiyle bulur, gruplar halinde gösterir ve kazanılabilecek alanı hesaplar. Önce dosya boyutlarına bakar; boyutu başka hiçbir dosyayla aynı olmayanları eleyip md5 özetini yalnızca kalanlar için hesaplar.
- **Sert link ile birleştirme:** Onay alındıktan sonra her grubun ilk dosyası korunur, diğer kopyaların yerine ona bağlanan sert link konur. Birleştirmeden önce dosyalar `cmp` ile tekrar karşılaştırılır; link kurulamazsa kopya silinmez.
- **Temizlik:** Belirli günden eski geçici dosyaları (`*.tmp`, `*.bak`, `*~`, `*.swp` ...) ve boş dizinleri bulur, onay alarak siler.
- **Rapor:** `df -h` ve `df -i` ile disk ve inode doluluk oranlarını gösterir, eşiği aşan bölümler için uyarı verir, raporu tarihli bir dosyaya kaydeder.
- **Cron:** Rapor işlevini crontab'a ekler, kaldırır ve durumunu gösterir.
- **Log:** Tüm işlemler ve hatalar tarih bilgisiyle `~/.diskci/diskci.log` dosyasına yazılır.

---

## Kurulum

Pardus 25 üzerinde test edilmiştir.

```bash
# 1. Bağımlılıkları kurun
sudo apt update
sudo apt install git zenity whiptail cron coreutils findutils gawk diffutils

# 2. Depoyu indirin
git clone https://github.com/omergns0/diskci.git
cd diskci

# 3. Çalıştırma izni verin (gerekirse)
chmod +x arac.sh

# 4. Yardımı görüntüleyin
./arac.sh --yardim
```

### Bağımlılıklar

| Paket | Kullanıldığı yer |
|---|---|
| `bash` | Betiğin kendisi |
| `coreutils` | `du`, `df`, `sort`, `head`, `stat`, `numfmt`, `md5sum`, `ln`, `tac`, `cut`, `tr`, `wc` |
| `findutils` | `find`, `xargs` |
| `gawk`, `sed`, `grep` | Metin işleme ve düzenli ifadeler |
| `diffutils` | `cmp` (birleştirme öncesi karşılaştırma) |
| `zenity` | Grafik arayüz |
| `whiptail` | Terminal arayüzü |
| `cron` | Zamanlanmış rapor |

Araç her çalıştığında bu komutların kurulu olup olmadığını kontrol eder; eksik olan varsa
listeler ve kurulum komutunu önerir. Araç root yetkisi gerektirmez.

---

## Kullanım

### Komut satırı (CLI)

```
./arac.sh --buyuk [DIZIN]       En büyük dosya ve dizinleri listeler
./arac.sh --yinelenen [DIZIN]   Yinelenen dosyaları listeler
./arac.sh --birlestir [DIZIN]   Yinelenen dosyaları onay alarak sert link ile birleştirir
./arac.sh --temizlik [DIZIN]    Eski geçici dosyaları ve boş dizinleri onay alarak siler
./arac.sh --rapor               Disk ve inode raporu üretir (arayüz açmaz)
./arac.sh --cron-ekle [ZAMAN]   Raporu crontab'a ekler
./arac.sh --cron-kaldir         Raporu crontab'dan kaldırır
./arac.sh --cron-durum          Zamanlanmış görevi gösterir
./arac.sh --gui                 Grafik arayüzü açar
./arac.sh --tui                 Terminal arayüzünü açar
```

Dizin verilmezse ayar dosyasındaki `HEDEF_DIZIN` kullanılır.

Örnekler:

```bash
./arac.sh --buyuk /var/log
./arac.sh --cron-ekle "0 9 * * *"      # her gün 09:00'da rapor
LISTE_SAYISI=20 ./arac.sh --buyuk      # ayarı ortam değişkeniyle değiştirme
```

![CLI](docs/ekran/cli.png)

### Terminal arayüzü (TUI)

```bash
./arac.sh --tui
```

Ana menüden işlem seçilir; dizin ve gün sayısı kutulara yazılır, sonuçlar kaydırılabilir
pencerede gösterilir, silme ve birleştirme öncesinde onay sorulur.

![TUI ana menü](docs/ekran/tui-menu.png)
![TUI sonuç](docs/ekran/tui-sonuc.png)

### Grafik arayüz (GUI)

```bash
./arac.sh --gui
```

Dizin yolu metin kutusuna yazılır (varsayılan: `HEDEF_DIZIN`, `~` kullanılabilir). Uzun taramalarda bekleme penceresi gösterilir.

![GUI ana menü](docs/ekran/gui-menu.png)
![GUI yinelenen dosyalar](docs/ekran/gui-yinelenen.png)
![GUI rapor](docs/ekran/gui-rapor.png)

---

## Ayarlar

Ayarlar [`ayarlar.conf`](ayarlar.conf) dosyasındadır. Her ayar aynı isimli bir ortam
değişkeniyle de verilebilir; ortam değişkeni dosyadaki değerden önceliklidir.
Farklı bir ayar dosyası kullanmak için `DISKCI_AYAR=/yol/dosya.conf` verilebilir.

| Ayar | Varsayılan | Açıklama |
|---|---|---|
| `HEDEF_DIZIN` | `$HOME` | Dizin verilmediğinde taranacak dizin |
| `LISTE_SAYISI` | `10` | Listelerde gösterilecek satır sayısı |
| `GUN_SINIRI` | `7` | Kaç günden eski geçici dosyalar temizlik adayı sayılır |
| `DOLULUK_ESIGI` | `80` | Raporda uyarı verilecek doluluk yüzdesi |
| `YINELENEN_EN_KUCUK_KB` | `0` | Yinelenen taramasında yalnızca bu boyuttan (KB) büyük dosyalara bakılır; `0` ise boş olmayan bütün dosyalar taranır |
| `CRON_ZAMANI` | `0 9 * * *` | Raporun cron ile çalışma zamanı |
| `LOG_DOSYASI` | `~/.diskci/diskci.log` | Log dosyası |
| `RAPOR_DIZINI` | `~/.diskci/raporlar` | Raporların kaydedildiği dizin |

---

## Dosya yapısı

```
arac.sh           Giriş noktası: parametreye göre kip seçer
ayarlar.conf      Ayar dosyası
lib/core.sh       Log, hata, ayar yükleme, bağımlılık, girdi ve izin kontrolleri, onay
lib/analiz.sh     En büyük dosyalar, yinelenen dosyalar, sert link ile birleştirme
lib/temizlik.sh   Eski geçici dosya ve boş dizin temizliği
lib/rapor.sh      Disk ve inode raporu, eşik kontrolü
lib/cron.sh       crontab'a ekleme, kaldırma, durum
lib/tui.sh        whiptail arayüzü
lib/gui.sh        Zenity arayüzü
```

GUI, TUI ve CLI kipleri aynı fonksiyonları (`en_buyuk_dosyalar`, `yinelenenleri_bul`,
`sert_link_birlestir`, `temizlik_adaylarini_bul`, `temizlik_yap`, `rapor_olustur`,
`cron_ekle` ...) çağırır; arayüz dosyaları yalnızca girdi alır ve sonucu gösterir.

---

## Zorunlu özellikler tablosu

| No | Özellik | Dosya ve satır |
|---|---|---|
| 1 | Üç çalışma kipi | [`arac.sh:25`](arac.sh#L25) `case "$1"` ile kip seçimi; GUI [`arac.sh:26`](arac.sh#L26) → [`lib/gui.sh:141`](lib/gui.sh#L141), TUI [`arac.sh:30`](arac.sh#L30) → [`lib/tui.sh:133`](lib/tui.sh#L133), CLI [`arac.sh:34`](arac.sh#L34) – [`arac.sh:93`](arac.sh#L93) |
| 2 | Cron ile zamanlama | Ekleme [`lib/cron.sh:24`](lib/cron.sh#L24), kaldırma [`lib/cron.sh:51`](lib/cron.sh#L51), crontab'a yazma [`lib/cron.sh:41`](lib/cron.sh#L41); CLI seçenekleri [`arac.sh:85`](arac.sh#L85) – [`arac.sh:93`](arac.sh#L93) |
| 3 | Günlük (log) tutma | `>>` ile tarihli log [`lib/core.sh:10`](lib/core.sh#L10); `2>>` ile hata çıktısı [`lib/analiz.sh:29`](lib/analiz.sh#L29), [`lib/analiz.sh:47`](lib/analiz.sh#L47), [`lib/analiz.sh:75`](lib/analiz.sh#L75), cron satırı [`lib/cron.sh:38`](lib/cron.sh#L38) |
| 4 | Fonksiyonlar | 47 fonksiyon; örnek: [`lib/core.sh:7`](lib/core.sh#L7) `log_yaz`, [`lib/analiz.sh:21`](lib/analiz.sh#L21) `en_buyuk_dosyalar`, [`lib/analiz.sh:169`](lib/analiz.sh#L169) `sert_link_birlestir`, [`lib/rapor.sh:39`](lib/rapor.sh#L39) `rapor_olustur` |
| 5 | Koşul ve döngüler | `if` [`lib/core.sh:22`](lib/core.sh#L22); `case` [`arac.sh:25`](arac.sh#L25), [`lib/temizlik.sh:75`](lib/temizlik.sh#L75); `for` [`lib/core.sh:78`](lib/core.sh#L78); `while` [`lib/analiz.sh:128`](lib/analiz.sh#L128), [`lib/tui.sh:142`](lib/tui.sh#L142) |
| 6 | Dizi | [`lib/core.sh:70`](lib/core.sh#L70) `GEREKLI_KOMUTLAR`, [`lib/core.sh:80`](lib/core.sh#L80) `eksikler+=`, [`lib/temizlik.sh:5`](lib/temizlik.sh#L5) `GECICI_DESENLER`, [`lib/rapor.sh:5`](lib/rapor.sh#L5) `HARIC_TUTULANLAR` |
| 7 | Pipe zinciri | [`lib/analiz.sh:29`](lib/analiz.sh#L29) `find \| sort \| head \| awk`, [`lib/analiz.sh:47`](lib/analiz.sh#L47) `du \| sort \| sed \| head`, [`lib/analiz.sh:99`](lib/analiz.sh#L99) `tr \| xargs md5sum \| sort \| uniq` |
| 8 | Düzenli ifade | `grep -E` [`lib/core.sh:22`](lib/core.sh#L22) (sayı kontrolü), [`lib/cron.sh:10`](lib/cron.sh#L10) (cron zamanı); `awk` [`lib/rapor.sh:28`](lib/rapor.sh#L28) `sub(/%$/, "")`; `sed` [`lib/temizlik.sh:40`](lib/temizlik.sh#L40) `sed 's/^/  /'`, `grep` [`lib/temizlik.sh:40`](lib/temizlik.sh#L40) `'^dosya'` |
| 9 | Ayarlar | Ayar dosyası okuma [`lib/core.sh:37`](lib/core.sh#L37), ortam değişkeni önceliği [`ayarlar.conf:7`](ayarlar.conf#L7), `DISKCI_AYAR` [`lib/core.sh:33`](lib/core.sh#L33) |
| 10 | Hata kontrolü | Eksik bağımlılık [`lib/core.sh:74`](lib/core.sh#L74), [`lib/core.sh:94`](lib/core.sh#L94); yetkisiz çalıştırma: okuma izni [`lib/core.sh:108`](lib/core.sh#L108), silme ve link öncesi yazma izni [`lib/core.sh:118`](lib/core.sh#L118) (kullanıldığı yerler [`lib/temizlik.sh:70`](lib/temizlik.sh#L70), [`lib/analiz.sh:206`](lib/analiz.sh#L206)); hatalı girdi [`lib/core.sh:21`](lib/core.sh#L21), [`arac.sh:98`](arac.sh#L98), [`lib/cron.sh:30`](lib/cron.sh#L30); çıkış kodu kontrolü [`lib/analiz.sh:215`](lib/analiz.sh#L215), [`lib/cron.sh:41`](lib/cron.sh#L41); grafik ortam yok [`lib/gui.sh:144`](lib/gui.sh#L144), zenity hata kodu [`lib/gui.sh:171`](lib/gui.sh#L171) |

---

## Log ve rapor dosyaları

```
~/.diskci/diskci.log                     İşlem ve hata günlüğü
~/.diskci/raporlar/rapor_TARIH.txt       Üretilen raporlar
```

Örnek log satırları:

```
[2026-12-13 13:33:32] [BILGI] Rapor oluşturuldu: /home/kullanici/.diskci/raporlar/rapor_2026-12-13_13-33.txt
[2026-12-13 13:33:32] [UYARI] Eşik aşıldı: UYARI: / disk alanı doluluğu %82 (eşik %80)
[2026-12-13 12:36:33] [HATA] İçerik artık aynı değil, atlandı: /home/kullanici/deneme/y
```
