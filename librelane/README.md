# librelane/ — alur ASIC (pemilik: Ardian, physical designer)

## Isi
| File | Fungsi |
|---|---|
| `config.json` | Konfigurasi LibreLane untuk core `top` (TEMPLATE, lihat asumsi di bawah) |
| `run_final.sh` | Satu perintah: run LibreLane + analisis + gambar layout |
| `scripts/analisis_log.py` | Meringkas satu run menjadi tabel Markdown sesuai checklist analisis brief (hal. 7) |
| `runs/` | Hasil run. Brief meminta run dengan datetime terbaru ikut di repo |

## Menjalankan (di Ubuntu/WSL)
Cara singkat (run + analisis + gambar layout sekaligus):
```bash
cd ~/TUGAS-BESAR-APSISDIG && bash librelane/run_final.sh
```
Skrip menolak jalan selama `src/datapath/` kosong, supaya GDS final tidak dibuat dari stub.

Cara manual:
```bash
cd ~/librelane && nix-shell                  # masuk lingkungan LibreLane (sekali per terminal)
cd ~/TUGAS-BESAR-APSISDIG
librelane librelane/config.json              # run penuh RTL -> GDS (hasil di librelane/runs/RUN_...)
python3 librelane/scripts/analisis_log.py librelane -o docs/analisis_librelane.md
```
GDS ada di `librelane/runs/RUN_.../final/gds/top.gds`, buka dengan `klayout`.

## Keputusan teknis (sudah dicek)
- **`USE_SLANG: true` wajib.** Frontend Yosys bawaan (`read_verilog -sv`) gagal membaca
  `src/cnn_params_pkg.sv` (syntax error baris 9, array `localparam` bertipe unpacked).
  Frontend slang membaca package + port unpacked array (`img [64]`) tanpa error.
  Diuji 2026-12-01 dengan Yosys 0.62 di LibreLane 3.0.17.

## ASUMSI yang belum diputuskan tim (ubah bila berbeda)
| Isi | Nilai sekarang | Alasan / yang perlu dikonfirmasi |
|---|---|---|
| PDK | Sky130 (`sky130_fd_sc_hd`) | Usulan Ardian; sudah terbukti jalan (smoke test + contoh spm bersih) |
| Target clock ASIC | 33,333 ns (30 MHz) | Usulan Ardian berbasis data (lihat "Timing closure" di bawah). FPGA tetap 50 MHz (CLOCK_50 DE1-SoC) |
| Utilization core | 40 % | Titik awal aman; dinaikkan setelah run pertama bersih |

## Lokasi RTL yang dibaca
`src/cnn_params_pkg.sv`, `src/datapath/*.sv` (Labiib), `src/control/*.sv` (Raenaldi), sesuai bagian 10 v2.
Stub di `tb/stub_kontrol/` **tidak** ikut, karena GDS harus dari RTL resmi.
Selama `src/datapath/` masih kosong, LibreLane berhenti dengan error "file tidak ditemukan"; itu wajar.

## Catatan pin I/O
Antarmuka v2 menghapus port `score` dari `top`, jadi `top` hanya punya sekitar 17 pin
(`clk`, `rst`, `pix_in[7:0]`, `pix_valid`, `start`, `digit[3:0]`, `done`). Ukuran die kemungkinan
ditentukan logika (register gambar 64×8 + MAC), bukan I/O. Angka pastinya dari run pertama.

## Timing closure: kenapa 30 MHz (uji coba 2026-12-01, RTL kontrol + stub datapath)
| Percobaan | Clock | Setup slack corner terburuk (ss_100C_1v60) | Semua corner lolos? |
|---|---|---|---|
| Config dasar | 50 MHz | -1,68 ns | tidak |
| SYNTH_STRATEGY DELAY 1 + MAX_FANOUT 6 + repair setelah GRT | 50 MHz | -2,81 ns | tidak (luas +31%) |
| PNR_CORNERS ss/tt/ff | 50 MHz | -1,68 ns (netlist identik dengan config dasar) | tidak |
| Tanpa sel delay (clkdlybuf4s*, dlymetal6s*) | 50 MHz | -2,33 ns | tidak |
| Config dasar | 40 MHz | -2,26 ns | tidak |
| **Config dasar** | **30 MHz** | **+0,83 ns** | **ya** (hold +0,11 ns) |

Jalur kritis: `j[3]`/`k[3]` (indeks FSM) -> pemilih operand -> perkalian 8x8 -> penjumlahan 24 bit -> `acc[23]`.
Resizer OpenROAD sudah memperbaiki semua corner sejak config dasar (447 sel diperbesar, 52 buffer);
perbaikan lewat alat tidak cukup, jadi target clock diturunkan. Pipeline MAC = opsi nilai tambah bila waktu ada.
Sisa slack di 30 MHz tipis dan diukur dengan stub: bila RTL datapath resmi lebih lambat, cadangan 25 MHz (CLOCK_PERIOD 40).
Pelanggaran max slew (~785, sebagian besar di corner ss) masih ada; dibahas di laporan.
