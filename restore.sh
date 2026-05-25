#!/usr/bin/env bash
# =============================================================================
# restore.sh - Script untuk restore Hermes Agent dan PaperclipAI dari backup
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_PATHS_FILE="$SCRIPT_DIR/.backup-paths"
HERMES_SRC="$SCRIPT_DIR/hermes-agent"
PAPERCLIP_SRC="$SCRIPT_DIR/paperclipai"

# Warna untuk output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

print_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[OK]${NC} $1"; }
print_warn() { echo -e "${YELLOW}[PERINGATAN]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Fungsi untuk membaca path default dari config
get_default_path() {
    local key="$1"
    if [ -f "$BACKUP_PATHS_FILE" ]; then
        grep "^${key}=" "$BACKUP_PATHS_FILE" 2>/dev/null | cut -d'=' -f2-
    fi
}

# Fungsi untuk menghitung ukuran folder
get_folder_size() {
    local path="$1"
    if [ -d "$path" ]; then
        du -sh "$path" 2>/dev/null | cut -f1
    else
        echo "0"
    fi
}

# Fungsi untuk menghitung jumlah file
get_file_count() {
    local path="$1"
    if [ -d "$path" ]; then
        find "$path" -type f | wc -l
    else
        echo "0"
    fi
}

# Fungsi untuk menampilkan ringkasan sebelum restore
show_summary() {
    local src="$1"
    local dest="$2"
    local name="$3"

    local size
    size=$(get_folder_size "$src")
    local count
    count=$(get_file_count "$src")

    echo ""
    echo "  $name:"
    echo "    Sumber  : $src"
    echo "    Tujuan  : $dest"
    echo "    Ukuran  : $size"
    echo "    File    : $count file(s)"

    if [ -d "$dest" ]; then
        local dest_size
        dest_size=$(get_folder_size "$dest")
        local dest_count
        dest_count=$(get_file_count "$dest")
        print_warn "  Folder tujuan sudah ada ($dest_count file, $dest_size)"
        print_warn "  File yang ada akan ditimpa!"
    fi
}

# Fungsi untuk melakukan restore
do_restore() {
    local src="$1"
    local dest="$2"
    local name="$3"

    print_info "Memulai restore $name..."
    print_info "Sumber: $src"
    print_info "Tujuan: $dest"

    # Buat direktori tujuan jika belum ada
    mkdir -p "$dest"

    # Rsync dengan preserve permissions
    rsync -av --progress --perms --owner --group "$src/" "$dest/"

    print_success "Restore $name selesai!"
}

# Fungsi untuk mengecek apakah backup ada
check_backup_exists() {
    local src="$1"
    local name="$2"

    # Cek apakah folder ada dan berisi file selain .gitkeep
    if [ ! -d "$src" ]; then
        return 1
    fi

    local file_count
    file_count=$(find "$src" -type f ! -name ".gitkeep" | wc -l)
    if [ "$file_count" -eq 0 ]; then
        return 1
    fi

    return 0
}

# =============================================================================
# MAIN
# =============================================================================

echo "============================================="
echo "  Restore Hermes Agent & PaperclipAI"
echo "============================================="
echo ""

# Pull perubahan terbaru
print_info "Mengambil data terbaru dari remote..."
cd "$SCRIPT_DIR"
if git pull 2>/dev/null; then
    print_success "Repository up to date."
else
    print_warn "Tidak dapat pull dari remote. Menggunakan data lokal."
fi
echo ""

# Cek apakah ada backup
HAS_HERMES=false
HAS_PAPERCLIP=false

if check_backup_exists "$HERMES_SRC" "Hermes Agent"; then
    HAS_HERMES=true
    print_success "Backup Hermes Agent ditemukan."
else
    print_warn "Backup Hermes Agent tidak ditemukan atau kosong."
fi

if check_backup_exists "$PAPERCLIP_SRC" "PaperclipAI"; then
    HAS_PAPERCLIP=true
    print_success "Backup PaperclipAI ditemukan."
else
    print_warn "Backup PaperclipAI tidak ditemukan atau kosong."
fi

if [ "$HAS_HERMES" = false ] && [ "$HAS_PAPERCLIP" = false ]; then
    print_error "Tidak ada backup yang tersedia untuk di-restore."
    print_info "Jalankan backup.sh terlebih dahulu untuk membuat backup."
    exit 1
fi

echo ""

# --- Tentukan tujuan restore Hermes Agent ---
HERMES_DEST=""
if [ "$HAS_HERMES" = true ]; then
    default_hermes=$(get_default_path "HERMES_PATH")
    if [ -n "$default_hermes" ]; then
        read -rp "Restore Hermes Agent ke [$default_hermes]: " custom_hermes
        HERMES_DEST="${custom_hermes:-$default_hermes}"
    else
        read -rp "Masukkan path tujuan restore Hermes Agent (contoh: ~/.hermes-agent): " HERMES_DEST
    fi
    # Expand tilde
    HERMES_DEST="${HERMES_DEST/#\~/$HOME}"
fi

# --- Tentukan tujuan restore PaperclipAI ---
PAPERCLIP_DEST=""
if [ "$HAS_PAPERCLIP" = true ]; then
    default_paperclip=$(get_default_path "PAPERCLIP_PATH")
    if [ -n "$default_paperclip" ]; then
        read -rp "Restore PaperclipAI ke [$default_paperclip]: " custom_paperclip
        PAPERCLIP_DEST="${custom_paperclip:-$default_paperclip}"
    else
        read -rp "Masukkan path tujuan restore PaperclipAI (contoh: ~/.paperclipai): " PAPERCLIP_DEST
    fi
    # Expand tilde
    PAPERCLIP_DEST="${PAPERCLIP_DEST/#\~/$HOME}"
fi

# --- Tampilkan ringkasan ---
echo ""
echo "============================================="
echo "  Ringkasan Restore"
echo "============================================="

if [ -n "$HERMES_DEST" ]; then
    show_summary "$HERMES_SRC" "$HERMES_DEST" "Hermes Agent"
fi

if [ -n "$PAPERCLIP_DEST" ]; then
    show_summary "$PAPERCLIP_SRC" "$PAPERCLIP_DEST" "PaperclipAI"
fi

echo ""
echo "============================================="
echo ""
print_warn "Proses restore akan menimpa file yang ada di tujuan!"
read -rp "Lanjutkan restore? (y/N): " confirm
if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    print_info "Restore dibatalkan."
    exit 0
fi

echo ""

# --- Lakukan restore ---
if [ -n "$HERMES_DEST" ]; then
    do_restore "$HERMES_SRC" "$HERMES_DEST" "Hermes Agent"
    echo ""
fi

if [ -n "$PAPERCLIP_DEST" ]; then
    do_restore "$PAPERCLIP_SRC" "$PAPERCLIP_DEST" "PaperclipAI"
    echo ""
fi

echo ""
print_success "Semua restore selesai!"
echo ""
print_info "Catatan: Jika aplikasi memerlukan API keys, pastikan file .env sudah dikonfigurasi."
print_info "Lihat .env.template untuk referensi."
echo ""
