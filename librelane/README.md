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
| Target clock | 20 ns (50 MHz) | Belum ditetapkan tim. 50 MHz = clock umum board DE-series; samakan dengan target FPGA |
| Utilization core | 40 % | Titik awal aman; dinaikkan setelah run pertama bersih |

## Lokasi RTL yang dibaca
`src/cnn_params_pkg.sv`, `src/datapath/*.sv` (Labiib), `src/control/*.sv` (Raenaldi), sesuai bagian 10 v2.
Stub di `tb/stub_kontrol/` **tidak** ikut, karena GDS harus dari RTL resmi.
Selama `src/datapath/` masih kosong, LibreLane berhenti dengan error "file tidak ditemukan"; itu wajar.

## Catatan pin I/O
Antarmuka v2 menghapus port `score` dari `top`, jadi `top` hanya punya sekitar 17 pin
(`clk`, `rst`, `pix_in[7:0]`, `pix_valid`, `start`, `digit[3:0]`, `done`). Ukuran die kemungkinan
ditentukan logika (register gambar 64×8 + MAC), bukan I/O. Angka pastinya dari run pertama.
