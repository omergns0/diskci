#!/bin/bash
# analiz.sh - disk analiz fonksiyonları
# Bu fonksiyonlar sonucu ekrana (stdout) yazar; GUI ve TUI aynı çıktıyı
# kendi pencerelerinde gösterir.

# Bayt cinsinden boyutu okunabilir hale getirir (1536 -> 1.5K).
# Pipe içinde kullanılır: satırın 1. alanı bayt, 2. alanı dosya yolu.
boyut_bicimle() {
    awk -F'\t' '{
        boyut = $1
        birim = "B"
        if (boyut >= 1073741824)  { boyut = boyut / 1073741824; birim = "G" }
        else if (boyut >= 1048576) { boyut = boyut / 1048576; birim = "M" }
        else if (boyut >= 1024)    { boyut = boyut / 1024; birim = "K" }
        printf "%8.1f%s  %s\n", boyut, birim, $2
    }'
}

# Bir dizin ağacındaki en büyük dosyaları listeler.
# Kullanım: en_buyuk_dosyalar DIZIN SAYI
en_buyuk_dosyalar() {
    local dizin="$1"
    local sayi="$2"

    dizin_kontrol "$dizin" || return 1

    # find her dosya için "boyut<TAB>yol" yazar, en büyükten küçüğe sıralanır.
    # Okunamayan dizinlerin hata mesajları log dosyasına gider.
    find "$dizin" -type f -printf '%s\t%p\n' 2>> "$LOG_DOSYASI" \
        | sort -t $'\t' -k1,1 -nr \
        | head -n "$sayi" \
        | boyut_bicimle

    log_yaz BILGI "En büyük $sayi dosya listelendi: $dizin"
}

# Bir dizinin altındaki en büyük alt dizinleri listeler (bir seviye).
# Kullanım: en_buyuk_dizinler DIZIN SAYI
en_buyuk_dizinler() {
    local dizin="$1"
    local sayi="$2"

    dizin_kontrol "$dizin" || return 1

    # du dizinin kendisini de yazar; en büyük o olduğu için
    # sıralamadan sonra ilk satır sed ile atılır.
    du -h --max-depth=1 "$dizin" 2>> "$LOG_DOSYASI" \
        | sort -hr \
        | sed '1d' \
        | head -n "$sayi"

    log_yaz BILGI "En büyük $sayi dizin listelendi: $dizin"
}

# Bir dizin ağacında içeriği aynı olan (yinelenen) dosyaları bulur.
# Sonuç "md5 özeti  yol" satırları halinde, her grup boş satırla ayrılmış
# olarak YINELENEN_LISTESI dosyasına yazılır ve ekranda gösterilir.
# Kullanım: yinelenenleri_bul DIZIN
yinelenenleri_bul() {
    local dizin="$1"

    dizin_kontrol "$dizin" || return 1

    # Boş dosyalar atlanır (-size +0). Her dosyanın md5 özeti alınır,
    # özete göre sıralanır ve uniq yalnızca ilk 32 karakteri (özeti)
    # aynı olan satırları gruplar halinde bırakır.
    find "$dizin" -type f -size +0 -print0 2>> "$LOG_DOSYASI" \
        | xargs -0 -r md5sum 2>> "$LOG_DOSYASI" \
        | sort \
        | uniq -w32 --all-repeated=separate > "$YINELENEN_LISTESI"

    if [ ! -s "$YINELENEN_LISTESI" ]; then
        echo "Yinelenen dosya bulunamadı."
        log_yaz BILGI "Yinelenen dosya taraması: $dizin (bulunamadı)"
        return 0
    fi

    yinelenenleri_goster
    log_yaz BILGI "Yinelenen dosya taraması: $dizin"
}

# YINELENEN_LISTESI dosyasındaki grupları ekrana yazar ve
# birleştirilirse ne kadar alan kazanılacağını hesaplar.
yinelenenleri_goster() {
    local satir hash yol boyut
    local onceki=""
    local grup=0
    local fazla=0
    local kazanc=0

    while IFS= read -r satir; do
        # Gruplar arasındaki boş satırları atla
        if [ -z "$satir" ]; then
            continue
        fi

        # md5sum satırı: 32 karakter özet + 2 ayraç karakteri + dosya yolu
        hash="${satir:0:32}"
        yol="${satir:34}"

        if [ "$hash" != "$onceki" ]; then
            # Yeni grup başladı: ilk dosya korunacak olan
            grup=$((grup + 1))
            echo
            echo "--- Grup $grup ---"
            onceki="$hash"
        else
            # Gruptaki diğer dosyalar fazla kopya sayılır
            boyut=$(stat -c %s "$yol")
            kazanc=$((kazanc + boyut))
            fazla=$((fazla + 1))
        fi
        echo "  $yol"
    done < "$YINELENEN_LISTESI"

    echo
    echo "Toplam $grup grup, $fazla fazla kopya."
    echo "Sert link ile birleştirilirse kazanılacak alan: $(numfmt --to=iec "$kazanc")"
}
