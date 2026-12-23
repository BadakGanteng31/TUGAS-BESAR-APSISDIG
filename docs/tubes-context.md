# KONTEKS PROYEK: Tugas Besar ASD (Aplikasi Sistem Digital, ACK3DAB3, Telkom University)

> Untuk Claude: dokumen ini adalah sumber kebenaran bersama tim. Baca semuanya sebelum membantu. Pengguna adalah salah satu dari 4 anggota tim. Balas dalam Bahasa Indonesia. Jangan mengubah keputusan di bagian "Keputusan yang sudah dibekukan" tanpa memberi tahu pengguna agar ia mengabari tim. Bila sesuatu belum ada di dokumen ini, tulis sebagai asumsi dan tandai, jangan mengarang.

## 1. Gambaran singkat
- Judul: **Perancangan Akselerator CNN INT8 Mini untuk Klasifikasi Digit Tulisan Tangan 8×8 (Dataset UCI Optical Recognition of Handwritten Digits): Dari RTL hingga GDSII dengan LibreLane**
- Topik no. 8 dari brief dosen: AI Accelerator & CNN.
- Tim: 4 orang (brief membolehkan 3–4; 4 orang sudah disetujui dosen). Peran berotasi setelah testbench PASS.
- Yang dibuat: desain tingkat skematik dan simulasi. Tidak ada fabrikasi chip atau alat fisik. Demo FPGA lewat emulator **DESim**. Alur ASIC sampai GDS dengan **LibreLane**.
- Tenggat kelompok kami: **minggu 14**. Presentasi dan laporan dijadwalkan W14–16. Asumsi sekarang: W12 (30 Nov 2026).
- Dosen juga meminta presentasi singkat 3–4 slide: spesifikasi sistem, rencana pengerjaan, pembagian tugas (sudah dibuat).

## 2. Sistem yang dirancang
Satu core RTL portabel yang mengklasifikasikan gambar digit 8×8 menjadi digit 0–9 dengan aritmetika INT8.

Alur data:
`gambar 8×8 (64 piksel) → conv 3×3 (6×6 = 36 output, 9 MAC per output) → ReLU → max-pool 2×2 (9 nilai) → FC 9→10 (90 MAC) → argmax → digit 0–9`

- Dataset: UCI Optical Recognition of Handwritten Digits. Salinan di scikit-learn (`load_digits`): 1.797 sampel, 10 kelas, nilai piksel 0–16.
- Bobot: konstan di dalam RTL (tanpa SRAM), hasil training di Python lalu di-quantize ke INT8.
- Satu MAC serial dipakai bergantian. Akumulator 24 bit. Register gambar 64×8 bit (sekitar 512 flip-flop).
- 414 siklus MAC per gambar (324 untuk conv + 90 untuk FC). Dengan tulis-balik dan DONE, komputasi 470 siklus per gambar, ditambah 64 siklus memuat piksel (dicek oleh `tb/tb_top_dev.sv` milik Raenaldi; PASS pada run Deftrian, 1 Des 2026).
- Antarmuka top-level (usulan awal): `clk`, `rst`, `pix_in[7:0]`, `pix_valid`, `start`, `digit[3:0]`, `done`.

Tingkatan cakupan:
- **MVP**: MAC INT8 serial, conv 3×3, ReLU, max-pool, FSM.
- **Target**: MVP + FC 9→10 + argmax. Hanya ikut bila MVP sudah lolos testbench saat desain dibekukan.
- **Stretch**: lebih banyak filter atau array sistolik 4×4. Hanya bila waktu tersisa.

## 3. Keputusan yang sudah dibekukan
- Judul seperti di atas (sudah memuat nama dataset sesuai komentar dosen).
- Memakai INT8 dengan akumulator 24 bit, satu MAC serial, bobot konstan tanpa SRAM.
- Demo FPGA lewat emulator DESim (board fisik tidak dipakai).
- Core bebas kode vendor; semua kode vendor (PLL, pin, primitive) hanya di wrapper FPGA.
- Jadwal mengikuti dua checkpoint dosen (bagian 5).
- **MVP memakai F=1 filter.** RTL ditulis dengan parameter `NUM_FILTERS`; naik ke F=2 (sekitar 94%) hanya bila MVP sudah lolos testbench dan waktu tersisa. (Disetujui tim, 2026-12-01.)
- **Akumulator tetap 24 bit untuk W12**, ditulis sebagai parameter `ACC_W`. Setelah GDS bersih, Ardian menjalankan LibreLane sekali lagi dengan lebar lebih kecil (misalnya 18 bit) sebagai bahan analisis luas dan daya di laporan. (Disetujui tim, 2026-12-01.)
- FC + argmax dikerjakan lebih awal, tidak menunggu "kalau sempat", karena hanya 90 siklus MAC tambahan di MAC yang sama dan baru dengan itu sistem mengeluarkan digit. (Disetujui tim, 2026-12-01.)
- **Arsitektur dan port modul seperti bagian 10** (versi 2, mengikuti `docs/antarmuka_kontrol.md` milik Raenaldi): satu `mac_int8` dipakai bergantian oleh conv dan FC; `conv3x3` adalah generator alamat + ROM bobot; `relu` sudah termasuk requant (8 bit keluar); `maxpool2x2` berjalan (4 masukan berurutan); reset sinkron aktif tinggi. (Disetujui tim, dilaporkan Deftrian, 2026-12-01.)

## 4. Aturan dari brief dosen
**RTL dan verifikasi**
- SystemVerilog: `always_ff` dan `always_comb`, `=` dan `<=` dipakai benar, tanpa latch yang tidak disengaja.
- FSM memakai enum minimal 4 state; datapath dan control dipisah.
- Lint Verilator harus bersih.
- Testbench self-checking (cetak PASS atau FAIL), mencakup setiap state dan transisi FSM; simpan waveform `.vcd`.
- Golden model dalam Python atau C menghasilkan vektor uji.
- Tidak ada PLL, pin mapping, atau primitive vendor di core; wrapper boleh mendeteksi vendor lewat generate/if.

**LibreLane (ASIC)**
- Target: GDS dengan DRC 0, LVS clean, timing met. Dibuka di KLayout. Disarankan lewat Nix.
- Analisis log yang diminta:
  - Yosys: jumlah sel per jenis, flip-flop, luas sel.
  - OpenSTA: WNS/TNS, critical path, clock maksimum.
  - OpenROAD: ukuran die dan core, utilization, density, daya (internal, switching, leakage).
  - Routing dan signoff: panjang kabel, DRC, LVS, antenna.
- Bandingkan dengan laporan resource dan Fmax FPGA (tabel FPGA vs ASIC).
- Nilai tambah opsional: perbandingan dua PDK, pipelining dan timing closure, design for testability.

**Laporan**
- Bahasa Indonesia, minimal 30 halaman di luar lampiran, 7 bab: I Pendahuluan, II Landasan Teori, III Spesifikasi, IV Perancangan Sistem, V Implementasi, VI Pengujian dan Analisis, VII Kesimpulan dan Saran.
- Times New Roman 12 pt, spasi 1,5, margin 4-3-3-3 cm (kiri-atas-kanan-bawah), nomor halaman bawah tengah, kode HDL Courier New 10 pt.
- Semua gambar dan tabel bernomor dan dirujuk di teks.
- Wajib: block diagram, state diagram + tabel transisi, tabel antarmuka modul (port, arah, lebar; core dan wrapper terpisah), waveform testbench, laporan FPGA, gambar GDS di KLayout dengan ringkasan DRC dan LVS, tabel analisis LibreLane, tabel FPGA vs ASIC.

**Repo tim (dipegang Deftrian)**: https://github.com/BadakGanteng31/TUGAS-BESAR-APSISDIG . Versi induk dokumen ini ada di `docs/tubes-context.md` di repo itu.

**Struktur repo (satu per tim)**: `src/` (RTL, W11–12), `tb/` (testbench, golden model, `.vcd`, W12), `fpga/` (wrapper, constraint, demo, W12), `librelane/` (config + runs, W13), `docs/` (laporan, slide, analisis, W14–16).

**Penilaian** (proyek ini 40% dari nilai akhir): Spesifikasi dan RTL 20% · Functional verification 15% · FPGA testing 15% · LibreLane dan analisis log 25% · FPGA vs ASIC 10% · Demonstrasi dan presentasi 15%.

## 5. Jadwal (dua checkpoint dosen menentukan)
| Minggu | Checkpoint / fokus |
|---|---|
| W12 | **Demo FPGA jalan di DESim.** Model Python + golden vector; RTL MVP + testbench PASS + lint bersih; wrapper FPGA; setup LibreLane + contoh `pwm_core` |
| W13 | **GDS bersih (DRC 0, LVS clean).** LibreLane final pada desain beku. Desain dibekukan di tengah W13: yang sudah lolos testbench saat itu yang masuk. FC + argmax hanya bila sudah lolos. Mulai analisis log |
| W14 | **Tenggat.** Analisis log dan tabel FPGA vs ASIC selesai; laporan 30+ halaman, slide, latihan demo |

Prinsip: jalankan LibreLane dengan MVP sedini mungkin karena iterasi DRC, LVS, dan timing paling sulit diprediksi.

## 6. Pembagian peran
| Anggota | Peran | Tanggung jawab |
|---|---|---|
| Labiib | RTL designer (datapath) | MAC INT8, conv 3×3, ReLU, max-pool |
| Raenaldi | RTL designer (kontrol) | FSM, FC, argmax, top, wrapper FPGA dan demo DESim |
| Deftrian Wicaksana | Verification engineer | Model Python, quantization, golden vector, testbench, lint Verilator |
| Ardian | Physical designer | Sintesis FPGA, LibreLane, KLayout, analisis log |

> Tandai peranmu saat memulai percakapan: **Peran saya: [ ... ]**. Nama panjang anggota selain Deftrian belum dicatat.

## 7. Kontrak aritmetika dan data
Status: ditetapkan oleh verification engineer (Deftrian) dari model Python yang sudah dijalankan dan diukur (repo, commit `5a357a3`). Jumlah filter (F=1) dan lebar akumulator (24 bit, parameter) sudah disetujui tim (bagian 3). Port per modul: bagian 10 (disetujui Labiib dan Raenaldi, 2026-12-01).

**Aturan aritmetika** (acuan: `tb/quantize_int8.py`; RTL harus bit-exact dengannya):
1. Input: piksel integer 0–16 apa adanya (tanpa skala).
2. Conv: `acc_c = Σ(9 posisi) piksel × WC[ch][ky*3+kx] + BC[ch]`. Bobot INT8 signed, bias di domain akumulator.
3. ReLU: `max(acc_c, 0)`.
4. Max-pool 2×2: maksimum dari 4 nilai (blok tanpa overlap, 6×6 menjadi 3×3).
5. Requantize: `a = min(p >> SHIFT, 127)`; geser kanan aritmetika (dibulatkan ke bawah), saturasi atas 127. `SHIFT = 6` untuk semua F yang dicoba. Di RTL, requant dilakukan di modul `relu` sebelum max-pool; hasilnya sama dengan urutan kontrak karena fungsinya monoton tidak turun.
6. FC: `acc_f[k] = Σ a[idx] × WF[idx][k] + BF[k]`.
7. Argmax: indeks `acc_f` terbesar; bila seri, indeks **terkecil** menang.

**Urutan indeks**: piksel `idx = baris*8 + kolom`; masukan FC `idx = (pi*3 + pj)*F + ch` (posisi pool baris/kolom dulu, lalu kanal).

**Hasil terukur** (test set 450 gambar, split tetap seed 0; satu seed, jadi selisih ±1% adalah noise):
| F | Akurasi float | Akurasi INT8 | MAC conv + FC per gambar |
|---|---|---|---|
| 1 | 84,4% | 85,1% | 324 + 90 |
| 2 | 94,0% | 93,6% | 648 + 180 |
| 3 | 97,6% | 97,8% | 972 + 270 |
| 4 | 96,7% | 96,9% | 1.296 + 360 |

Rentang akumulator terukur pada seluruh 1.797 gambar: conv maksimum 14 bit signed, FC maksimum 16 bit signed; tidak ada aktivasi yang tersaturasi. Akumulator 24 bit yang dibekukan sangat longgar (opsi: kecilkan, keputusan tim).

**Berkas yang dihasilkan** (jangan diedit tangan; buat ulang dengan `python tb/export_vectors.py F`):
- `src/cnn_params_pkg.sv`: bobot, bias, `SHIFT`, `NUM_FILTERS`. Saat ini dihasilkan untuk F=1.
- `tb/vectors/golden.txt`: 203 vektor (200 gambar test + 3 kasus tepi). Satu baris per vektor: `id label digit_hw px0..px63 acc0..acc9`, semua desimal dipisah spasi. `acc0..acc9` adalah skor FC yang harus sama persis dengan keluaran RTL. `label = -1` berarti kasus tepi tanpa label asli.
- `tb/vectors/golden_debug.txt`: aktivasi setelah requant dan nilai pool sebelum requant per vektor, untuk melacak tahap yang meleset.

**Reset dan port**: reset sinkron aktif tinggi (`rst`). Port per modul dan protokol `top`: lihat **bagian 10** (disetujui Labiib dan Raenaldi, dilaporkan Deftrian, 2026-12-01).

## 8. Aturan kerja agar dua Claude tetap selaras
1. Dokumen ini adalah acuan. Bila Claude menemukan keputusan baru, ia menuliskannya sebagai satu baris usulan di bagian 9 dan pengguna membawanya ke tim. Jangan menganggap keputusan itu sah sebelum tim setuju.
2. Jangan mengubah nama modul, nama port, lebar bit, atau format file yang sudah dibekukan tanpa mengabari semua anggota.
3. Satu pemilik per modul. Claude hanya menulis kode untuk modul milik penggunanya; untuk modul orang lain, beri saran atau ulas saja.
4. Jangan menyatakan hasil (siklus, akurasi, WNS, luas, daya) sebelum benar-benar diukur dari simulasi atau log. Angka di dokumen ini yang bertanda "perkiraan" belum terukur.
5. Setiap perubahan yang berdampak ke orang lain dicatat di bagian 9 dengan tanggal dan nama.

## 9. Catatan perubahan dan pertanyaan terbuka
**Pertanyaan terbuka**
- "Sedikit perubahan untuk kelompok 4 anggota" yang disebut dosen belum diketahui isinya (belum dikonfirmasi).
- PDK yang dipakai (Sky130, GF180MCU, atau IHP SG13G2): belum dipilih.
- Batas ukuran die dan jumlah sel untuk LibreLane dari dosen: belum diketahui (perlu ditanyakan ke dosen).
- Apakah FC + argmax (Target) muat dalam jadwal: tergantung MVP lolos testbench.
- `read_verilog` bawaan Yosys gagal membaca array `localparam` di `src/cnn_params_pkg.sv`; regresi Raenaldi memakai frontend `slang`. Alur LibreLane perlu frontend yang sama atau bentuk paket lain (Ardian dan Deftrian).
- Rancangan hanya mendukung F=1 (bias conv `BC[0]`). Perlu dibuka lagi bila memakai F=2 (Raenaldi dan Labiib).
- Berkas contoh `pwm_core` dari dosen belum ada di repo; sumbernya belum diketahui (Deftrian cek PDF brief atau grup kelas, untuk Ardian).

**Catatan perubahan** (tambah di bawah, format: tanggal · nama · perubahan)
- 2026-11-30 · Deftrian · dokumen dibuat dari docs tim dan brief PDF dosen.
- 2026-11-30 · Deftrian · nama anggota diisi: Labiib (datapath), Raenaldi (kontrol), Ardian (physical designer).
- 2026-11-30 · Deftrian · repo tim dibuat (masih kosong): link di bagian 4.
- 2026-11-30 · Deftrian · model Python, quantization INT8, bobot, dan golden vector di-push (commit 5a357a3). Bagian 7 diganti dengan kontrak aritmetika hasil model; akurasi INT8 sudah terukur.
- 2026-11-30 · Deftrian · menyetujui usulan: MVP F=1 dengan parameter `NUM_FILTERS`, akumulator 24 bit sebagai parameter `ACC_W`, FC + argmax dikerjakan lebih awal. Menunggu konfirmasi anggota lain.
- 2026-12-01 · Deftrian · tim menyetujui tiga keputusan di bagian 3 (F=1, `ACC_W` 24 bit parameter, FC + argmax lebih awal); label "menunggu konfirmasi" dihapus. Dilaporkan oleh Deftrian; belum ada catatan tertulis per anggota.
- 2026-12-01 · Deftrian · menambah bagian 10 (usulan port dan arsitektur modul). Belum beku; menunggu Labiib dan Raenaldi.
- 2026-12-01 · Deftrian · Labiib dan Raenaldi menyetujui bagian 10 (arsitektur, port, protokol `top`); bagian itu dianggap beku. Dilaporkan oleh Deftrian; belum ada catatan tertulis per anggota.
- 2026-12-01 · Deftrian · branch `rae-task` (RTL kontrol Raenaldi, commit b96caa7) memuat antarmuka yang berbeda dari bagian 10 versi 1. Tim memutuskan mengikuti rancangan Raenaldi; bagian 10 ditulis ulang (versi 2). `requant` sebagai modul tersendiri dihapus (jadi bagian `relu`); `top` tanpa keluaran `score`. Dilaporkan oleh Deftrian. Deftrian menjalankan `tb_top_dev` di Verilator: PASS, 203 vektor, 172/200 sesuai label.
- 2026-12-01 · Raenaldi · proyek DESim dikompilasi dengan Questa Altera Starter 2025.2 (Quartus Lite 25.1std): 0 error. `tb_fpga_top_dev` di Questa: PASS, 9/10 gambar demo benar. `bash tb/run_dev.sh` pada `main` 550bc19: PASS.
- 2026-12-05 · Raenaldi · integrasi RTL datapath resmi Labiib (`f089af9`, branch `rae-task`): `bash tb/run_dev.sh` SEMUA LOLOS (lint bersih, `tb_top_dev` PASS 203 vektor, `tb_fpga_top_dev` PASS 9/10, Yosys tanpa latch); 4 testbench unit Deftrian terhadap `src/datapath/` (iverilog): semua PASS, 0 salah; Questa `run_compile.bat`: 0 error. Tabel status testbench bagian 10 perlu diperbarui Deftrian.
- 2026-12-12 · Raenaldi · demo GUI DESim dengan datapath resmi berhasil: gambar 6 terbaca 6, gambar 8 terbaca 1 (sama dengan golden). Screenshot di `docs/gambar/`. DESim harus dijalankan lewat `DESim_run.bat`; detail di `docs/antarmuka_kontrol.md` bagian 7.
- 2026-12-12 · Raenaldi · `ACC_W` (default 24) menjadi parameter di `top`, `argmax`, `fc_layer`; port dan perilaku tidak berubah. Labiib: `mac_int8` dan `relu` perlu parameter `ACC_W` yang sama sebelum Ardian menjalankan varian 18 bit.
- 2026-12-12 · Raenaldi · USULAN (perlu persetujuan tim): `ctrl_fsm` jadi 6 state (IDLE, LOAD, CONV, FC, DRAIN, DONE); tulis-balik digabung ke siklus k=0/k=1 grup MAC berikutnya, `top` memakai `j_prev` untuk indeks `feat` dan `argmax`. Port semua modul tidak berubah; baris `ctrl_fsm` di bagian 10 masih menyebut 8 state. Terukur: latensi 470 → 416 siklus, regresi SEMUA LOLOS bit-exact, Yosys 2.672 sel / 664 FF. Syarat lama tetap: `mac_int8` 1 siklus registered, `relu` kombinasional, `maxpool2x2` registered. Bahan laporan: `docs/bahan_laporan_kontrol.md`.
- 2026-12-23 · Raenaldi · `top` meneruskan `ACC_W` ke `mac_int8` dan `relu`, jadi varian 18 bit bisa dijalankan Ardian. `run_dev.sh` menguji 24 dan 18 bit: SEMUA LOLOS. Sel Yosys generik 2.889 (24 bit) dan 2.676 (18 bit). USULAN untuk Labiib: di `mac_int8`, ganti `ACC_W'(prod)` dengan `{{(ACC_W-16){prod[15]}}, prod}`; sel 24 bit turun ke 2.672 dan `tb_mac_int8` tetap PASS.
- 2026-12-23 · Raenaldi · branch `rae-task` digabung ke `main` lalu dihapus; semua RTL kontrol dan datapath resmi ada di `main`. LibreLane final dan sintesis FPGA (Ardian) tidak lagi menunggu RTL. FSM 6 state ikut masuk; keberatan tim disampaikan ke Raenaldi.

## 10. Arsitektur dan port modul (versi 2, DISETUJUI 2026-12-01)
Sumber: `docs/antarmuka_kontrol.md` (Raenaldi, branch `rae-task` lalu `main`), diselaraskan dengan kontrak aritmetika bagian 7. Menggantikan versi 1 yang ditulis Deftrian (lihat catatan perubahan). Disetujui tim (dilaporkan Deftrian). Perubahan setelah ini dikabarkan ke semua anggota (bagian 8, poin 2) dan dicatat di bagian 9. Diagram blok, diagram state, tabel transisi, dan wrapper FPGA ada di `docs/antarmuka_kontrol.md`.

**Prinsip.** Satu `mac_int8` (keputusan beku bagian 3) dipakai bergantian oleh conv dan FC; `top` memuat register gambar (64×8), register fitur (9×8), mux operand, dan bias conv. Konvolusi dihitung per jendela pool, sehingga max-pool berjalan tanpa buffer 6×6. Semua modul sekuensial memakai `clk` dan `rst` (sinkron, aktif tinggi). Lebar akumulator 24 bit tetap di RTL kontrol; `NUM_FILTERS`, `SHIFT` dari `cnn_params_pkg`.

| Modul | Pemilik | Jenis | Port (arah, lebar) | Fungsi |
|---|---|---|---|---|
| `top` | Raenaldi | sekuensial | `clk` in, `rst` in, `pix_in` in [7:0], `pix_valid` in, `start` in, `digit` out [3:0], `done` out | Core. Muat 64 piksel (boleh berjeda), `start`, inferensi. `done` pulsa 1 siklus; `digit` valid di siklus **setelah** `done` dan bertahan sampai `done` berikutnya. `start` saat sibuk diabaikan. |
| `ctrl_fsm` | Raenaldi | sekuensial | `clk`,`rst`,`start`,`pix_valid` in; `img_we` out; `img_waddr` out [5:0]; `oy`,`ox` out [2:0]; `k`,`j` out [3:0]; `sel_fc`,`mac_en`,`mac_clr`,`pool_en`,`pool_clr`,`feat_we`,`am_en`,`am_clr`,`done` out | FSM 6 state: IDLE, LOAD, CONV, FC, DRAIN, DONE (isi `main` sejak 2026-12-23, menunggu persetujuan tim; versi 2 semula 8 state, port tidak berubah) |
| `fc_layer` | Raenaldi | kombinasional | `j`,`i` in [3:0]; `w` out signed[7:0]; `bias` out signed[23:0] | ROM `WF[i][j]`, `BF[j]` dari `cnn_params_pkg` |
| `argmax` | Raenaldi | sekuensial | `clk`,`rst`,`en`,`clr` in; `score` in signed[23:0]; `idx` in [3:0]; `best_idx` out [3:0] | argmax berjalan atas 10 skor; seri: indeks terkecil menang |
| `mac_int8` | Labiib | sekuensial | `clk`,`rst`,`en`,`clr` in; `init` in signed[23:0]; `a`,`b` in signed[7:0]; `acc` out signed[23:0] | `rst`: `acc<=0`. `en&clr`: `acc<=init+a*b`. `en&!clr`: `acc<=acc+a*b`. `en=0`: tahan. `acc` registered. |
| `conv3x3` | Labiib | kombinasional | `oy`,`ox` in [2:0] (0..5); `k` in [3:0] (0..8); `pix_addr` out [5:0]; `w` out signed[7:0] | `pix_addr=(oy+ky)*8+(ox+kx)`, `k=ky*3+kx`; `w=WC[0][k]` (F=1) |
| `relu` | Labiib | kombinasional | `acc` in signed[23:0]; `q` out signed[7:0] | `q=min(127, max(0,acc)>>>SHIFT)` (ReLU + requant) |
| `maxpool2x2` | Labiib | sekuensial | `clk`,`rst`,`en`,`clr` in; `din` in signed[7:0]; `dout` out signed[7:0] | `rst`: `dout<=0`. `en&clr`: `dout<=din`. `en&!clr`: `dout<=max(dout,din)`. `en=0`: tahan. |

Stub datapath buatan Raenaldi di `tb/stub_kontrol/` mendefinisikan perilaku di atas dan lolos `tb_top_dev`. Labiib menulis RTL resmi di `src/datapath/<modul>.sv` dengan nama modul dan port identik; setelah itu `bash tb/run_unit.sh` memakai berkas resmi itu otomatis.

**Pemetaan testbench** (tanggung jawab Deftrian):
| Modul | Testbench | Status (1 Des 2026) |
|---|---|---|
| `top` + kontrol | `tb/tb_top_dev.sv` (Raenaldi): 203 vektor `golden.txt` bit-exact, cakupan 6/6 state dan 10/10 transisi, reset di tengah, `start` saat sibuk, `pix_valid` berjeda | PASS dengan stub datapath, dijalankan Deftrian di Verilator. Testbench `top` resmi menyusul (diadaptasi dari ini). |
| `relu` | `tb/tb_relu.sv`, 2015 vektor dari Python | ditulis, belum dijalankan |
| `maxpool2x2` | `tb/tb_maxpool2x2.sv`: 2014 jendela, plus reset dan tahan saat `en=0` | ditulis, belum dijalankan |
| `mac_int8` | `tb/tb_mac_int8.sv`: 4001 siklus acak (`rst`, `en`, `clr`, 24 bit wrap) | ditulis, belum dijalankan |
| `conv3x3` | `tb/tb_conv3x3.sv`: 324 kombinasi (oy, ox, k) | ditulis, belum dijalankan |
| `fc_layer`, `argmax` | tercakup `tb_top_dev`; testbench unit belum | direncanakan |

Catatan: testbench `relu` dan `maxpool2x2` versi 1 (24 bit masuk-keluar, kombinasional) sudah digantikan; folder `tb/ref/` tidak dipakai lagi.
