#!/bin/bash
# diskci - Pardus için disk analiz ve temizlik aracı
# Giriş noktası: parametreye göre GUI, TUI veya CLI kipini seçer.

BETIK_DIZINI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=lib/core.sh
source "$BETIK_DIZINI/lib/core.sh"
# shellcheck source=lib/analiz.sh
source "$BETIK_DIZINI/lib/analiz.sh"
# shellcheck source=lib/temizlik.sh
source "$BETIK_DIZINI/lib/temizlik.sh"
# shellcheck source=lib/rapor.sh
source "$BETIK_DIZINI/lib/rapor.sh"
# shellcheck source=lib/cron.sh
source "$BETIK_DIZINI/lib/cron.sh"
# shellcheck source=lib/tui.sh
source "$BETIK_DIZINI/lib/tui.sh"
# shellcheck source=lib/gui.sh
source "$BETIK_DIZINI/lib/gui.sh"

ayarlari_yukle
bagimliliklari_kontrol || exit 1

case "$1" in
    --gui)
        arayuz_kontrol zenity || exit 1
        gui_baslat || exit 1
        ;;
    --tui)
        arayuz_kontrol whiptail || exit 1
        tui_baslat
        ;;
    --buyuk)
        # Dizin verilmezse ayar dosyasındaki HEDEF_DIZIN kullanılır
        dizin="${2:-$HEDEF_DIZIN}"
        dizin_kontrol "$dizin" || exit 1
        echo "=== En büyük $LISTE_SAYISI dosya: $dizin ==="
        en_buyuk_dosyalar "$dizin" "$LISTE_SAYISI" || exit 1
        echo
        echo "=== En büyük $LISTE_SAYISI dizin: $dizin ==="
        en_buyuk_dizinler "$dizin" "$LISTE_SAYISI" || exit 1
        ;;
    --yinelenen)
        dizin="${2:-$HEDEF_DIZIN}"
        dizin_kontrol "$dizin" || exit 1
        echo "=== Yinelenen dosyalar: $dizin ==="
        yinelenenleri_bul "$dizin" || exit 1
        ;;
    --birlestir)
        dizin="${2:-$HEDEF_DIZIN}"
        dizin_kontrol "$dizin" || exit 1
        echo "=== Yinelenen dosyalar: $dizin ==="
        yinelenenleri_bul "$dizin" || exit 1
        if [ ! -s "$YINELENEN_LISTESI" ]; then
            exit 0
        fi
        echo
        if onay_al "Her grubun ilk dosyası korunacak, diğerleri sert link yapılacak. Devam edilsin mi?"; then
            sert_link_birlestir || exit 1
        else
            echo "İşlem iptal edildi."
            log_yaz BILGI "Sert link birleştirme kullanıcı tarafından iptal edildi"
        fi
        ;;
    --temizlik)
        dizin="${2:-$HEDEF_DIZIN}"
        dizin_kontrol "$dizin" || exit 1
        echo "=== Temizlik adayları: $dizin ==="
        temizlik_adaylarini_bul "$dizin" "$GUN_SINIRI" || exit 1
        if [ ! -s "$TEMIZLIK_LISTESI" ]; then
            exit 0
        fi
        echo
        if onay_al "Listelenen dosyalar ve boş dizinler silinecek. Devam edilsin mi?"; then
            temizlik_yap || exit 1
        else
            echo "İşlem iptal edildi."
            log_yaz BILGI "Temizlik kullanıcı tarafından iptal edildi"
        fi
        ;;
    --rapor)
        rapor_olustur || exit 1
        ;;
    --cron-ekle)
        cron_ekle "${2:-$CRON_ZAMANI}" || exit 1
        ;;
    --cron-kaldir)
        cron_kaldir || exit 1
        ;;
    --cron-durum)
        cron_durum || exit 1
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
