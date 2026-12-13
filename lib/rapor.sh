#!/bin/bash
# rapor.sh - disk ve inode doluluk raporu

# Raporda gösterilmeyecek sanal dosya sistemleri
HARIC_TUTULANLAR=(tmpfs devtmpfs squashfs overlay efivarfs)

# df komutuna verilecek "-x tur" parametrelerini oluşturur.
df_haric_parametreleri() {
    local tur
    for tur in "${HARIC_TUTULANLAR[@]}"; do
        printf -- '-x %s ' "$tur"
    done
}

# Doluluk oranı DOLULUK_ESIGI değerini aşan bölümleri listeler.
# df yalnızca yüzde ve bağlama noktası sütunlarını yazar; böylece
# adında boşluk olan bağlama noktaları da doğru okunur.
# Kullanım: esik_kontrol pcent "disk alanı"   veya   esik_kontrol ipcent "inode"
esik_kontrol() {
    local sutun="$1"
    local tur="$2"

    # shellcheck disable=SC2046
    df --output="$sutun",target $(df_haric_parametreleri) 2>> "$LOG_DOSYASI" \
        | awk -v esik="$DOLULUK_ESIGI" -v tur="$tur" '
            NR > 1 {
                oran = $1
                sub(/%$/, "", oran)              # "85%" -> "85"
                $1 = ""
                sub(/^ +/, "")                   # geriye bağlama noktası kalır
                if (oran ~ /^[0-9]+$/ && oran + 0 >= esik)
                    printf "UYARI: %s %s doluluğu %%%s (eşik %%%s)\n", $0, tur, oran, esik
            }'
}

# Disk ve inode doluluk raporunu oluşturur, RAPOR_DIZINI altına
# tarihli bir dosya olarak kaydeder ve ekrana yazar.
# Arayüz gerektirmediği için cron'dan da çalıştırılabilir.
rapor_olustur() {
    local rapor_dosyasi
    local uyarilar

    rapor_dosyasi="$RAPOR_DIZINI/rapor_$(date '+%Y-%m-%d_%H-%M').txt"

    uyarilar="$(esik_kontrol pcent "disk alanı"; esik_kontrol ipcent "inode")"

    # shellcheck disable=SC2046
    {
        echo "=================================================="
        echo " diskci disk raporu"
        echo " Tarih     : $(date '+%Y-%m-%d %H:%M:%S')"
        echo " Bilgisayar: $(hostname)"
        echo " Eşik      : %$DOLULUK_ESIGI"
        echo "=================================================="
        echo
        echo "--- Disk doluluk oranları (df -h) ---"
        df -h $(df_haric_parametreleri) 2>> "$LOG_DOSYASI"
        echo
        echo "--- Inode doluluk oranları (df -i) ---"
        df -i $(df_haric_parametreleri) 2>> "$LOG_DOSYASI"
        echo
        echo "--- Eşik kontrolü ---"
        if [ -n "$uyarilar" ]; then
            echo "$uyarilar"
        else
            echo "Tüm bölümler eşiğin altında."
        fi
        echo
        echo "--- $HEDEF_DIZIN içindeki en büyük 5 dosya ---"
        en_buyuk_dosyalar "$HEDEF_DIZIN" 5
    } > "$rapor_dosyasi"

    if [ ! -s "$rapor_dosyasi" ]; then
        hata "Rapor dosyası oluşturulamadı: $rapor_dosyasi"
        return 1
    fi

    cat "$rapor_dosyasi"
    echo
    echo "Rapor kaydedildi: $rapor_dosyasi"

    if [ -n "$uyarilar" ]; then
        log_yaz UYARI "Eşik aşıldı: $(echo "$uyarilar" | tr '\n' ' ')"
    fi
    log_yaz BILGI "Rapor oluşturuldu: $rapor_dosyasi"

    # Son oluşturulan rapor dosyasının yolu arayüzlerde kullanılmak üzere saklanır
    SON_RAPOR="$rapor_dosyasi"
}
