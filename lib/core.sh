#!/bin/bash
# core.sh - diskci'nin ortak fonksiyonları
# GUI, TUI ve CLI kipleri bu dosyadaki fonksiyonları çağırır.

# Ayar dosyasında okunabilecek değişkenlerin adları
AYAR_ADLARI=(HEDEF_DIZIN LISTE_SAYISI GUN_SINIRI DOLULUK_ESIGI LOG_DOSYASI RAPOR_DIZINI)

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

# Ayarları önce ayar dosyasından okur, sonra ortam değişkenleriyle ezer.
# Ayar dosyasının yeri DISKCI_AYAR ortam değişkeniyle değiştirilebilir.
ayarlari_yukle() {
    local ayar_dosyasi="${DISKCI_AYAR:-$BETIK_DIZINI/ayarlar.conf}"
    local ad
    declare -A ortamdaki

    # Ortam değişkeni olarak verilmiş ayarları sakla
    for ad in "${AYAR_ADLARI[@]}"; do
        if [ -n "${!ad}" ]; then
            ortamdaki[$ad]="${!ad}"
        fi
    done

    if [ -f "$ayar_dosyasi" ]; then
        # shellcheck source=/dev/null
        source "$ayar_dosyasi"
    else
        echo "UYARI: Ayar dosyası bulunamadı ($ayar_dosyasi), varsayılanlar kullanılıyor." >&2
    fi

    # Ortam değişkenleri ayar dosyasından önceliklidir
    for ad in "${!ortamdaki[@]}"; do
        printf -v "$ad" '%s' "${ortamdaki[$ad]}"
    done

    # Dosyada da ortamda da yoksa varsayılan değerler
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
    for ad in LISTE_SAYISI GUN_SINIRI DOLULUK_ESIGI; do
        if ! echo "${!ad}" | grep -Eq '^[0-9]+$'; then
            hata "$ad ayarı sayı olmalı, verilen değer: '${!ad}'"
            exit 1
        fi
    done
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
