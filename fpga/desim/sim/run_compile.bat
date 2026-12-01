REM Kompilasi proyek DESim akselerator CNN INT8 (dijalankan oleh DESim dari folder sim)
if exist work rmdir /S /Q work

vlib work
vlog ../tb/*.v
REM Datapath: RTL resmi Labiib src/datapath/<modul>.sv bila ada; bila belum, stub uji tb/stub_kontrol/<modul>.sv
set DP=
for %%m in (mac_int8 conv3x3 relu maxpool2x2) do (
  if exist ..\..\..\src\datapath\%%m.sv (call set "DP=%%DP%% ../../../src/datapath/%%m.sv") else (call set "DP=%%DP%% ../../../tb/stub_kontrol/%%m.sv")
)
vlog -sv +incdir+../../gen ../../../src/cnn_params_pkg.sv ../../../src/control/*.sv %DP% ../../fpga_top.sv
