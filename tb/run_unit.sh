#!/usr/bin/env bash
# Lint + simulasi unit datapath dengan Verilator. Dari root repo (venv aktif):
#   bash tb/run_unit.sh [relu|maxpool2x2|mac_int8|conv3x3|all]
# Memakai RTL resmi src/datapath/<modul>.sv bila ada; jika belum, memakai stub tb/stub_kontrol/<modul>.sv
# (stub buatan Raenaldi, perilakunya diuji agar RTL resmi Labiib punya acuan).
set -uo pipefail
cd "$(dirname "$0")/.."
python3 tb/gen_unit_vectors.py || exit 1
mkdir -p build
PKG=src/cnn_params_pkg.sv
SUMMARY=()
FAIL=0

run_one() {
  local mod="$1"
  local rtl="src/datapath/${mod}.sv"
  local src_name="RTL resmi"
  if [ ! -f "$rtl" ]; then rtl="tb/stub_kontrol/${mod}.sv"; src_name="STUB"; fi
  if [ ! -f "$rtl" ]; then echo "!! $mod: tidak ada src/datapath/$mod.sv maupun stub"; FAIL=1; SUMMARY+=("$mod: TIDAK ADA FILE"); return; fi
  echo ">> $mod: memakai $src_name ($rtl)"
  local lint="LINT bersih"
  echo "-- lint $mod"
  if ! verilator --lint-only -Wall --top-module "$mod" $PKG "$rtl"; then lint="LINT ADA PERINGATAN"; fi
  echo "-- simulasi $mod"
  if ! verilator --binary --timing --timescale 1ns/1ps -Wno-fatal --trace --top-module "tb_${mod}" \
       --Mdir "build/$mod" $PKG "$rtl" "tb/tb_${mod}.sv" > "build/${mod}.log" 2>&1; then
    cat "build/${mod}.log"; FAIL=1; SUMMARY+=("$mod ($src_name): GAGAL KOMPILASI, $lint"); return
  fi
  if "build/$mod/Vtb_${mod}" | tee "build/${mod}.run"; grep -q "^PASS" "build/${mod}.run"; then
    SUMMARY+=("$mod ($src_name): PASS, $lint")
  else
    FAIL=1; SUMMARY+=("$mod ($src_name): FAIL, $lint")
  fi
}

target="${1:-all}"
if [ "$target" = "all" ]; then
  for m in relu maxpool2x2 mac_int8 conv3x3; do run_one "$m"; done
else
  run_one "$target"
fi
echo
echo "===== RINGKASAN ====="
printf '%s\n' "${SUMMARY[@]}"
exit $FAIL
