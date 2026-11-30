REM Kompilasi proyek DESim akselerator CNN INT8 (dijalankan oleh DESim dari folder sim)
if exist work rmdir /S /Q work

vlib work
vlog ../tb/*.v
vlog -sv +incdir+../../gen ../../../src/cnn_params_pkg.sv ../../../src/control/*.sv ../../../tb/stub_kontrol/*.sv ../../fpga_top.sv
