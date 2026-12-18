#!/bin/bash
# temizlik.sh - eski geçici dosyaları ve boş dizinleri bulma ve silme

# Geçici dosya sayılan dosya adı desenleri
GECICI_DESENLER=("*.tmp" "*.temp" "*.bak" "*.old" "*.swp" "*~" "*.log.[0-9]*")

# Bir dizinde GUN gün önce değiştirilmiş geçici dosyaları ve boş dizinleri bulur.
# Bulunanlar "dosya<TAB>yol" veya "dizin<TAB>yol" satırları halinde
# TEMIZLIK_LISTESI dosyasına yazılır ve ekranda gösterilir. Hiçbir şey silinmez.
# Kullanım: temizlik_adaylarini_bul DIZIN GUN
temizlik_adaylarini_bul() {
    local dizin="$1"
    local gun="$2"
    local desen
    local isim_kosulu=()
    local dosya_sayisi dizin_sayisi toplam

    dizin_kontrol "$dizin" || return 1

    # Desen dizisinden find için "-name A -o -name B ..." koşulu oluşturulur
    for desen in "${GECICI_DESENLER[@]}"; do
        if [ ${#isim_kosulu[@]} -gt 0 ]; then
            isim_kosulu+=(-o)
        fi
        isim_kosulu+=(-name "$desen")
    done

    {
        find "$dizin" -type f \( "${isim_kosulu[@]}" \) -mtime +"$gun" -printf 'dosya\t%p\n' 2>> "$LOG_DOSYASI"
        find "$dizin" -mindepth 1 -type d -empty -printf 'dizin\t%p\n' 2>> "$LOG_DOSYASI"
    } > "$TEMIZLIK_LISTESI"

    if [ ! -s "$TEMIZLIK_LISTESI" ]; then
        echo "Silinecek eski geçici dosya veya boş dizin bulunamadı."
        log_yaz BILGI "Temizlik taraması: $dizin (aday yok)"
        return 0
    fi

    echo "$gun günden eski geçici dosyalar:"
    grep '^dosya' "$TEMIZLIK_LISTESI" | cut -f2- | sed 's/^/  /'
    echo
    echo "Boş dizinler:"
    grep '^dizin' "$TEMIZLIK_LISTESI" | cut -f2- | sed 's/^/  /'

    dosya_sayisi=$(grep -c '^dosya' "$TEMIZLIK_LISTESI")
    dizin_sayisi=$(grep -c '^dizin' "$TEMIZLIK_LISTESI")
    # Silinecek dosyaların toplam boyutu
    toplam=$(grep '^dosya' "$TEMIZLIK_LISTESI" | cut -f2- | tr '\n' '\0' | xargs -0 -r stat -c %s | awk '{t += $1} END {print t + 0}')

    echo
    echo "Toplam: $dosya_sayisi dosya ($(numfmt --to=iec "$toplam")), $dizin_sayisi boş dizin."
    log_yaz BILGI "Temizlik taraması: $dizin ($dosya_sayisi dosya, $dizin_sayisi dizin)"
}

# TEMIZLIK_LISTESI dosyasındaki dosyaları ve boş dizinleri siler.
# Onay, bu fonksiyonu çağıran arayüzde alınır.
temizlik_yap() {
    local tur yol
    local silinen=0
    local hatali=0

    if [ ! -s "$TEMIZLIK_LISTESI" ]; then
        hata "Silinecek liste yok, önce tarama yapın."
        return 1
    fi

    # Dizinler en derinden başlayarak silinsin diye liste ters çevrilir
    while IFS=$'\t' read -r tur yol; do
        # Silme işlemi, öğenin bulunduğu dizine yazma izni ister
        if ! yazma_kontrol "$(dirname -- "$yol")"; then
            hatali=$((hatali + 1))
            continue
        fi

        case "$tur" in
            dosya)
                if rm -f -- "$yol" 2>> "$LOG_DOSYASI"; then
                    silinen=$((silinen + 1))
                    log_yaz BILGI "Silindi: $yol"
                else
                    hatali=$((hatali + 1))
                    hata "Silinemedi: $yol"
                fi
                ;;
            dizin)
                # rmdir yalnızca boş dizini siler; arada içine dosya konduysa dokunmaz
                if rmdir -- "$yol" 2>> "$LOG_DOSYASI"; then
                    silinen=$((silinen + 1))
                    log_yaz BILGI "Boş dizin silindi: $yol"
                else
                    hatali=$((hatali + 1))
                    hata "Dizin silinemedi (boş değil veya izin yok): $yol"
                fi
                ;;
        esac
    done < <(tac "$TEMIZLIK_LISTESI")

    echo "$silinen öğe silindi, $hatali öğe silinemedi."
    log_yaz BILGI "Temizlik bitti: $silinen silindi, $hatali hata"
    rm -f "$TEMIZLIK_LISTESI"
}
