#!/usr/bin/env bash
# Jalankan lint + simulasi unit dengan Verilator. Dari root repo:  bash tb/run_unit.sh [relu|maxpool2x2|all]
# Memakai src/<modul>.sv bila sudah ada; jika belum, memakai placeholder tb/ref/<modul>.sv.
set -euo pipefail
cd "$(dirname "$0")/.."
python3 tb/gen_unit_vectors.py
mkdir -p build

run_one() {
  local mod="$1" tbname="$2"
  local rtl="src/${mod}.sv"
  if [ ! -f "$rtl" ]; then rtl="tb/ref/${mod}.sv"; echo ">> $mod: pakai PLACEHOLDER $rtl"; else echo ">> $mod: pakai RTL $rtl"; fi
  echo "-- lint $mod"
  verilator --lint-only -Wall --top-module "$mod" "$rtl"
  echo "-- simulasi $mod"
  verilator --binary --timing --timescale 1ns/1ps -Wall -Wno-fatal --trace --top-module "$tbname" \
    --Mdir "build/$mod" "$rtl" "tb/${tbname}.sv" > "build/${mod}.log" 2>&1 || { cat "build/${mod}.log"; exit 1; }
  "build/$mod/V${tbname}"
}

target="${1:-all}"
if [ "$target" = "relu" ] || [ "$target" = "all" ]; then run_one relu tb_relu; fi
if [ "$target" = "maxpool2x2" ] || [ "$target" = "all" ]; then run_one maxpool2x2 tb_maxpool2x2; fi
