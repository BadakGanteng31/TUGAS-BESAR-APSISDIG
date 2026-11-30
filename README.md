# Akselerator CNN INT8 Mini untuk Klasifikasi Digit Tulisan Tangan 8×8

Tugas Besar Aplikasi Sistem Digital (ACK3DAB3), Telkom University. Topik 8: AI Accelerator & CNN.

**Judul lengkap:** Perancangan Akselerator CNN INT8 Mini untuk Klasifikasi Digit Tulisan Tangan 8×8 (Dataset UCI Optical Recognition of Handwritten Digits): Dari RTL hingga GDSII dengan LibreLane.

## Sistem
Satu core RTL portabel yang mengklasifikasikan gambar 8×8 menjadi digit 0–9 dengan aritmetika INT8:

`gambar 8×8 → conv 3×3 → ReLU → max-pool 2×2 → FC 9→10 → argmax → digit`

Tingkatan cakupan: MVP (conv, ReLU, max-pool, FSM), Target (+ FC dan argmax), Stretch (lebih banyak filter).
Rincian lengkap, keputusan tim, dan aturan kerja ada di [`docs/tubes-context.md`](docs/tubes-context.md).

## Tim
| Anggota | Peran |
|---|---|
| Labiib | RTL designer (datapath) |
| Raenaldi | RTL designer (kontrol) |
| Deftrian Wicaksana | Verification engineer |
| Ardian | Physical designer |

## Struktur repo
| Folder | Isi |
|---|---|
| `src/datapath/` | RTL datapath: `mac_int8`, `conv3x3`, `relu`, `maxpool2x2` |
| `src/control/` | RTL kontrol: FSM, `fc_layer`, `argmax`, `top` |
| `tb/` | Testbench self-checking, golden model Python, waveform `.vcd` |
| `tb/vectors/` | Golden vector (gambar, label, nilai antara) |
| `fpga/` | Wrapper vendor, constraint pin dan timing, demo DESim |
| `librelane/` | `config.json` dan hasil run terbaru |
| `docs/` | Laporan, slide, analisis log, tabel FPGA vs ASIC |

## Aturan kerja
- Satu cabang per orang (contoh: `labiib/datapath`, `raenaldi/control`, `ardian/librelane`, `deftrian/tb`).
- Gabung ke `main` hanya bila lint Verilator bersih dan testbench PASS.
- Core tidak boleh memuat kode vendor (PLL, pin, primitive); semuanya di wrapper `fpga/`.
- Jangan mengubah nama modul, port, atau lebar bit yang sudah dibekukan tanpa mengabari tim.

## Cara menjalankan
Diisi seiring berjalannya proyek (lint, simulasi, sintesis FPGA, LibreLane).

- **LibreLane (ASIC, Sky130):** lihat [`librelane/README.md`](librelane/README.md). Singkatnya, di Ubuntu/WSL: `bash librelane/run_final.sh`.

## Checkpoint
- W12: demo FPGA jalan di DESim
- W13: GDS bersih (DRC 0, LVS clean)
- W14: tenggat kelompok (laporan, slide, latihan demo)
