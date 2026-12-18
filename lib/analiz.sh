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
# Hızlı olması için iki aşamada çalışır:
#   1. Bütün dosyaların yalnızca boyutuna bakılır. Boyutu başka hiçbir
#      dosyayla aynı olmayan bir dosyanın kopyası olamaz, o yüzden elenir.
#   2. md5 özeti (dosyanın tamamını okumayı gerektiren yavaş işlem) yalnızca
#      boyutu başka bir dosyayla aynı olan aday dosyalar için hesaplanır.
# Sonuç "md5 özeti  yol" satırları halinde, her grup boş satırla ayrılmış
# olarak YINELENEN_LISTESI dosyasına yazılır ve ekranda gösterilir.
# Kullanım: yinelenenleri_bul DIZIN
yinelenenleri_bul() {
    local dizin="$1"
    local boyutlar="$RAPOR_DIZINI/.boyutlar.tmp"
    local adaylar="$RAPOR_DIZINI/.adaylar.tmp"
    local toplam aday

    dizin_kontrol "$dizin" || return 1

    # 1. aşama: YINELENEN_EN_KUCUK_KB değerinden büyük dosyalar "boyut<TAB>yol"
    # olarak listelenir ve boyuta göre sıralanır. Boş dosyalar hep atlanır.
    find "$dizin" -type f -size +"$((YINELENEN_EN_KUCUK_KB * 1024))"c \
        -printf '%s\t%p\n' 2>> "$LOG_DOSYASI" \
        | sort -t $'\t' -k1,1n > "$boyutlar"

    # Sıralı listede boyutu bir önceki satırla aynı olan dosyalar aday olur.
    # Bir boyut grubunun ilk dosyası, aynı boyutta ikinci dosya görülünce yazılır.
    awk '{
        boyut = substr($0, 1, index($0, "\t") - 1)
        yol = substr($0, index($0, "\t") + 1)
        if (boyut == onceki_boyut) {
            if (!yazildi) print onceki_yol
            print yol
            yazildi = 1
        } else {
            onceki_boyut = boyut
            onceki_yol = yol
            yazildi = 0
        }
    }' "$boyutlar" > "$adaylar"

    toplam=$(wc -l < "$boyutlar")
    aday=$(wc -l < "$adaylar")

    # 2. aşama: yalnızca adayların md5 özeti alınır, özete göre sıralanır ve
    # uniq yalnızca ilk 32 karakteri (özeti) aynı olan satırları gruplar halinde bırakır.
    tr '\n' '\0' < "$adaylar" \
        | xargs -0 -r md5sum 2>> "$LOG_DOSYASI" \
        | sort \
        | uniq -w32 --all-repeated=separate > "$YINELENEN_LISTESI"

    rm -f "$boyutlar" "$adaylar"

    echo "Taranan dosya: $toplam, boyutu başka bir dosyayla aynı olduğu için md5 hesaplanan: $aday"
    log_yaz BILGI "Yinelenen taraması ön eleme: $toplam dosyadan $aday aday"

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
    local satir hash yol boyut asil_inode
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
            asil_inode=$(stat -c %i "$yol")
        elif [ "$(stat -c %i "$yol")" = "$asil_inode" ]; then
            # İlk dosyayla aynı inode: zaten sert link, ek yer kaplamıyor
            echo "  $yol  (zaten sert link)"
            continue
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

# Yinelenen dosyaları sert link ile birleştirir.
# Her grubun ilk dosyası korunur; diğer kopyalar silinip yerlerine
# ilk dosyaya bağlanan sert link konur. Böylece dosyalar yerinde kalır
# ama disk üzerinde tek kopya yer kaplar.
# Önce yinelenenleri_bul çalıştırılmış olmalıdır. Onay, bu fonksiyonu
# çağıran arayüzde alınır.
sert_link_birlestir() {
    local satir hash yol asil boyut gecici
    local onceki=""
    local sayi=0
    local kazanc=0

    if [ ! -s "$YINELENEN_LISTESI" ]; then
        hata "Birleştirilecek yinelenen dosya listesi yok, önce tarama yapın."
        return 1
    fi

    while IFS= read -r satir; do
        if [ -z "$satir" ]; then
            continue
        fi
        hash="${satir:0:32}"
        yol="${satir:34}"

        # Grubun ilk dosyası korunacak asıl dosyadır
        if [ "$hash" != "$onceki" ]; then
            onceki="$hash"
            asil="$yol"
            continue
        fi

        # Zaten aynı inode'u gösteriyorsa daha önce birleştirilmiş demektir
        if [ "$(stat -c %i "$asil")" = "$(stat -c %i "$yol")" ]; then
            continue
        fi

        # Tarama ile birleştirme arasında dosya değişmiş olabilir: tekrar karşılaştır
        if ! cmp -s "$asil" "$yol"; then
            hata "İçerik artık aynı değil, atlandı: $yol"
            continue
        fi

        # Kopyanın yerine link koymak, bulunduğu dizine yazma izni ister
        if ! yazma_kontrol "$(dirname -- "$yol")"; then
            continue
        fi

        boyut=$(stat -c %s "$yol")
        gecici="$yol.diskci_gecici"

        # Önce geçici isimle link kurulur, başarılı olursa kopyanın yerine taşınır.
        # Link kurulamazsa (örneğin farklı disk bölümü) kopya silinmemiş olur.
        if ln "$asil" "$gecici" 2>> "$LOG_DOSYASI" && mv -f "$gecici" "$yol"; then
            sayi=$((sayi + 1))
            kazanc=$((kazanc + boyut))
            log_yaz BILGI "Sert link ile birleştirildi: $yol -> $asil"
        else
            rm -f "$gecici"
            hata "Birleştirilemedi: $yol"
        fi
    done < "$YINELENEN_LISTESI"

    echo "$sayi dosya birleştirildi, $(numfmt --to=iec "$kazanc") alan kazanıldı."
    log_yaz BILGI "Birleştirme bitti: $sayi dosya, $kazanc bayt"
}
