#!/bin/bash
# cron.sh - raporun crontab ile zamanlanması

# diskci'nin crontab satırlarını diğer satırlardan ayırmak için kullanılan etiket
CRON_ETIKETI="# diskci-rapor"

# Zaman ifadesinin 5 alanlı cron biçiminde olup olmadığını kontrol eder.
# Örnek geçerli değerler: "0 9 * * *", "*/30 * * * 1-5"
cron_zamani_gecerli_mi() {
    echo "$1" | grep -Eq '^([0-9*/,-]+[[:space:]]+){4}[0-9*/,-]+$'
}

# crontab komutunun kurulu olup olmadığını kontrol eder.
cron_kontrol() {
    if ! command -v crontab > /dev/null 2>&1; then
        hata "crontab bulunamadı. Kurmak için: sudo apt install cron"
        return 1
    fi
    return 0
}

# Rapor işlevini crontab'a ekler. Önceki diskci satırı varsa yenisiyle değiştirilir.
# Kullanım: cron_ekle "0 9 * * *"
cron_ekle() {
    local zaman="$1"
    local satir

    cron_kontrol || return 1

    if ! cron_zamani_gecerli_mi "$zaman"; then
        hata "Geçersiz cron zamanı: '$zaman' (örnek: \"0 9 * * *\")"
        return 1
    fi

    # Yolda boşluk olabileceği için betik yolu tırnak içine alınır.
    # Rapor zaten dosyaya kaydedildiği için ekran çıktısı atılır,
    # hata çıktısı ise log dosyasına eklenir.
    satir="$zaman \"$BETIK_DIZINI/arac.sh\" --rapor > /dev/null 2>> \"$LOG_DOSYASI\" $CRON_ETIKETI"

    # Mevcut crontab'dan eski diskci satırı çıkarılır, yenisi eklenir
    if ! { crontab -l 2>/dev/null | grep -vF "$CRON_ETIKETI"; echo "$satir"; } | crontab -; then
        hata "crontab güncellenemedi."
        return 1
    fi

    echo "Rapor zamanlandı: $zaman"
    log_yaz BILGI "Cron eklendi: $zaman"
}

# diskci satırını crontab'dan kaldırır.
cron_kaldir() {
    cron_kontrol || return 1

    if ! crontab -l 2>/dev/null | grep -qF "$CRON_ETIKETI"; then
        echo "crontab'da diskci görevi yok."
        return 0
    fi

    if ! crontab -l 2>/dev/null | grep -vF "$CRON_ETIKETI" | crontab -; then
        hata "crontab güncellenemedi."
        return 1
    fi

    echo "Zamanlanmış rapor görevi kaldırıldı."
    log_yaz BILGI "Cron kaldırıldı"
}

# crontab'daki diskci görevini gösterir.
cron_durum() {
    local satir

    cron_kontrol || return 1

    satir=$(crontab -l 2>/dev/null | grep -F "$CRON_ETIKETI")
    if [ -n "$satir" ]; then
        echo "Zamanlanmış görev var:"
        echo "  $satir"
    else
        echo "Zamanlanmış diskci görevi yok."
    fi
}
