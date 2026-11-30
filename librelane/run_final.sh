#!/usr/bin/env bash
# run_final.sh - satu perintah untuk run LibreLane resmi (pemilik: Ardian, physical designer)
#
#   bash librelane/run_final.sh            # dari root repo, di Ubuntu/WSL
#
# Yang dilakukan:
#   1. menjalankan LibreLane dengan librelane/config.json (RTL resmi src/, BUKAN stub)
#   2. meringkas log jadi docs/analisis_librelane.md (librelane/scripts/analisis_log.py)
#   3. menyalin gambar layout ke docs/img/layout_top.png
# Hasil run ada di librelane/runs/RUN_<tanggal>. Folder runs/ diabaikan git (.gitignore tim);
# run yang dipakai laporan ditambahkan manual dengan `git add -f` setelah dicek bersih.
set -euo pipefail
cd "$(dirname "$0")/.."
LL="${LIBRELANE_DIR:-$HOME/librelane}"
TAG="RUN_$(date +%Y-%m-%d_%H-%M-%S)"

if [ -z "$(ls src/datapath/*.sv 2>/dev/null)" ]; then
  echo "src/datapath/ masih kosong: RTL datapath resmi belum ada, run final dibatalkan." >&2
  exit 1
fi

# shellcheck disable=SC1091
. /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
nix-shell "$LL/shell.nix" --run "librelane librelane/config.json --run-tag $TAG"

RUN="librelane/runs/$TAG"
python3 librelane/scripts/analisis_log.py "$RUN" -o docs/analisis_librelane.md
mkdir -p docs/img
cp "$RUN/final/render/top.png" docs/img/layout_top.png 2>/dev/null || echo "(gambar layout tidak ditemukan)"

echo
echo "Selesai: $RUN"
echo "Analisis : docs/analisis_librelane.md"
echo "Layout   : docs/img/layout_top.png   |   GDS: $RUN/final/gds/top.gds"
