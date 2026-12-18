#!/bin/bash
# tui.sh - whiptail ile terminal arayüzü
# Bu dosyadaki fonksiyonlar yalnızca girdi alır ve sonucu gösterir;
# asıl işi analiz.sh, temizlik.sh, rapor.sh ve cron.sh yapar.

TUI_BASLIK="diskci - Disk Analiz ve Temizlik Aracı"
TUI_YUKSEKLIK=22
TUI_GENISLIK=78

# Fonksiyon çıktılarının geçici olarak yazılacağı dosya
TUI_CIKTI=""

# whiptail ile dizin adı sorar. "~" ile başlayan yollar ev dizinine çevrilir.
# İptal edilirse 1 döndürür.
# Kullanım: dizin=$(tui_dizin_sor) || return
tui_dizin_sor() {
    local dizin
    dizin=$(whiptail --title "$TUI_BASLIK" \
        --inputbox "Taranacak dizini girin:" 10 "$TUI_GENISLIK" "$HEDEF_DIZIN" \
        3>&1 1>&2 2>&3) || return 1
    echo "${dizin/#\~/$HOME}"
}

# TUI_CIKTI dosyasının içeriğini kaydırılabilir bir pencerede gösterir.
tui_ciktiyi_goster() {
    whiptail --title "$1" --scrolltext \
        --textbox "$TUI_CIKTI" "$TUI_YUKSEKLIK" "$TUI_GENISLIK"
}

tui_buyuk_dosyalar() {
    local dizin
    dizin=$(tui_dizin_sor) || return
    dizin_kontrol "$dizin" 2> "$TUI_CIKTI" || { tui_ciktiyi_goster "Hata"; return; }

    whiptail --title "$TUI_BASLIK" --infobox "Taranıyor: $dizin ..." 8 "$TUI_GENISLIK"
    {
        echo "En büyük $LISTE_SAYISI dosya:"
        en_buyuk_dosyalar "$dizin" "$LISTE_SAYISI"
        echo
        echo "En büyük $LISTE_SAYISI dizin:"
        en_buyuk_dizinler "$dizin" "$LISTE_SAYISI"
    } > "$TUI_CIKTI" 2>&1
    tui_ciktiyi_goster "En büyük dosya ve dizinler"
}

tui_yinelenenler() {
    local dizin
    dizin=$(tui_dizin_sor) || return
    dizin_kontrol "$dizin" 2> "$TUI_CIKTI" || { tui_ciktiyi_goster "Hata"; return; }

    whiptail --title "$TUI_BASLIK" --infobox "Yinelenen dosyalar aranıyor: $dizin ..." 8 "$TUI_GENISLIK"
    yinelenenleri_bul "$dizin" > "$TUI_CIKTI" 2>&1
    tui_ciktiyi_goster "Yinelenen dosyalar"

    if [ -s "$YINELENEN_LISTESI" ]; then
        if whiptail --title "$TUI_BASLIK" --yesno \
            "Her grubun ilk dosyası korunsun, diğerleri sert link ile birleştirilsin mi?" \
            10 "$TUI_GENISLIK"; then
            sert_link_birlestir > "$TUI_CIKTI" 2>&1
            tui_ciktiyi_goster "Birleştirme sonucu"
        fi
    fi
}

tui_temizlik() {
    local dizin gun
    dizin=$(tui_dizin_sor) || return
    dizin_kontrol "$dizin" 2> "$TUI_CIKTI" || { tui_ciktiyi_goster "Hata"; return; }

    gun=$(whiptail --title "$TUI_BASLIK" \
        --inputbox "Kaç günden eski geçici dosyalar silinsin?" 10 "$TUI_GENISLIK" "$GUN_SINIRI" \
        3>&1 1>&2 2>&3) || return
    if ! echo "$gun" | grep -Eq '^[0-9]+$'; then
        whiptail --title "Hata" --msgbox "Gün sayısı pozitif tam sayı olmalı." 8 "$TUI_GENISLIK"
        return
    fi

    temizlik_adaylarini_bul "$dizin" "$gun" > "$TUI_CIKTI" 2>&1
    tui_ciktiyi_goster "Temizlik adayları"

    if [ -s "$TEMIZLIK_LISTESI" ]; then
        if whiptail --title "$TUI_BASLIK" --defaultno --yesno \
            "Listelenen dosyalar ve boş dizinler silinsin mi? Bu işlem geri alınamaz." \
            10 "$TUI_GENISLIK"; then
            temizlik_yap > "$TUI_CIKTI" 2>&1
            tui_ciktiyi_goster "Temizlik sonucu"
        fi
    fi
}

tui_rapor() {
    whiptail --title "$TUI_BASLIK" --infobox "Rapor hazırlanıyor..." 8 "$TUI_GENISLIK"
    rapor_olustur > "$TUI_CIKTI" 2>&1
    tui_ciktiyi_goster "Disk raporu"
}

tui_cron() {
    local secim zaman
    secim=$(whiptail --title "$TUI_BASLIK" --menu "Zamanlanmış rapor (cron)" 14 "$TUI_GENISLIK" 3 \
        "1" "Crontab'a ekle" \
        "2" "Crontab'dan kaldır" \
        "3" "Durumu göster" \
        3>&1 1>&2 2>&3) || return

    case "$secim" in
        1)
            zaman=$(whiptail --title "$TUI_BASLIK" \
                --inputbox "Cron zamanı (dakika saat gün ay haftanın_günü):" 10 "$TUI_GENISLIK" "$CRON_ZAMANI" \
                3>&1 1>&2 2>&3) || return
            cron_ekle "$zaman" > "$TUI_CIKTI" 2>&1
            ;;
        2) cron_kaldir > "$TUI_CIKTI" 2>&1 ;;
        3) cron_durum > "$TUI_CIKTI" 2>&1 ;;
    esac
    whiptail --title "Cron" --msgbox "$(cat "$TUI_CIKTI")" 12 "$TUI_GENISLIK"
}

tui_ayarlar() {
    whiptail --title "Geçerli ayarlar" --msgbox "\
Hedef dizin    : $HEDEF_DIZIN
Liste sayısı   : $LISTE_SAYISI
Gün sınırı     : $GUN_SINIRI
Doluluk eşiği  : %$DOLULUK_ESIGI
Yinelenen min. : $YINELENEN_EN_KUCUK_KB KB
Cron zamanı    : $CRON_ZAMANI
Log dosyası    : $LOG_DOSYASI
Rapor dizini   : $RAPOR_DIZINI

Değiştirmek için: $BETIK_DIZINI/ayarlar.conf" 20 "$TUI_GENISLIK"
}

# Ana menü döngüsü
tui_baslat() {
    local secim

    TUI_CIKTI=$(mktemp) || { hata "Geçici dosya oluşturulamadı."; return 1; }
    # Çıkışta geçici dosya silinir
    trap 'rm -f "$TUI_CIKTI"' EXIT

    log_yaz BILGI "TUI kipi başlatıldı"

    while true; do
        secim=$(whiptail --title "$TUI_BASLIK" --menu "Bir işlem seçin:" "$TUI_YUKSEKLIK" "$TUI_GENISLIK" 8 \
            "1" "En büyük dosya ve dizinler" \
            "2" "Yinelenen dosyalar (sert link ile birleştir)" \
            "3" "Eski geçici dosyalar ve boş dizinler (temizlik)" \
            "4" "Disk ve inode raporu" \
            "5" "Zamanlanmış rapor (cron)" \
            "6" "Ayarları göster" \
            "0" "Çıkış" \
            3>&1 1>&2 2>&3) || break

        case "$secim" in
            1) tui_buyuk_dosyalar ;;
            2) tui_yinelenenler ;;
            3) tui_temizlik ;;
            4) tui_rapor ;;
            5) tui_cron ;;
            6) tui_ayarlar ;;
            0) break ;;
        esac
    done

    log_yaz BILGI "TUI kipi kapatıldı"
}
