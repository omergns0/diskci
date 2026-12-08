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
