# Backup & Restore: Hermes Agent & PaperclipAI

Repository ini digunakan untuk mem-backup dan me-restore instalasi **Hermes Agent** dan **PaperclipAI** di sistem Linux.

## Tujuan

- Menyimpan backup instalasi Hermes Agent dan PaperclipAI ke GitHub
- Memudahkan restore saat install ulang sistem atau terjadi error
- Menjaga versi backup dengan Git history

## Struktur Repository

```
.
├── hermes-agent/       # Folder backup Hermes Agent
├── paperclipai/        # Folder backup PaperclipAI
├── backup.sh           # Script untuk melakukan backup
├── restore.sh          # Script untuk melakukan restore
├── .backup-paths       # Config path terakhir (otomatis dibuat)
├── .env.template       # Template untuk API keys
├── .gitignore          # File yang di-exclude dari backup
└── README.md           # File ini
```

## Cara Menggunakan

### Prasyarat

- Git sudah terinstall dan terkonfigurasi
- `rsync` terinstall (`sudo apt install rsync`)
- Repository sudah di-clone ke komputer lokal

### Backup

1. Clone repository ini:
   ```bash
   git clone https://github.com/openclawindonesiacom-simu/backup-hermes-paperclip-r5-2600.git
   cd backup-hermes-paperclip-r5-2600
   ```

2. Jalankan script backup:
   ```bash
   ./backup.sh
   ```

3. Script akan:
   - Otomatis mencari lokasi instalasi Hermes Agent dan PaperclipAI
   - Menampilkan lokasi yang ditemukan untuk konfirmasi
   - Memberi peringatan jika ada file sensitif (API keys, secrets, dll.)
   - Menyalin file menggunakan rsync
   - Melakukan git commit dan push otomatis

### Restore

1. Clone repository ini (jika belum ada):
   ```bash
   git clone https://github.com/openclawindonesiacom-simu/backup-hermes-paperclip-r5-2600.git
   cd backup-hermes-paperclip-r5-2600
   ```

2. Jalankan script restore:
   ```bash
   ./restore.sh
   ```

3. Script akan:
   - Pull data terbaru dari remote
   - Menampilkan lokasi restore default (dari backup terakhir)
   - Menampilkan ringkasan (ukuran, jumlah file) sebelum restore
   - Meminta konfirmasi sebelum melanjutkan
   - Menyalin file dengan rsync (menjaga permission file)

### Backup Manual

Jika Anda ingin melakukan backup secara manual tanpa script:

```bash
# Salin file Hermes Agent
rsync -av --delete /path/ke/hermes-agent/ ./hermes-agent/

# Salin file PaperclipAI
rsync -av --delete /path/ke/paperclipai/ ./paperclipai/

# Commit dan push
git add -A
git commit -m "backup: manual $(date '+%Y-%m-%d')"
git push
```

### Restore Manual

```bash
# Pull data terbaru
git pull

# Restore Hermes Agent
rsync -av --perms ./hermes-agent/ /path/tujuan/hermes-agent/

# Restore PaperclipAI
rsync -av --perms ./paperclipai/ /path/tujuan/paperclipai/
```

## Peringatan: File Sensitif

**PENTING:** Instalasi Hermes Agent dan PaperclipAI mungkin berisi file sensitif seperti:

- `.env` (API keys, database credentials)
- File dengan nama mengandung `secret`, `key`, atau `token`
- File sertifikat (`.pem`, `.key`)

### Rekomendasi:

1. **Pastikan repository ini PRIVATE** jika Anda menyertakan file sensitif
2. Gunakan `.env.template` sebagai referensi, bukan file `.env` asli
3. Script backup akan memperingatkan Anda jika menemukan file sensitif
4. Jika ragu, pilih untuk TIDAK menyertakan file sensitif saat backup

### Mengecek apakah ada secret yang ter-commit:

```bash
# Cari file yang mungkin berisi secret
find . -name ".env" -o -name "*secret*" -o -name "*key*" -o -name "*token*" | grep -v node_modules | grep -v .git
```

## Backup Otomatis dengan Cron

Untuk melakukan backup secara berkala (misalnya setiap hari pukul 02:00):

1. Buka crontab:
   ```bash
   crontab -e
   ```

2. Tambahkan baris berikut:
   ```cron
   0 2 * * * cd /path/ke/backup-hermes-paperclip-r5-2600 && ./backup.sh --auto 2>&1 >> /tmp/backup-hermes-paperclip.log
   ```

   Ganti `/path/ke/backup-hermes-paperclip-r5-2600` dengan lokasi repository Anda.

3. Untuk backup mingguan (setiap Senin pukul 03:00):
   ```cron
   0 3 * * 1 cd /path/ke/backup-hermes-paperclip-r5-2600 && ./backup.sh --auto 2>&1 >> /tmp/backup-hermes-paperclip.log
   ```

> **Catatan:** Untuk backup otomatis via cron, pastikan:
> - SSH key sudah dikonfigurasi untuk push tanpa password
> - Atau gunakan credential helper: `git config --global credential.helper store`
> - Path di `.backup-paths` sudah tersimpan dari backup manual sebelumnya

## File .gitignore

File `.gitignore` sudah dikonfigurasi untuk mengecualikan:

- `node_modules/`, `__pycache__/`, virtual environments
- File log dan temporary
- File model besar (`*.bin`, `*.pt`, `*.onnx`, `*.safetensors`)
- Core dumps

Jika Anda ingin mem-backup file model, edit `.gitignore` dan hapus baris yang sesuai (perhatikan batas ukuran GitHub: 100MB per file).

## Tips

- Lakukan backup sebelum update atau perubahan besar
- Cek `git log` untuk melihat riwayat backup
- Gunakan `git diff` untuk melihat perubahan sejak backup terakhir
- Jika file terlalu besar untuk GitHub, pertimbangkan menggunakan Git LFS
