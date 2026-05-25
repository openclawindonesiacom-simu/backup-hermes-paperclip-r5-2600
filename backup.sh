#!/usr/bin/env bash
# =============================================================================
# backup.sh - Script untuk backup Hermes Agent dan PaperclipAI
# =============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
BACKUP_PATHS_FILE="$SCRIPT_DIR/.backup-paths"
HERMES_DEST="$SCRIPT_DIR/hermes-agent"
PAPERCLIP_DEST="$SCRIPT_DIR/paperclipai"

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

# Fungsi untuk mencari instalasi
search_installation() {
    local name="$1"
    shift
    local search_patterns=("$@")
    local found_paths=()

    print_info "Mencari instalasi $name..."

    # Cari di lokasi umum
    for pattern in "${search_patterns[@]}"; do
        expanded_path=$(eval echo "$pattern")
        if [ -d "$expanded_path" ]; then
            found_paths+=("$expanded_path")
        fi
    done

    # Cari menggunakan find
    while IFS= read -r path; do
        if [ -n "$path" ] && [[ ! " ${found_paths[*]} " =~ " ${path} " ]]; then
            found_paths+=("$path")
        fi
    done < <(find "$HOME" -maxdepth 3 -type d -iname "*${name}*" 2>/dev/null || true)

    if [ ${#found_paths[@]} -eq 0 ]; then
        return 1
    fi

    # Tampilkan hasil
    echo ""
    echo "Ditemukan ${#found_paths[@]} lokasi untuk $name:"
    for i in "${!found_paths[@]}"; do
        echo "  [$((i+1))] ${found_paths[$i]}"
    done
    echo "  [0] Masukkan path secara manual"
    echo ""

    read -rp "Pilih nomor (1-${#found_paths[@]}, atau 0 untuk manual): " choice

    if [ "$choice" = "0" ]; then
        read -rp "Masukkan path lengkap untuk $name: " manual_path
        if [ -d "$manual_path" ]; then
            echo "$manual_path"
            return 0
        else
            print_error "Path tidak ditemukan: $manual_path"
            return 1
        fi
    elif [ "$choice" -ge 1 ] 2>/dev/null && [ "$choice" -le ${#found_paths[@]} ] 2>/dev/null; then
        echo "${found_paths[$((choice-1))]}"
        return 0
    else
        print_error "Pilihan tidak valid"
        return 1
    fi
}

# Fungsi untuk memeriksa file sensitif
check_sensitive_files() {
    local source_path="$1"
    local sensitive_files=()

    while IFS= read -r file; do
        [ -n "$file" ] && sensitive_files+=("$file")
    done < <(find "$source_path" \( -name ".env" -o -name "*secret*" -o -name "*key*" -o -name "*token*" -o -name "*.pem" -o -name "*.key" \) -type f 2>/dev/null || true)

    if [ ${#sensitive_files[@]} -gt 0 ]; then
        echo ""
        print_warn "File sensitif ditemukan di $source_path:"
        for file in "${sensitive_files[@]}"; do
            echo "  - ${file#$source_path/}"
        done
        echo ""
        print_warn "File ini mungkin berisi API keys, secrets, atau token!"
        read -rp "Apakah Anda ingin menyertakan file sensitif ini? (y/N): " include_sensitive
        if [[ "$include_sensitive" =~ ^[Yy]$ ]]; then
            print_warn "File sensitif akan disertakan. Pastikan repository ini PRIVATE!"
            return 0
        else
            print_info "File sensitif akan di-exclude dari backup."
            return 1
        fi
    fi
    return 0
}

# Fungsi untuk melakukan backup dengan rsync
do_backup() {
    local source="$1"
    local dest="$2"
    local name="$3"
    local exclude_sensitive="$4"

    local rsync_opts=(-av --delete --progress)

    # Exclude umum
    rsync_opts+=(--exclude='node_modules' --exclude='__pycache__' --exclude='.venv' --exclude='venv')
    rsync_opts+=(--exclude='*.log' --exclude='*.tmp' --exclude='*.cache')
    rsync_opts+=(--exclude='.DS_Store' --exclude='core' --exclude='core.*')

    # Exclude file sensitif jika diminta
    if [ "$exclude_sensitive" = "yes" ]; then
        rsync_opts+=(--exclude='.env' --exclude='*secret*' --exclude='*key*' --exclude='*token*' --exclude='*.pem')
    fi

    print_info "Memulai backup $name..."
    print_info "Sumber: $source"
    print_info "Tujuan: $dest"
    echo ""

    # Bersihkan destination (kecuali .gitkeep) dan sync
    rsync "${rsync_opts[@]}" "$source/" "$dest/"

    print_success "Backup $name selesai!"
}

# Fungsi untuk menyimpan path ke config
save_paths() {
    local hermes_path="$1"
    local paperclip_path="$2"

    cat > "$BACKUP_PATHS_FILE" << EOF
# File ini menyimpan lokasi instalasi yang terakhir di-backup
# Digunakan oleh restore.sh untuk mengetahui lokasi restore default
HERMES_PATH=$hermes_path
PAPERCLIP_PATH=$paperclip_path
BACKUP_DATE=$(date '+%Y-%m-%d %H:%M:%S')
EOF
    print_info "Path tersimpan di $BACKUP_PATHS_FILE"
}

# =============================================================================
# MAIN
# =============================================================================

echo "============================================="
echo "  Backup Hermes Agent & PaperclipAI"
echo "============================================="
echo ""

# Lokasi pencarian Hermes Agent
HERMES_SEARCH_PATHS=(
    '~/.hermes-agent'
    '~/hermes-agent'
    '~/.local/share/hermes-agent'
    '/opt/hermes-agent'
    '~/.config/hermes-agent'
)

# Lokasi pencarian PaperclipAI
PAPERCLIP_SEARCH_PATHS=(
    '~/.paperclipai'
    '~/paperclipai'
    '~/.local/share/paperclipai'
    '/opt/paperclipai'
    '~/.config/paperclipai'
)

# --- Cari Hermes Agent ---
HERMES_PATH=""
if result=$(search_installation "hermes" "${HERMES_SEARCH_PATHS[@]}"); then
    HERMES_PATH="$result"
else
    print_warn "Hermes Agent tidak ditemukan secara otomatis."
    read -rp "Masukkan path instalasi Hermes Agent (kosongkan untuk skip): " HERMES_PATH
fi

# --- Cari PaperclipAI ---
PAPERCLIP_PATH=""
if result=$(search_installation "paperclip" "${PAPERCLIP_SEARCH_PATHS[@]}"); then
    PAPERCLIP_PATH="$result"
else
    print_warn "PaperclipAI tidak ditemukan secara otomatis."
    read -rp "Masukkan path instalasi PaperclipAI (kosongkan untuk skip): " PAPERCLIP_PATH
fi

echo ""
echo "============================================="
echo "  Ringkasan Backup"
echo "============================================="
echo ""
[ -n "$HERMES_PATH" ] && echo "  Hermes Agent : $HERMES_PATH" || echo "  Hermes Agent : (skip)"
[ -n "$PAPERCLIP_PATH" ] && echo "  PaperclipAI  : $PAPERCLIP_PATH" || echo "  PaperclipAI  : (skip)"
echo ""
read -rp "Lanjutkan backup? (Y/n): " confirm
if [[ "$confirm" =~ ^[Nn]$ ]]; then
    print_info "Backup dibatalkan."
    exit 0
fi

# --- Backup Hermes Agent ---
if [ -n "$HERMES_PATH" ] && [ -d "$HERMES_PATH" ]; then
    exclude_sensitive="no"
    if ! check_sensitive_files "$HERMES_PATH"; then
        exclude_sensitive="yes"
    fi
    do_backup "$HERMES_PATH" "$HERMES_DEST" "Hermes Agent" "$exclude_sensitive"
fi

# --- Backup PaperclipAI ---
if [ -n "$PAPERCLIP_PATH" ] && [ -d "$PAPERCLIP_PATH" ]; then
    exclude_sensitive="no"
    if ! check_sensitive_files "$PAPERCLIP_PATH"; then
        exclude_sensitive="yes"
    fi
    do_backup "$PAPERCLIP_PATH" "$PAPERCLIP_DEST" "PaperclipAI" "$exclude_sensitive"
fi

# Simpan path
save_paths "${HERMES_PATH:-}" "${PAPERCLIP_PATH:-}"

# --- Git add, commit, push ---
echo ""
print_info "Menyimpan perubahan ke Git..."
cd "$SCRIPT_DIR"

git add -A
COMMIT_MSG="backup: $(date '+%Y-%m-%d %H:%M:%S')"
if git diff --cached --quiet; then
    print_info "Tidak ada perubahan untuk di-commit."
else
    git commit -m "$COMMIT_MSG"
    print_success "Commit berhasil: $COMMIT_MSG"

    print_info "Melakukan push ke remote..."
    if git push; then
        print_success "Push berhasil!"
    else
        print_error "Push gagal. Silakan lakukan 'git push' secara manual."
    fi
fi

echo ""
print_success "Backup selesai!"
echo ""
