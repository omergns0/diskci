#!/bin/bash
# diskci - Pardus için disk analiz ve temizlik aracı
# Giriş noktası: parametreye göre GUI, TUI veya CLI kipini seçer.

BETIK_DIZINI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=lib/core.sh
source "$BETIK_DIZINI/lib/core.sh"

ayarlari_yukle
bagimliliklari_kontrol || exit 1

case "$1" in
    --gui)
        arayuz_kontrol zenity || exit 1
        log_yaz BILGI "GUI kipi başlatıldı"
        echo "GUI kipi henüz hazır değil."
        ;;
    --tui)
        arayuz_kontrol whiptail || exit 1
        log_yaz BILGI "TUI kipi başlatıldı"
        echo "TUI kipi henüz hazır değil."
        ;;
    --rapor)
        log_yaz BILGI "Rapor kipi başlatıldı"
        echo "Rapor işlevi henüz hazır değil."
        ;;
    ""|-h|--yardim)
        kullanim
        ;;
    *)
        hata "Bilinmeyen seçenek: $1"
        kullanim
        exit 1
        ;;
esac
