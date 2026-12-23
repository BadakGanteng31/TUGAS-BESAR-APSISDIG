# Bahan laporan bagian kontrol (Bab IV–VI)

Pemilik: Raenaldi (RTL designer, kontrol). Disusun 12 Desember 2026 dari RTL di `src/control/`, `fpga/`, dan hasil terukur di `docs/antarmuka_kontrol.md` bagian 5.2.

Nomor gambar dan tabel di sini sementara. Sesuaikan dengan penomoran laporan saat digabung. Diagram mermaid perlu dirender (mis. mermaid.live) lalu disimpan sebagai gambar untuk Word.

---

## Bab IV Perancangan Sistem (bagian kontrol)

### 4.x Arsitektur core

Core `top` memakai satu unit MAC INT8 serial (`mac_int8`) untuk konvolusi dan lapisan FC. `top` memuat register gambar 64×8 bit, register fitur 9×8 bit, mux operand MAC, dan register digit. `ctrl_fsm` hanya membangkitkan sinyal kontrol dan alamat; tidak ada data piksel atau bobot yang lewat modul ini. Dengan begitu datapath dan kontrol terpisah sesuai brief.

Konvolusi dihitung per jendela max-pool. Untuk tiap jendela p (0..8) dihitung 4 output conv (q = 0..3), masing-masing 9 tap (k = 0..8). Max-pool berjalan sebagai nilai maksimum berjalan, jadi tidak perlu buffer 6×6.

Gambar 4.1 Diagram blok core `top`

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
    POOL -- "feat[j_prev]" --> FEAT
    MAC -- skor --> AM[argmax<br/>idx = j_prev]
    AM -- best_idx --> DIG[register digit]
    FSM -- done --> DIG
```

### 4.x Antarmuka modul

Tabel 4.1 Antarmuka core `top`

| Port | Arah | Lebar | Keterangan |
|---|---|---|---|
| `clk` | in | 1 | clock |
| `rst` | in | 1 | reset sinkron, aktif tinggi |
| `pix_in` | in | 8 | piksel 0..16, urutan baris demi baris |
| `pix_valid` | in | 1 | piksel valid; boleh berjeda |
| `start` | in | 1 | mulai saat idle; diabaikan saat sibuk |
| `digit` | out | 4 | hasil 0..9; valid di siklus setelah `done`, bertahan sampai `done` berikutnya |
| `done` | out | 1 | pulsa satu siklus saat hasil siap |

Parameter: `ACC_W` (default 24), lebar akumulator, diteruskan ke `fc_layer`, `argmax`, `mac_int8`, dan `relu`.

Tabel 4.2 Antarmuka wrapper `fpga_top` (DE1-SoC, dijalankan di DESim)

| Port | Arah | Lebar | Fungsi |
|---|---|---|---|
| `CLOCK_50` | in | 1 | clock 50 MHz |
| `KEY` | in | 4 | aktif rendah. `KEY[0]` reset, `KEY[1]` jalankan inferensi |
| `SW` | in | 10 | `SW[3:0]` pilih gambar demo 0..9 |
| `HEX0` | out | 7 | digit hasil ('-' sebelum inferensi pertama) |
| `HEX2` | out | 7 | label benar gambar terpilih |
| `HEX1`, `HEX3`..`HEX5` | out | 7 | mati |
| `LEDR` | out | 10 | `[0]` hasil valid, `[1]` hasil = label, `[9]` sibuk |

Tabel 4.3 Antarmuka modul kontrol internal

| Modul | Port | Arah | Lebar | Fungsi |
|---|---|---|---|---|
| `ctrl_fsm` | `clk`, `rst`, `start`, `pix_valid` | in | 1 | |
| | `img_we`, `img_waddr` | out | 1, 6 | tulis piksel ke register gambar |
| | `oy`, `ox` | out | 3 | posisi output conv 0..5 |
| | `k` | out | 4 | tap conv 0..8, juga indeks fitur FC |
| | `j` | out | 4 | jendela pool 0..8, juga kelas FC 0..9 |
| | `sel_fc`, `mac_en`, `mac_clr` | out | 1 | kontrol MAC |
| | `pool_en`, `pool_clr`, `feat_we` | out | 1 | kontrol max-pool dan register fitur |
| | `am_en`, `am_clr`, `done` | out | 1 | kontrol argmax dan selesai |
| `fc_layer` | `j`, `i` | in | 4 | kelas dan indeks fitur |
| | `w` | out | 8 signed | bobot FC (ROM konstan) |
| | `bias` | out | `ACC_W` signed | bias FC |
| `argmax` | `clk`, `rst`, `en`, `clr` | in | 1 | |
| | `score` | in | `ACC_W` signed | skor kelas |
| | `idx` | in | 4 | indeks kelas |
| | `best_idx` | out | 4 | kelas dengan skor terbesar; seri memilih indeks terkecil |

### 4.x Penjadwalan MAC tanpa siklus menganggur

Seluruh inferensi adalah 46 grup MAC berturut-turut: 36 grup conv dan 10 grup FC, masing-masing 9 siklus. Hasil sebuah grup ditulis-balik pada siklus k=0 grup berikutnya. Pada siklus itu `acc` masih memegang jumlah lama. `mac_clr` baru menimpanya di tepi clock akhir siklus. Karena itu tulis-balik tidak butuh siklus tambahan, dan indeks yang ditulis-balik adalah indeks grup sebelumnya (`j_prev`).

Tabel 4.4 Jadwal tulis-balik

| Hasil | Ditulis ke | Kapan |
|---|---|---|
| output conv (p, q) | max-pool (`pool_clr` bila q=0) | k=0 grup berikutnya |
| jendela pool p | `feat[p]` | k=1 grup (p+1, 0); untuk p=8, k=1 grup FC 0 |
| skor kelas j | argmax (`am_clr` bila j=0) | k=0 grup FC j+1; untuk j=9, state DRAIN |

`feat[8]` ditulis pada k=1 grup FC 0 dan baru dibaca pada k=8 grup yang sama, jadi FC tidak pernah membaca fitur lama.

Tabel 4.5 Anggaran siklus per gambar (setelah 64 siklus muat)

| Bagian | Hitungan | Siklus |
|---|---|---|
| Konvolusi | 36 output × 9 MAC | 324 |
| FC | 10 kelas × 9 MAC | 90 |
| DRAIN | skor kelas 9 ke argmax | 1 |
| DONE | pulsa `done` | 1 |
| Total | | 416 |

Versi pertama memakai state tulis-balik terpisah dan butuh 470 siklus. Penjadwalan ini menghemat 54 siklus (11,5%) tanpa menambah MAC.

### 4.x FSM `ctrl_fsm`

FSM memakai `enum` dengan 6 state: IDLE, LOAD, CONV, FC, DRAIN, DONE. Pencacah `cnt_k`, `cnt_q`, dan `cnt_o` menyimpan posisi tap, posisi dalam jendela, dan jendela atau kelas.

Gambar 4.2 Diagram state `ctrl_fsm`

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

Tabel 4.6 Transisi state `ctrl_fsm`

| No | Dari | Ke | Syarat | Aksi pada state asal |
|---|---|---|---|---|
| 1 | IDLE | IDLE | `start=0` | pencacah di-nol-kan |
| 2 | IDLE | LOAD | `start=1` | |
| 3 | LOAD | LOAD | belum 64 piksel | `img[pix_cnt] <= pix_in` bila `pix_valid` |
| 4 | LOAD | CONV | `pix_valid` dan `pix_cnt=63` | tulis piksel terakhir |
| 5 | CONV | CONV | bukan (p=8, q=3, k=8) | MAC conv; tulis-balik hasil conv sebelumnya ke max-pool dan `feat` |
| 6 | CONV | FC | p=8, q=3, k=8 | MAC tap terakhir output conv ke-36 |
| 7 | FC | FC | bukan (j=9, i=8) | MAC FC; tulis-balik `feat[8]` dan skor kelas sebelumnya ke argmax |
| 8 | FC | DRAIN | j=9, i=8 | MAC fitur terakhir kelas 9 |
| 9 | DRAIN | DONE | selalu | skor kelas 9 ke argmax |
| 10 | DONE | IDLE | selalu | `done=1`, `digit <= best_idx` |
| — | semua | IDLE | `rst=1` | semua register kontrol di-nol-kan |

---

## Bab V Implementasi (bagian kontrol)

Tabel 5.1 Berkas RTL dan pendukung bagian kontrol

| Berkas | Isi |
|---|---|
| `src/control/ctrl_fsm.sv` | FSM 6 state + pencacah |
| `src/control/fc_layer.sv` | ROM bobot FC 9→10 dari `src/cnn_params_pkg.sv` |
| `src/control/argmax.sv` | argmax berjalan atas 10 skor |
| `src/control/top.sv` | core: register gambar dan fitur, mux operand, `j_prev`, register digit |
| `fpga/fpga_top.sv` | wrapper DE1-SoC: ROM 10 gambar demo, pengirim piksel, dekoder 7-segmen |
| `fpga/desim/` | proyek DESim (Questa) |
| `tb/tb_top_dev.sv`, `fpga/tb_fpga_top_dev.sv` | testbench self-checking core dan wrapper |
| `tb/run_dev.sh` | regresi: lint, dua testbench, sintesis Yosys |
| `tb/plot_waveform.py` | gambar waveform dari `tb/tb_top_dev.vcd` |

Aturan penulisan yang dipenuhi:

- Logika sekuensial di `always_ff` dengan `<=`, logika kombinasional di `always_comb` atau `assign` dengan `=`.
- Reset sinkron aktif tinggi di semua register kontrol.
- Tidak ada latch (dicek Yosys).
- Core tanpa PLL, pin, atau primitive vendor. Semua bagian khusus board ada di `fpga_top`.

---

## Bab VI Pengujian dan Analisis (bagian kontrol)

Alat: OSS CAD Suite 2026-11-30 (iverilog, Verilator 5.055, Yosys + slang), Questa Altera Starter FPGA Edition (Quartus Lite 25.1std), DESim, Python 3.13. Diukur 12 Desember 2026 dengan RTL datapath resmi Labiib.

Tabel 6.1 Hasil verifikasi bagian kontrol

| Pemeriksaan | Hasil |
|---|---|
| Lint Verilator `-Wall`, core dan wrapper | 0 warning |
| `tb_top_dev`, 203 vektor (200 gambar test + 3 kasus tepi) | PASS, 10 skor FC dan digit bit-exact dengan golden Python |
| Cakupan FSM | 6/6 state, 10/10 transisi |
| Skenario khusus | reset di tengah inferensi, `start` saat sibuk, `pix_valid` berjeda: PASS |
| Uji mutasi | `am_clr` dirusak: FAIL 181 kesalahan; `pool_clr` dirusak: FAIL 2086 kesalahan |
| Latensi | 64 siklus muat + 416 siklus komputasi per gambar |
| Akurasi pada vektor uji | 172/200 cocok label (86%) |
| `tb_fpga_top_dev`, 10 gambar demo | PASS, 9/10 benar (gambar digit 8 terbaca 1, sama dengan prediksi model) |
| Questa `run_compile.bat` | 0 error, 0 warning |
| Yosys `synth` generik | 2.889 sel, 664 flip-flop, tanpa latch (diukur 23 Desember 2026; lihat Tabel 6.3) |

Uji mutasi menunjukkan testbench benar-benar memeriksa jadwal tulis-balik. Bila satu sinyal clear digeser satu grup, testbench langsung mencetak FAIL.

Tabel 6.2 Perbandingan dua versi FSM (terukur)

| Besaran | Versi 1 (8 state) | Versi 2 (6 state) |
|---|---|---|
| Siklus komputasi per gambar | 470 | 416 |
| Siklus MAC menganggur | 55 | 1 (DRAIN) |
| Sel Yosys generik | 2.688 | 2.672 |
| Flip-flop | 676 | 664 |

Angka sel di Tabel 6.2 diukur dengan `mac_int8` sebelum `af5961d`, jadi kedua versi FSM dibandingkan pada datapath yang sama.

Tabel 6.3 Pengaruh lebar akumulator (Yosys `synth` generik, diukur 23 Desember 2026)

| `ACC_W` | Sel | Flip-flop | Uji 203 vektor |
|---|---|---|---|
| 24 | 2.889 | 664 | PASS |
| 18 | 2.676 | 652 | PASS |

Skor FC butuh 16 bit, jadi 18 bit masih bit-exact terhadap golden. Angka ini sel generik, bukan luas ASIC; luas dan daya diisi dari LibreLane.

Pada clock 50 MHz (clock DESim / DE1-SoC), 64 + 416 = 480 siklus setara 9,6 µs per gambar. Angka ini hitungan dari siklus, bukan Fmax terukur. Fmax FPGA dan ASIC diisi dari laporan Ardian.

Gambar 6.1 Waveform awal konvolusi: `docs/gambar/waveform_awal_conv.png`

Siklus 2: state berpindah LOAD → CONV. `mac_clr` tinggi setiap k=0. Mulai grup kedua, `pool_en` tinggi pada k=0 yang sama, artinya hasil grup sebelumnya masuk max-pool tanpa siklus tambahan. `pool_clr` tinggi saat hasil yang masuk adalah q=0. Di siklus 39 (k=1 grup jendela 1), `feat_we` menulis `feat[j_prev=0]`.

Gambar 6.2 Waveform akhir FC: `docs/gambar/waveform_akhir_fc.png`

`am_en` tinggi pada k=0 grup kelas 8 dan 9 (skor kelas 7 dan 8 masuk argmax), lalu di DRAIN untuk skor kelas 9. `done` menyala satu siklus, dan `digit` berubah di siklus berikutnya.

Gambar 6.3 dan 6.4 Demo DESim: `docs/gambar/desim_demo_gambar6.png` (HEX0 = 6, LEDR1 menyala) dan `docs/gambar/desim_demo_gambar8.png` (HEX0 = 1, sama dengan prediksi model). Tangkapan ini dari FSM versi 1. Hasil digit versi 2 sama karena bit-exact terhadap golden, tetapi tangkapan GUI belum diulang.

Gambar 6.5 sampai 6.8 adalah tangkapan GTKWave dari `tb/tb_top_dev.vcd` (clock simulasi 10 ns, FSM 6 state).

Gambar 6.5 Satu inferensi lengkap pada `top`: `docs/gambar/gtkwave_inferensi_lengkap.png`

LOAD menerima 64 piksel, lalu CONV berjalan 324 siklus dan FC 90 siklus. `mac_en` tinggi terus dari awal CONV sampai akhir FC. `feat_we` berdenyut 9 kali (9 fitur) dan `am_en` 10 kali (10 kelas). `done` naik di 4.955 ns, lalu `digit` menjadi 2 di 4.965 ns.

Gambar 6.6 Detail LOAD dan CONV: `docs/gambar/gtkwave_load_conv.png`

`cnt_q` berulang 0..3 untuk empat hasil konvolusi per jendela pool, dan `cnt_o` naik 0..8 untuk sembilan jendela.

Gambar 6.7 Uji reset di tengah inferensi: `docs/gambar/gtkwave_uji_reset.png`

`rst` aktif saat state CONV di sekitar 6,65 µs. FSM kembali ke IDLE, `acc`, `digit`, dan pencacah menjadi 0, lalu `start` berikutnya memulai inferensi dari awal.

Gambar 6.8 Seluruh rekaman waveform: `docs/gambar/gtkwave_seluruh_simulasi.png`

Rekaman memuat tiga gambar uji, termasuk reset di tengah inferensi dan `start` saat sibuk (sekitar 12,75 µs) yang diabaikan FSM.

Cara membangkitkan ulang:

```bash
bash tb/run_dev.sh          # regresi + tb/tb_top_dev.vcd
python tb/plot_waveform.py  # gambar 6.1 dan 6.2
```
