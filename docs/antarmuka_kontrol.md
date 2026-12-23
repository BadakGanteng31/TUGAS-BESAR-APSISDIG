# Bagian kontrol: FSM, FC, argmax, top, wrapper FPGA

Pemilik: Raenaldi (RTL designer, kontrol). Dibuat 30 November 2026, diselaraskan dengan repo tim 1 Desember 2026.
Status: port dan arsitektur **beku** sesuai `docs/tubes-context.md` bagian 10 (versi 2, disetujui 2026-12-01). Diperbarui 12 Desember 2026 setelah integrasi RTL datapath resmi Labiib.

## 1. Isi folder

| Path | Pemilik | Isi |
|---|---|---|
| `src/control/ctrl_fsm.sv` | Raenaldi | FSM 6 state + pencacah, hanya kontrol |
| `src/control/fc_layer.sv` | Raenaldi | ROM bobot FC 9→10 (`WF`, `BF` dari `src/cnn_params_pkg.sv`) |
| `src/control/argmax.sv` | Raenaldi | argmax berjalan atas 10 skor |
| `src/control/top.sv` | Raenaldi | core: register gambar, register fitur, mux operand MAC, bias conv `BC` |
| `fpga/fpga_top.sv` | Raenaldi | wrapper DE1-SoC untuk DESim |
| `fpga/fpga_top.sdc` | Raenaldi | clock 50 MHz untuk sintesis FPGA |
| `fpga/desim/` | Raenaldi | proyek DESim (tb.v dari FPGAcademy, MIT, diubah satu baris) |
| `fpga/tb_fpga_top_dev.sv` | Raenaldi | testbench pengembang untuk wrapper |
| `tb/tb_top_dev.sv` | Raenaldi | testbench pengembang untuk core |
| `tb/run_dev.sh` | Raenaldi | regresi: lint, dua testbench, sintesis Yosys |
| `tb/plot_waveform.py` | Raenaldi | gambar waveform laporan dari `tb/tb_top_dev.vcd` ke `docs/gambar/` |
| `docs/bahan_laporan_kontrol.md` | Raenaldi | bahan laporan Bab IV–VI bagian kontrol: diagram, tabel, waveform, hasil uji |
| `fpga/gen_demo.py` | Raenaldi | bangkitkan ROM demo (`fpga/gen/`) dari `tb/vectors/golden.txt` |
| `src/datapath/*.sv` | Labiib | RTL resmi `mac_int8`, `conv3x3`, `relu`, `maxpool2x2` (commit `f089af9`, 1 Desember 2026) |
| `tb/stub_kontrol/*.sv` | Raenaldi (stub uji) | stub lama untuk menguji kontrol sebelum datapath resmi ada. `run_dev.sh` dan proyek DESim memakainya hanya bila file di `src/datapath/` tidak ada. Tidak ikut LibreLane |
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
| | `bias` | out | `ACC_W` signed (default 24) |
| `argmax` | `clk`, `rst`, `en`, `clr` | in | 1 |
| | `score` | in | `ACC_W` signed (default 24) |
| | `idx` | in | 4 |
| | `best_idx` | out | 4 |

`top` memakai parameter `ACC_W` (default 24, keputusan beku bagian 3) dan meneruskannya ke `fc_layer`, `argmax`, `mac_int8`, dan `relu`. Untuk varian lain cukup mengubah `ACC_W` di `top`. Batas bawah untuk bobot sekarang 16 bit, karena skor FC butuh 16 bit.

Sejak 12 Desember 2026 tulis-balik (`feat_we`, `am_en`) memakai indeks grup sebelumnya. `top` menghitungnya sendiri: `j_prev = (j == 0) ? 8 : j - 1`. Port `ctrl_fsm` tidak berubah.

### 3.3 Modul milik Labiib (RTL resmi `src/datapath/`, port sesuai bagian 10)

| Modul | Port | Arah | Lebar | Perilaku |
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
| | `q` | out | 8 signed | min(127, max(0, acc) >>> SHIFT), kombinasional. Requant sebelum pool sama hasilnya dengan kontrak (pool lalu requant) karena monoton |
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

Versi 12 Desember 2026: MAC tidak pernah menganggur. Hasil satu grup 9 MAC ditulis-balik pada siklus `k=0` grup berikutnya. Pada siklus itu `acc` masih memegang jumlah lama, dan `mac_clr` baru menimpanya di tepi clock akhir siklus. State `CONV_WB`, `POOL_WB`, dan `FC_WB` dihapus. Satu state `DRAIN` ditambahkan untuk skor kelas 9.

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> IDLE: !start
    IDLE --> LOAD: start
    LOAD --> LOAD: piksel < 64
    LOAD --> CONV: piksel ke-64 diterima
    CONV --> CONV: belum output conv ke-36 tap 8
    CONV --> FC: p = 8, q = 3, k = 8
    FC --> FC: belum kelas 9 tap 8
    FC --> DRAIN: j = 9, i = 8
    DRAIN --> DONE
    DONE --> IDLE
```

| No | Dari | Ke | Syarat | Aksi pada state asal |
|---|---|---|---|---|
| 1 | IDLE | IDLE | `start=0` | pencacah di-nol-kan |
| 2 | IDLE | LOAD | `start=1` | |
| 3 | LOAD | LOAD | belum 64 piksel (termasuk `pix_valid=0`) | `img[pix_cnt] <= pix_in` bila `pix_valid` |
| 4 | LOAD | CONV | `pix_valid` dan `pix_cnt=63` | tulis piksel terakhir |
| 5 | CONV | CONV | bukan (p=8, q=3, k=8) | MAC piksel × bobot conv (`clr` saat k=0). Saat k=0 (kecuali grup pertama): hasil conv sebelumnya → ReLU → max-pool (`pool_clr` bila hasil itu q=0). Saat k=1 grup (p,0), p≥1: `feat[p-1] <= pool` |
| 6 | CONV | FC | p=8, q=3, k=8 | MAC tap terakhir output conv ke-36 |
| 7 | FC | FC | bukan (j=9, i=8) | MAC fitur × bobot FC (`init`=bias saat i=0). Grup 0: k=0 hasil conv (8,3) → max-pool, k=1 `feat[8] <= pool`. Grup j≥1, k=0: skor kelas j-1 → argmax (`clr` bila j-1=0) |
| 8 | FC | DRAIN | j=9, i=8 | MAC fitur terakhir kelas 9 |
| 9 | DRAIN | DONE | selalu | skor kelas 9 → argmax |
| 10 | DONE | IDLE | selalu | `done=1`, `digit <= best_idx` (terlihat di siklus berikutnya) |
| — | semua | IDLE | `rst=1` | semua register kontrol di-nol-kan |

`feat[8]` ditulis pada siklus k=1 grup FC 0, sebelum dibaca pada k=8 grup yang sama. Karena itu FC selalu memakai fitur yang baru.

## 5. Hasil pengujian (terukur, 1 Desember 2026, FSM versi lama 8 state, terhadap golden resmi commit 79dbef7)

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

### 5.1 Dengan RTL datapath resmi Labiib (`f089af9`)

Diuji 5 Desember 2026 (regresi) dan 12 Desember 2026 (demo GUI DESim).

| Pemeriksaan | Hasil |
|---|---|
| `bash tb/run_dev.sh` (baris "datapath dipakai" menunjuk `src/datapath/`) | SEMUA LOLOS: lint bersih, `tb_top_dev` PASS (203 vektor, 172/200 cocok label), `tb_fpga_top_dev` PASS 9/10, Yosys 2.688 sel tanpa latch |
| 4 testbench unit Deftrian terhadap `src/datapath/` (iverilog) | `tb_relu` 2015 vektor, `tb_maxpool2x2` 2014 jendela, `tb_mac_int8` 4001 siklus, `tb_conv3x3` 324 vektor: semua 0 salah, PASS |
| Questa: `fpga/desim/sim/run_compile.bat` | 0 error, 0 warning |
| Demo GUI DESim | gambar 6 → `HEX0`=6, `LEDR[1]` menyala ([gambar](gambar/desim_demo_gambar6.png)); gambar 8 → `HEX0`=1, `LEDR[1]` mati, sama dengan prediksi golden ([gambar](gambar/desim_demo_gambar8.png)) |

Hasil kontrol dengan datapath resmi sama dengan hasil memakai stub: bit-exact terhadap golden.

Angka Yosys di atas adalah sel generik, bukan sel PDK. `read_verilog` bawaan Yosys gagal membaca array `localparam` di `src/cnn_params_pkg.sv`, jadi regresi memakai `read_slang`; alur LibreLane perlu memakai frontend yang sama atau bentuk paket yang lain (Ardian dan Deftrian).

### 5.2 FSM tanpa siklus menganggur (12 Desember 2026)

| Pemeriksaan | Hasil |
|---|---|
| `bash tb/run_dev.sh` | SEMUA LOLOS: lint bersih, `tb_top_dev` PASS (203 vektor bit-exact, 172/200 cocok label), `tb_fpga_top_dev` PASS 9/10 |
| Latensi | 64 siklus muat + **416** siklus komputasi per gambar (414 MAC + 1 DRAIN + 1 DONE). Sebelumnya 470, berkurang 54 siklus (11,5%) |
| Cakupan FSM | 6/6 state, 10/10 transisi, plus reset di tengah inferensi, `start` saat sibuk, `pix_valid` berjeda |
| Uji mutasi | `am_clr` dirusak: FAIL (181 kesalahan). `pool_clr` dirusak: FAIL (2086 kesalahan) |
| Yosys `synth` generik | tanpa latch, 2.672 sel (sebelumnya 2.688), 664 flip-flop (sebelumnya 676) |
| Questa: `fpga/desim/sim/run_compile.bat` | 0 error, 0 warning |
| Waveform | [awal konvolusi](gambar/waveform_awal_conv.png), [akhir FC](gambar/waveform_akhir_fc.png), dibuat `python tb/plot_waveform.py` |

Demo GUI DESim sudah diulang dengan FSM baru pada 2026-12-23: gambar 6 terbaca 6, gambar 8 terbaca 1 (sama dengan prediksi model). Kompilasi Questa dan testbench wrapper juga lolos.

## 6. Belum dikerjakan atau belum diverifikasi

- Sintesis FPGA (resource, Fmax) dan LibreLane adalah bagian Ardian. Semua RTL resmi sudah di `main`, jadi LibreLane final bisa dijalankan.
- `ACC_W` tersambung ke semua modul (23 Desember 2026). `run_dev.sh` menguji 24 dan 18 bit: keduanya lint bersih dan bit-exact pada 203 vektor. Dengan 14 bit testbench mencetak FAIL, sesuai kebutuhan 16 bit skor FC. Ardian bisa menjalankan varian 18 bit dengan `ACC_W=18`.
- Sel Yosys generik 24 bit naik dari 2.672 ke 2.889 sejak `mac_int8` memakai `ACC_W'(prod)` (`af5961d`). Dengan `{{(ACC_W-16){prod[15]}}, prod}` jumlahnya kembali 2.672 dan `tb_mac_int8` tetap PASS. Usulan satu baris untuk Labiib; belum diterapkan.

## 7. Cara menjalankan

```bash
bash tb/run_dev.sh   # ROM demo + lint + dua testbench + Yosys
```

DESim:

1. Jalankan DESim lewat `DESim_run.bat` di folder instalasi DESim (berkas ini mengisi `DESimPath`, `DESimulator`, `QuestaArg` yang dipakai `run_sim.bat`; menjalankan `javaw` langsung membuat `vsim` gagal memuat `questa.vpi`).
2. Open Project: folder `fpga/desim` di dalam repo ini (bukan salinan lain). Compile Testbench, lalu Start Simulation.
3. Di GUI, kotak push button tercentang = tombol dilepas. Biarkan `KEY 0` tercentang (tanpa centang = reset).
4. Pilih gambar dengan `SW[3:0]`, lalu centang dan hapus centang `KEY 1` untuk menjalankan inferensi. Baca `HEX0` (hasil) dan `HEX2` (label).
