#!/usr/bin/env bash
# Regresi pengembang (Raenaldi): lint Verilator, testbench core, testbench wrapper, cek sintesis Yosys.
# Jalankan dari root repo di Git Bash:  bash tb/run_dev.sh
# Butuh OSS CAD Suite di PATH (atau di OSS_CAD, default C:/Users/<user>/tools/oss-cad-suite).
set -euo pipefail
OSS_CAD="${OSS_CAD:-$HOME/tools/oss-cad-suite}"
export PATH="$OSS_CAD/bin:$OSS_CAD/lib:$PATH"
cd "$(dirname "$0")/.."
mkdir -p build

# Datapath: RTL resmi Labiib src/datapath/<modul>.sv bila ada; bila belum, stub uji tb/stub_kontrol/<modul>.sv.
RTL="src/cnn_params_pkg.sv src/control/ctrl_fsm.sv src/control/fc_layer.sv src/control/argmax.sv src/control/top.sv"
for m in mac_int8 conv3x3 relu maxpool2x2; do
  if [ -f "src/datapath/$m.sv" ]; then RTL="$RTL src/datapath/$m.sv"; else RTL="$RTL tb/stub_kontrol/$m.sv"; fi
done
echo "== datapath dipakai: $(echo "$RTL" | tr ' ' '\n' | grep -E 'datapath|stub' | tr '\n' ' ')"

python fpga/gen_demo.py  # ROM demo wrapper dari golden resmi

echo "== lint core"
verilator --lint-only -Wall --top-module top $RTL
echo "== lint wrapper"
verilator --lint-only -Wall -Ifpga/gen --top-module fpga_top fpga/fpga_top.sv $RTL

echo "== varian akumulator 18 bit (untuk analisis LibreLane)"
verilator --lint-only -Wall -GACC_W=18 --top-module top $RTL
iverilog -g2012 -Ptb_top_dev.ACC_W=18 -o build/tb_top_18.vvp tb/tb_top_dev.sv $RTL 2>&1 | grep -v "sorry: constant selects" || true
vvp -n build/tb_top_18.vvp > build/tb_top_18.log
grep "^PASS" build/tb_top_18.log

echo "== testbench core"
iverilog -g2012 -o build/tb_top_dev.vvp tb/tb_top_dev.sv $RTL 2>&1 | grep -v "sorry: constant selects" || true
vvp -n build/tb_top_dev.vvp | tee build/tb_top_dev.log | grep -E "^(PASS|FAIL)|gambar diuji|cocok"
grep -q "^PASS" build/tb_top_dev.log

echo "== testbench wrapper"
iverilog -g2012 -Ifpga/gen -o build/tb_fpga.vvp fpga/tb_fpga_top_dev.sv fpga/fpga_top.sv $RTL 2>&1 | grep -v "sorry: constant selects" || true
vvp -n build/tb_fpga.vvp | tee build/tb_fpga.log | grep -E "^(PASS|FAIL)|demo:"
grep -q "^PASS" build/tb_fpga.log

echo "== sintesis Yosys generik (tanpa latch)"
# frontend slang: read_verilog bawaan Yosys belum bisa membaca array localparam di cnn_params_pkg.sv
yosys -q -m slang -p "read_slang $RTL --top top; synth -top top; tee -o build/yosys_stat.txt stat; select -assert-none t:\$dlatch t:\$_DLATCH_*"
grep -E "^ +[0-9]+ cells$" build/yosys_stat.txt | tail -1
echo "SEMUA LOLOS"
