#!/bin/bash
# gui.sh - Zenity ile grafik arayüz
# Bu dosyadaki fonksiyonlar yalnızca girdi alır ve sonucu gösterir;
# asıl işi analiz.sh, temizlik.sh, rapor.sh ve cron.sh yapar.

GUI_BASLIK="diskci - Disk Analiz ve Temizlik Aracı"

# Fonksiyon çıktılarının geçici olarak yazılacağı dosya
GUI_CIKTI=""

# Taranacak dizini metin kutusuyla sorar (varsayılan: HEDEF_DIZIN).
# Dosya seçme penceresi küçük ekranlarda düğmeleri gizleyebildiği için
# metin kutusu tercih edildi. "~" ile başlayan yollar ev dizinine çevrilir.
# İptal edilirse 1 döndürür.
gui_dizin_sec() {
    local dizin
    dizin=$(zenity --entry --title="$GUI_BASLIK" --width=500 \
        --text="Taranacak dizini yazın:" \
        --entry-text="$HEDEF_DIZIN" 2> /dev/null) || return 1
    echo "${dizin/#\~/$HOME}"
}

# Uzun süren bir fonksiyonu çalıştırırken "lütfen bekleyin" penceresi gösterir.
# Fonksiyonun çıktısı GUI_CIKTI dosyasına yazılır.
# Kullanım: gui_bekle "Taranıyor..." fonksiyon_adi arg1 arg2
gui_bekle() {
    local mesaj="$1"
    shift
    # Fonksiyon bitince boru kapanır ve ilerleme penceresi kendiliğinden kapanır
    ( "$@" > "$GUI_CIKTI" 2>&1 ) | zenity --progress --pulsate --auto-close --no-cancel \
        --title="$GUI_BASLIK" --text="$mesaj" 2> /dev/null
}

# GUI_CIKTI dosyasını kaydırılabilir metin penceresinde gösterir.
gui_ciktiyi_goster() {
    zenity --text-info --title="$1" --filename="$GUI_CIKTI" \
        --width=850 --height=550 --font="Monospace 10" 2> /dev/null
}

gui_hata() {
    zenity --error --title="Hata" --text="$1" --width=400 2> /dev/null
}

gui_buyuk_dosyalar() {
    local dizin
    dizin=$(gui_dizin_sec) || return
    dizin_kontrol "$dizin" 2> /dev/null || { gui_hata "Dizin okunamıyor: $dizin"; return; }

    gui_bekle "Taranıyor: $dizin" gui_buyuk_dosyalar_calistir "$dizin"
    gui_ciktiyi_goster "En büyük dosya ve dizinler"
}

# gui_bekle içinde çalıştırılan yardımcı: iki listeyi art arda üretir
gui_buyuk_dosyalar_calistir() {
    echo "En büyük $LISTE_SAYISI dosya:"
    en_buyuk_dosyalar "$1" "$LISTE_SAYISI"
    echo
    echo "En büyük $LISTE_SAYISI dizin:"
    en_buyuk_dizinler "$1" "$LISTE_SAYISI"
}

gui_yinelenenler() {
    local dizin
    dizin=$(gui_dizin_sec) || return
    dizin_kontrol "$dizin" 2> /dev/null || { gui_hata "Dizin okunamıyor: $dizin"; return; }

    gui_bekle "Yinelenen dosyalar aranıyor: $dizin" yinelenenleri_bul "$dizin"
    gui_ciktiyi_goster "Yinelenen dosyalar"

    if [ -s "$YINELENEN_LISTESI" ]; then
        if zenity --question --title="$GUI_BASLIK" --width=420 \
            --text="Her grubun ilk dosyası korunsun, diğerleri sert link ile birleştirilsin mi?" 2> /dev/null; then
            sert_link_birlestir > "$GUI_CIKTI" 2>&1
            zenity --info --title="Birleştirme sonucu" --width=400 --text="$(cat "$GUI_CIKTI")" 2> /dev/null
        fi
    fi
}

gui_temizlik() {
    local dizin gun
    dizin=$(gui_dizin_sec) || return
    dizin_kontrol "$dizin" 2> /dev/null || { gui_hata "Dizin okunamıyor: $dizin"; return; }

    gun=$(zenity --scale --title="$GUI_BASLIK" --text="Kaç günden eski geçici dosyalar silinsin?" \
        --min-value=0 --max-value=365 --value="$GUN_SINIRI" 2> /dev/null) || return

    gui_bekle "Temizlik adayları aranıyor: $dizin" temizlik_adaylarini_bul "$dizin" "$gun"
    gui_ciktiyi_goster "Temizlik adayları"

    if [ -s "$TEMIZLIK_LISTESI" ]; then
        if zenity --question --title="$GUI_BASLIK" --width=420 --default-cancel \
            --text="Listelenen dosyalar ve boş dizinler silinsin mi?\nBu işlem geri alınamaz." 2> /dev/null; then
            temizlik_yap > "$GUI_CIKTI" 2>&1
            zenity --info --title="Temizlik sonucu" --width=400 --text="$(cat "$GUI_CIKTI")" 2> /dev/null
        fi
    fi
}

gui_rapor() {
    gui_bekle "Rapor hazırlanıyor..." rapor_olustur
    gui_ciktiyi_goster "Disk raporu"
}

gui_cron() {
    local secim zaman
    secim=$(zenity --list --title="$GUI_BASLIK" --text="Zamanlanmış rapor (cron)" \
        --column="No" --column="İşlem" --hide-column=1 --width=400 --height=250 \
        1 "Crontab'a ekle" \
        2 "Crontab'dan kaldır" \
        3 "Durumu göster" 2> /dev/null) || return

    case "$secim" in
        1)
            zaman=$(zenity --entry --title="$GUI_BASLIK" \
                --text="Cron zamanı (dakika saat gün ay haftanın_günü):" \
                --entry-text="$CRON_ZAMANI" 2> /dev/null) || return
            cron_ekle "$zaman" > "$GUI_CIKTI" 2>&1
            ;;
        2) cron_kaldir > "$GUI_CIKTI" 2>&1 ;;
        3) cron_durum > "$GUI_CIKTI" 2>&1 ;;
        *) return ;;
    esac
    zenity --info --title="Cron" --width=500 --text="$(cat "$GUI_CIKTI")" 2> /dev/null
}

gui_ayarlar() {
    zenity --info --title="Geçerli ayarlar" --width=500 --text="\
Hedef dizin: $HEDEF_DIZIN
Liste sayısı: $LISTE_SAYISI
Gün sınırı: $GUN_SINIRI
Doluluk eşiği: %$DOLULUK_ESIGI
Yinelenen taramada en küçük boyut: $YINELENEN_EN_KUCUK_KB KB
Cron zamanı: $CRON_ZAMANI
Log dosyası: $LOG_DOSYASI
Rapor dizini: $RAPOR_DIZINI

Değiştirmek için: $BETIK_DIZINI/ayarlar.conf" 2> /dev/null
}

# Ana menü döngüsü
gui_baslat() {
    local secim durum

    if [ -z "$DISPLAY" ] && [ -z "$WAYLAND_DISPLAY" ]; then
        hata "Grafik ortam bulunamadı (DISPLAY yok). TUI için: $0 --tui"
        return 1
    fi

    GUI_CIKTI=$(mktemp) || { hata "Geçici dosya oluşturulamadı."; return 1; }
    trap 'rm -f "$GUI_CIKTI"' EXIT

    log_yaz BILGI "GUI kipi başlatıldı"

    while true; do
        # zenity'nin tema uyarıları ekranı doldurmasın diye hata çıktısı
        # geçici dosyaya alınır; yalnızca gerçek bir hata olursa log'a yazılır
        secim=$(zenity --list --title="$GUI_BASLIK" --text="Bir işlem seçin:" \
            --column="No" --column="İşlem" --hide-column=1 \
            --width=480 --height=380 \
            1 "En büyük dosya ve dizinler" \
            2 "Yinelenen dosyalar (sert link ile birleştir)" \
            3 "Eski geçici dosyalar ve boş dizinler (temizlik)" \
            4 "Disk ve inode raporu" \
            5 "Zamanlanmış rapor (cron)" \
            6 "Ayarları göster" 2> "$GUI_CIKTI")
        durum=$?

        # 0: seçim yapıldı, 1: kullanıcı pencereyi kapattı, diğerleri: hata
        if [ "$durum" -eq 1 ]; then
            break
        elif [ "$durum" -ne 0 ]; then
            hata "zenity beklenmedik şekilde kapandı (çıkış kodu $durum): $(grep -v -e 'Gtk-WARNING' -e 'libEGL' -e '^$' "$GUI_CIKTI" | head -n 3)"
            return 1
        fi

        case "$secim" in
            1) gui_buyuk_dosyalar ;;
            2) gui_yinelenenler ;;
            3) gui_temizlik ;;
            4) gui_rapor ;;
            5) gui_cron ;;
            6) gui_ayarlar ;;
            *) ;;   # Seçim yapmadan Tamam'a basıldıysa menü tekrar açılır
        esac
    done

    log_yaz BILGI "GUI kipi kapatıldı"
}
