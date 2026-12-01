# Bagian kontrol: FSM, FC, argmax, top, wrapper FPGA

Pemilik: Raenaldi (RTL designer, kontrol). Dibuat 30 November 2026, diselaraskan dengan repo tim 1 Desember 2026.
Status: **USULAN**. Nama port, lebar bit, dan format file di dokumen ini belum dibekukan tim (`docs/tubes-context.md` bagian 7 dan 8).

## 1. Isi folder

| Path | Pemilik | Isi |
|---|---|---|
| `src/control/ctrl_fsm.sv` | Raenaldi | FSM 8 state + pencacah, hanya kontrol |
| `src/control/fc_layer.sv` | Raenaldi | ROM bobot FC 9→10 (`WF`, `BF` dari `src/cnn_params_pkg.sv`) |
| `src/control/argmax.sv` | Raenaldi | argmax berjalan atas 10 skor |
| `src/control/top.sv` | Raenaldi | core: register gambar, register fitur, mux operand MAC, bias conv `BC` |
| `fpga/fpga_top.sv` | Raenaldi | wrapper DE1-SoC untuk DESim |
| `fpga/fpga_top.sdc` | Raenaldi | clock 50 MHz untuk sintesis FPGA |
| `fpga/desim/` | Raenaldi | proyek DESim (tb.v dari FPGAcademy, MIT, diubah satu baris) |
| `fpga/tb_fpga_top_dev.sv` | Raenaldi | testbench pengembang untuk wrapper |
| `tb/tb_top_dev.sv` | Raenaldi | testbench pengembang untuk core |
| `tb/run_dev.sh` | Raenaldi | regresi: lint, dua testbench, sintesis Yosys |
| `fpga/gen_demo.py` | Raenaldi | bangkitkan ROM demo (`fpga/gen/`) dari `tb/vectors/golden.txt` |
| `tb/stub_kontrol/*.sv` | **Labiib** | STUB UJI `mac_int8`, `conv3x3`, `relu`, `maxpool2x2`, hanya untuk menguji kontrol. Diganti RTL resmi di `src/datapath/` |
| `src/cnn_params_pkg.sv`, `tb/vectors/` | Deftrian (dibangkitkan) | bobot, bias, `SHIFT`, golden vector; jangan diedit manual |

## 2. Diagram blok core

```mermaid
flowchart LR
    PIX[pix_in, pix_valid] --> IMG[img 64x8]
    START[start] --> FSM[ctrl_fsm]
    FSM -- img_we, img_waddr --> IMG
    FSM -- oy, ox, k --> CONV[conv3x3<br/>alamat + bobot]
    CONV -- pix_addr --> IMG
    FSM -- j, i=k --> FC[fc_layer<br/>ROM W, B]
    IMG -- piksel --> MUX{sel_fc}
    FEAT[feat 9x8] -- fitur --> MUX
    CONV -- w_conv --> MUX
    FC -- w_fc, bias --> MUX
    MUX -- a, b, init --> MAC[mac_int8<br/>acc 24 bit]
    MAC -- acc --> RELU[relu]
    RELU --> POOL[maxpool2x2]
    POOL --> FEAT
    MAC -- skor --> AM[argmax]
    AM -- best_idx --> DIG[register digit]
    FSM -- done --> DIG
```

Satu MAC dipakai bergantian untuk conv dan FC. Konvolusi dihitung urut per jendela pool, sehingga max-pool berjalan tanpa buffer 6×6.

## 3. Tabel antarmuka

### 3.1 Core `top`

| Port | Arah | Lebar | Keterangan |
|---|---|---|---|
| `clk` | in | 1 | clock |
| `rst` | in | 1 | reset sinkron, aktif tinggi |
| `pix_in` | in | 8 | piksel 0..16, urutan baris demi baris |
| `pix_valid` | in | 1 | piksel valid; boleh berjeda |
| `start` | in | 1 | mulai saat idle; diabaikan saat sibuk |
| `digit` | out | 4 | hasil 0..9; bertahan sampai `done` berikutnya |
| `done` | out | 1 | pulsa satu siklus saat hasil siap; `digit` baru valid di siklus **setelah** `done` |

### 3.2 Modul milik Raenaldi

| Modul | Port | Arah | Lebar |
|---|---|---|---|
| `ctrl_fsm` | `clk`, `rst`, `start`, `pix_valid` | in | 1 |
| | `img_we` | out | 1 |
| | `img_waddr` | out | 6 |
| | `oy`, `ox` | out | 3 |
| | `k` (tap conv / fitur FC) | out | 4 |
| | `j` (jendela pool / kelas FC) | out | 4 |
| | `sel_fc`, `mac_en`, `mac_clr`, `pool_en`, `pool_clr`, `feat_we`, `am_en`, `am_clr`, `done` | out | 1 |
| `fc_layer` | `j`, `i` | in | 4 |
| | `w` | out | 8 signed |
| | `bias` | out | 24 signed |
| `argmax` | `clk`, `rst`, `en`, `clr` | in | 1 |
| | `score` | in | 24 signed |
| | `idx` | in | 4 |
| | `best_idx` | out | 4 |

### 3.3 Modul milik Labiib (port yang diasumsikan stub, perlu disepakati)

| Modul | Port | Arah | Lebar | Perilaku yang diasumsikan |
|---|---|---|---|---|
| `mac_int8` | `clk`, `rst`, `en`, `clr` | in | 1 | `en&clr`: `acc <= init + a*b`; `en&!clr`: `acc <= acc + a*b` |
| | `init` | in | 24 signed | bias awal (`BC[0]` untuk conv, `BF[j]` untuk FC) |
| | `a`, `b` | in | 8 signed | |
| | `acc` | out | 24 signed | registered |
| `conv3x3` | `oy`, `ox` | in | 3 | posisi output 0..5 |
| | `k` | in | 4 | tap 0..8 = ky*3+kx |
| | `pix_addr` | out | 6 | (oy+ky)*8 + (ox+kx), kombinasional |
| | `w` | out | 8 signed | bobot kernel |
| `relu` | `acc` | in | 24 signed | |
| | `q` | out | 8 signed | min(127, max(0, acc) >>> SHIFT), kombinasional. Requant sebelum pool sama hasilnya dengan kontrak (pool lalu requant) karena monoton. **Beda dengan placeholder `tb/ref/relu.sv` Deftrian (24 bit masuk-keluar, tanpa requant): perlu disepakati** |
| `maxpool2x2` | `clk`, `rst`, `en`, `clr` | in | 1 | `en&clr`: `dout <= din`; `en&!clr`: `dout <= max(dout, din)` |
| | `din` | in | 8 signed | |
| | `dout` | out | 8 signed | registered |

### 3.4 Wrapper `fpga_top` (DESim / DE1-SoC)

| Port | Arah | Lebar | Fungsi di demo |
|---|---|---|---|
| `CLOCK_50` | in | 1 | clock 50 MHz |
| `KEY` | in | 4 | aktif rendah. `KEY[0]` reset, `KEY[1]` jalankan inferensi, `KEY[3:2]` tidak dipakai |
| `SW` | in | 10 | `SW[3:0]` pilih gambar demo 0..9, sisanya tidak dipakai |
| `HEX0` | out | 7 | digit hasil ('-' sebelum inferensi pertama) |
| `HEX2` | out | 7 | label benar gambar terpilih |
| `HEX1`, `HEX3`..`HEX5` | out | 7 | mati |
| `LEDR` | out | 10 | `[0]` hasil valid, `[1]` hasil = label, `[9]` sibuk |

Segmen HEX aktif rendah, urutan `{g,f,e,d,c,b,a}`, sama dengan demo resmi DESim.

## 4. FSM `ctrl_fsm`

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> IDLE: !start
    IDLE --> LOAD: start
    LOAD --> LOAD: piksel < 64
    LOAD --> CONV: piksel ke-64 diterima
    CONV --> CONV: k < 8
    CONV --> CONV_WB: k = 8
    CONV_WB --> CONV: q < 3
    CONV_WB --> POOL_WB: q = 3
    POOL_WB --> CONV: p < 8
    POOL_WB --> FC: p = 8
    FC --> FC: i < 8
    FC --> FC_WB: i = 8
    FC_WB --> FC: j < 9
    FC_WB --> DONE: j = 9
    DONE --> IDLE
```

| No | Dari | Ke | Syarat | Aksi pada state asal |
|---|---|---|---|---|
| 1 | IDLE | IDLE | `start=0` | pencacah di-nol-kan |
| 2 | IDLE | LOAD | `start=1` | |
| 3 | LOAD | LOAD | belum 64 piksel (termasuk `pix_valid=0`) | `img[pix_cnt] <= pix_in` bila `pix_valid` |
| 4 | LOAD | CONV | `pix_valid` dan `pix_cnt=63` | tulis piksel terakhir |
| 5 | CONV | CONV | `k<8` | MAC: piksel × bobot conv (`clr` saat k=0) |
| 6 | CONV | CONV_WB | `k=8` | MAC tap terakhir |
| 7 | CONV_WB | CONV | `q<3` | ReLU → max-pool (`clr` saat q=0) |
| 8 | CONV_WB | POOL_WB | `q=3` | nilai ke-4 jendela masuk max-pool |
| 9 | POOL_WB | CONV | `p<8` | `feat[p] <= pool` |
| 10 | POOL_WB | FC | `p=8` | `feat[8] <= pool` |
| 11 | FC | FC | `i<8` | MAC: fitur × bobot FC (`init`=bias saat i=0) |
| 12 | FC | FC_WB | `i=8` | MAC fitur terakhir |
| 13 | FC_WB | FC | `j<9` | skor kelas j → argmax (`clr` saat j=0) |
| 14 | FC_WB | DONE | `j=9` | skor kelas 9 → argmax |
| 15 | DONE | IDLE | selalu | `done=1`, `digit <= best_idx` (terlihat di siklus berikutnya) |
| — | semua | IDLE | `rst=1` | semua register kontrol di-nol-kan |

## 5. Hasil pengujian (terukur, 1 Desember 2026, terhadap golden resmi commit 79dbef7)

Alat: OSS CAD Suite 2026-11-30 (iverilog, Verilator 5.055, Yosys + frontend slang), Python 3.13.

| Pemeriksaan | Hasil |
|---|---|
| Lint Verilator `-Wall`, core dan wrapper | 0 warning |
| `tb/tb_top_dev.sv`, 203 vektor (200 gambar + 3 kasus tepi) | PASS. 10 skor FC dan digit bit-exact dengan `tb/vectors/golden.txt` |
| Cakupan FSM | 8/8 state, 15/15 transisi, plus reset di tengah inferensi, `start` saat sibuk, `pix_valid` berjeda |
| Uji mutasi (satu skor golden dirusak) | testbench mencetak FAIL, jadi pemeriksaan bekerja |
| `fpga/tb_fpga_top_dev.sv`, 10 gambar demo | PASS. HEX0 dan LEDR sesuai `digit_hw`; 9/10 benar (digit 8 terbaca 1, sama dengan model) |
| Latensi | 64 siklus muat + 470 siklus komputasi per gambar (414 siklus MAC + 55 siklus tulis-balik + 1 DONE) |
| Akurasi pada vektor testbench | 172/200 cocok label |
| Yosys `synth` generik | tanpa latch, 2.688 sel generik, 676 flip-flop |
| Questa Altera Starter FPGA Edition 2025.2 (Quartus Lite 25.1std): `fpga/desim/sim/run_compile.bat` | 0 error, 0 warning |
| Questa `vsim -c` pada `fpga/tb_fpga_top_dev.sv` | PASS, 9/10 gambar demo benar (sama dengan iverilog) |

Angka Yosys di atas adalah sel generik, bukan sel PDK. `read_verilog` bawaan Yosys gagal membaca array `localparam` di `src/cnn_params_pkg.sv`, jadi regresi memakai `read_slang`; alur LibreLane perlu memakai frontend yang sama atau bentuk paket yang lain (Ardian dan Deftrian).

## 6. Belum dikerjakan atau belum diverifikasi

- Proyek DESim sudah dikompilasi dengan Questa dan wrapper lolos testbench di Questa (bagian 5). Demo lewat GUI DESim (klik `KEY`, baca `HEX`) belum dicatat hasilnya.
- Sintesis FPGA (resource, Fmax) dan LibreLane adalah bagian Ardian.
- Stub datapath harus diganti RTL resmi Labiib (`src/datapath/`), lalu `bash tb/run_dev.sh` dijalankan ulang.
- RTL kontrol masih memakai lebar 24 bit tetap, belum parameter `ACC_W`.

## 7. Cara menjalankan

```bash
bash tb/run_dev.sh   # ROM demo + lint + dua testbench + Yosys
```

DESim: buka folder `fpga/desim` sebagai proyek, Compile, lalu Simulate. Pilih gambar dengan `SW[3:0]`, tekan `KEY[0]` sekali untuk reset, tekan `KEY[1]` untuk inferensi.
