#!/bin/bash
# core.sh - diskci'nin ortak fonksiyonları
# GUI, TUI ve CLI kipleri bu dosyadaki fonksiyonları çağırır.

# Log dosyasına tarihli satır yazar.
# Kullanım: log_yaz BILGI "mesaj"   veya   log_yaz HATA "mesaj"
log_yaz() {
    local seviye="$1"
    local mesaj="$2"
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] [$seviye] $mesaj" >> "$LOG_DOSYASI"
}

# Hata mesajını ekrana (stderr) ve log dosyasına yazar.
hata() {
    echo "HATA: $1" >&2
    log_yaz HATA "$1"
}

# Verilen değer pozitif tam sayı değilse hata verip çıkar.
# Kullanım: sayi_kontrol AYAR_ADI deger
sayi_kontrol() {
    if ! echo "$2" | grep -Eq '^[0-9]+$'; then
        hata "$1 ayarı sayı olmalı, verilen değer: '$2'"
        exit 1
    fi
}

# Ayarları ayar dosyasından okur.
# Ayar dosyasında ${DEGISKEN:-deger} yazımı kullanıldığı için
# ortam değişkeni olarak verilen değerler dosyadakinden önceliklidir.
# Ayar dosyasının yeri DISKCI_AYAR ortam değişkeniyle değiştirilebilir.
ayarlari_yukle() {
    local ayar_dosyasi="${DISKCI_AYAR:-$BETIK_DIZINI/ayarlar.conf}"

    if [ -f "$ayar_dosyasi" ]; then
        # shellcheck source=/dev/null
        source "$ayar_dosyasi"
    else
        echo "UYARI: Ayar dosyası bulunamadı ($ayar_dosyasi), varsayılanlar kullanılıyor." >&2
    fi

    # Ayar dosyası yoksa ya da bir ayar eksikse varsayılan değerler
    HEDEF_DIZIN="${HEDEF_DIZIN:-$HOME}"
    LISTE_SAYISI="${LISTE_SAYISI:-10}"
    GUN_SINIRI="${GUN_SINIRI:-7}"
    DOLULUK_ESIGI="${DOLULUK_ESIGI:-80}"
    CRON_ZAMANI="${CRON_ZAMANI:-0 9 * * *}"
    LOG_DOSYASI="${LOG_DOSYASI:-$HOME/.diskci/diskci.log}"
    RAPOR_DIZINI="${RAPOR_DIZINI:-$HOME/.diskci/raporlar}"
    YINELENEN_EN_KUCUK_KB="${YINELENEN_EN_KUCUK_KB:-0}"

    # Yinelenen dosya taramasının sonucu bu dosyada tutulur
    YINELENEN_LISTESI="$RAPOR_DIZINI/yinelenenler.txt"
    # Temizlik taramasında bulunan silinecek adaylar bu dosyada tutulur
    TEMIZLIK_LISTESI="$RAPOR_DIZINI/temizlik_adaylari.txt"

    if ! mkdir -p "$(dirname "$LOG_DOSYASI")" "$RAPOR_DIZINI" 2>/dev/null; then
        echo "HATA: Log veya rapor dizini oluşturulamadı." >&2
        exit 1
    fi

    # Sayısal ayarlar gerçekten sayı mı? (düzenli ifade ile kontrol)
    sayi_kontrol LISTE_SAYISI "$LISTE_SAYISI"
    sayi_kontrol GUN_SINIRI "$GUN_SINIRI"
    sayi_kontrol DOLULUK_ESIGI "$DOLULUK_ESIGI"
    sayi_kontrol YINELENEN_EN_KUCUK_KB "$YINELENEN_EN_KUCUK_KB"
}

# Aracın çalışması için gereken komutlar
GEREKLI_KOMUTLAR=(find du df sort head awk sed md5sum xargs uniq stat numfmt cmp ln grep cut tr tac rmdir hostname wc)

# Gerekli komutların sistemde kurulu olup olmadığını kontrol eder.
# Eksik komut varsa hepsini listeleyip 1 döndürür.
bagimliliklari_kontrol() {
    local komut
    local eksikler=()

    for komut in "${GEREKLI_KOMUTLAR[@]}"; do
        if ! command -v "$komut" > /dev/null 2>&1; then
            eksikler+=("$komut")
        fi
    done

    if [ ${#eksikler[@]} -gt 0 ]; then
        hata "Eksik komutlar: ${eksikler[*]}"
        echo "Kurmak için: sudo apt install coreutils findutils gawk sed diffutils" >&2
        return 1
    fi
    return 0
}

# Arayüz kipleri için tek bir programın kurulu olup olmadığını kontrol eder.
# Kullanım: arayuz_kontrol zenity
arayuz_kontrol() {
    if ! command -v "$1" > /dev/null 2>&1; then
        hata "$1 kurulu değil. Kurmak için: sudo apt install $1"
        return 1
    fi
    return 0
}

# Verilen yolun var olan ve okunabilen bir dizin olup olmadığını kontrol eder.
dizin_kontrol() {
    if [ ! -d "$1" ]; then
        hata "Dizin bulunamadı: $1"
        return 1
    fi
    if [ ! -r "$1" ] || [ ! -x "$1" ]; then
        hata "Dizini okuma izniniz yok: $1"
        return 1
    fi
    return 0
}

# Bir dizinde dosya silmek veya yeni dosya (sert link) oluşturmak için
# o dizine yazma izni gerekir. İzin yoksa anlaşılır bir hata verir.
# Kullanım: yazma_kontrol "$(dirname -- "$yol")"
yazma_kontrol() {
    if [ ! -d "$1" ]; then
        hata "Dizin artık yok: $1"
        return 1
    fi
    if [ ! -w "$1" ] || [ ! -x "$1" ]; then
        hata "Yetkiniz yok, bu dizinde değişiklik yapılamaz: $1 (dizinin sahibi olan kullanıcıyla çalıştırın)"
        return 1
    fi
    return 0
}

# Kullanıcıdan evet/hayır onayı alır. Evet ise 0 döndürür.
# Terminal yoksa (örneğin cron) onay alınamayacağı için hayır sayılır.
# Kullanım: onay_al "Silinsin mi?"
onay_al() {
    local cevap

    if [ ! -t 0 ]; then
        echo "Onay gerektiren işlem terminal olmadan yapılamaz." >&2
        return 1
    fi

    read -r -p "$1 (e/h): " cevap
    case "$cevap" in
        e|E|evet|Evet) return 0 ;;
        *) return 1 ;;
    esac
}

# Kullanım bilgisini yazdırır.
kullanim() {
    cat <<EOF
diskci - Pardus için disk analiz ve temizlik aracı

Kullanım: $(basename "$0") [SEÇENEK]

  --gui        Grafik arayüzü açar (Zenity)
  --tui        Terminal arayüzünü açar (whiptail)
  --buyuk [DIZIN]
               En büyük dosya ve dizinleri listeler
               (dizin verilmezse ayarlardaki HEDEF_DIZIN)
  --yinelenen [DIZIN]
               İçeriği aynı olan dosyaları gruplar halinde listeler
  --birlestir [DIZIN]
               Yinelenen dosyaları onay alarak sert link ile birleştirir
  --temizlik [DIZIN]
               GUN_SINIRI günden eski geçici dosyaları ve boş dizinleri
               listeler, onay alarak siler
  --rapor      Arayüz açmadan disk raporu üretir (cron için)
  --cron-ekle [ZAMAN]
               Raporu crontab'a ekler (varsayılan: ayarlardaki CRON_ZAMANI)
  --cron-kaldir
               Raporu crontab'dan kaldırır
  --cron-durum Zamanlanmış görevi gösterir
  --yardim     Bu yardımı gösterir

Ayarlar: $BETIK_DIZINI/ayarlar.conf
Log:     $LOG_DOSYASI
EOF
}
