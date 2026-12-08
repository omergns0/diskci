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
    LOG_DOSYASI="${LOG_DOSYASI:-$HOME/.diskci/diskci.log}"
    RAPOR_DIZINI="${RAPOR_DIZINI:-$HOME/.diskci/raporlar}"

    if ! mkdir -p "$(dirname "$LOG_DOSYASI")" "$RAPOR_DIZINI" 2>/dev/null; then
        echo "HATA: Log veya rapor dizini oluşturulamadı." >&2
        exit 1
    fi

    # Sayısal ayarlar gerçekten sayı mı? (düzenli ifade ile kontrol)
    sayi_kontrol LISTE_SAYISI "$LISTE_SAYISI"
    sayi_kontrol GUN_SINIRI "$GUN_SINIRI"
    sayi_kontrol DOLULUK_ESIGI "$DOLULUK_ESIGI"
}

# Kullanım bilgisini yazdırır.
kullanim() {
    cat <<EOF
diskci - Pardus için disk analiz ve temizlik aracı

Kullanım: $(basename "$0") [SEÇENEK]

  --gui        Grafik arayüzü açar (Zenity)
  --tui        Terminal arayüzünü açar (whiptail)
  --rapor      Arayüz açmadan disk raporu üretir (cron için)
  --yardim     Bu yardımı gösterir

Ayarlar: $BETIK_DIZINI/ayarlar.conf
Log:     $LOG_DOSYASI
EOF
}
