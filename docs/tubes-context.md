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
- Perkiraan sekitar 414 siklus MAC per gambar (324 untuk conv + 90 untuk FC). Ini perkiraan dari arsitektur, belum diukur.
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
- **Arsitektur dan port modul seperti bagian 10**: satu `mac_int8` dimiliki `top`; `conv3x3` dan `fc_layer` adalah unit pemilih operand kombinasional; `requant` modul tersendiri milik Labiib; reset sinkron aktif tinggi. (Disetujui Labiib dan Raenaldi, dilaporkan Deftrian, 2026-12-01.)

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
5. Requantize: `a = min(p >> SHIFT, 127)`; geser kanan aritmetika (dibulatkan ke bawah), saturasi atas 127. `SHIFT = 6` untuk semua F yang dicoba.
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

**Catatan perubahan** (tambah di bawah, format: tanggal · nama · perubahan)
- 2026-11-30 · Deftrian · dokumen dibuat dari docs tim dan brief PDF dosen.
- 2026-11-30 · Deftrian · nama anggota diisi: Labiib (datapath), Raenaldi (kontrol), Ardian (physical designer).
- 2026-11-30 · Deftrian · repo tim dibuat (masih kosong): link di bagian 4.
- 2026-11-30 · Deftrian · model Python, quantization INT8, bobot, dan golden vector di-push (commit 5a357a3). Bagian 7 diganti dengan kontrak aritmetika hasil model; akurasi INT8 sudah terukur.
- 2026-11-30 · Deftrian · menyetujui usulan: MVP F=1 dengan parameter `NUM_FILTERS`, akumulator 24 bit sebagai parameter `ACC_W`, FC + argmax dikerjakan lebih awal. Menunggu konfirmasi anggota lain.
- 2026-12-01 · Deftrian · tim menyetujui tiga keputusan di bagian 3 (F=1, `ACC_W` 24 bit parameter, FC + argmax lebih awal); label "menunggu konfirmasi" dihapus. Dilaporkan oleh Deftrian; belum ada catatan tertulis per anggota.
- 2026-12-01 · Deftrian · menambah bagian 10 (usulan port dan arsitektur modul). Belum beku; menunggu Labiib dan Raenaldi.
- 2026-12-01 · Deftrian · Labiib dan Raenaldi menyetujui bagian 10 (arsitektur, port, protokol `top`); bagian itu dianggap beku. Dilaporkan oleh Deftrian; belum ada catatan tertulis per anggota.

## 10. Arsitektur dan port modul (DISETUJUI 2026-12-01)
Dibuat oleh verification engineer supaya RTL dan testbench memakai antarmuka yang sama. Disetujui Labiib dan Raenaldi (dilaporkan Deftrian). Perubahan setelah ini dikabarkan ke semua anggota (bagian 8, poin 2) dan dicatat di bagian 9, terutama ke Deftrian agar testbench disesuaikan.

**Prinsip.** Hanya ada satu `mac_int8` (keputusan beku bagian 3), jadi modul `conv3x3` dan `fc_layer` **tidak memiliki MAC sendiri**. Keduanya adalah unit pemilih operand kombinasional: diberi indeks, mengeluarkan piksel atau aktivasi, bobot, dan bias yang sesuai. FSM di `top` menghitung langkah dan mengirim operand ke satu MAC lewat mux. Semua modul memakai `clk` dan `rst` (sinkron, aktif tinggi) bila sekuensial. Parameter `ACC_W = 24`; `NUM_FILTERS`, `FC_IN`, `SHIFT` diambil dari `cnn_params_pkg`. Larik memakai unpacked array di port SystemVerilog.

**Lebar indeks kanal**: `CH_W = (NUM_FILTERS > 1) ? $clog2(NUM_FILTERS) : 1` (agar tidak berlebar nol saat F=1).

| Modul | Pemilik | Jenis | Port (arah, lebar) | Fungsi |
|---|---|---|---|---|
| `mac_int8` | Labiib | sekuensial | `clk` in, `rst` in, `init` in, `bias` in signed[ACC_W-1:0], `en` in, `a` in signed[7:0], `b` in signed[7:0], `acc` out signed[ACC_W-1:0] | `init`: `acc <= bias`. `en`: `acc <= acc + a*b`. Bila keduanya aktif, `init` menang. `rst`: `acc <= 0`. `acc` adalah keluaran register, nilainya berlaku 1 siklus setelah `init` atau `en`. |
| `conv3x3` | Labiib | kombinasional | `img` in [7:0] x 64, `ch` in [CH_W-1:0], `row` in [2:0] (0..5), `col` in [2:0] (0..5), `k` in [3:0] (0..8), `pix` out signed[7:0], `wgt` out signed[7:0], `bias` out signed[ACC_W-1:0] | `pix = img[(row + k/3)*8 + col + k%3]`, `wgt = WC[ch][k]`, `bias = BC[ch]`. Piksel 0..16 muat di signed 8 bit. |
| `relu` | Labiib | kombinasional | `din` in signed[ACC_W-1:0], `dout` out signed[ACC_W-1:0] | `max(din, 0)`. Sudah punya testbench PASS. |
| `maxpool2x2` | Labiib | kombinasional | `a`,`b`,`c`,`d` in signed[ACC_W-1:0], `y` out signed[ACC_W-1:0] | maksimum 4 nilai (bertanda). Sudah punya testbench PASS. |
| `requant` | Labiib | kombinasional | `p` in signed[ACC_W-1:0] (masukan >= 0), `a` out signed[7:0] | `a = min(p >>> SHIFT, 127)`. Keluaran 0..127. |
| `fc_layer` | Raenaldi | kombinasional | `act` in signed[7:0] x FC_IN, `cls` in [3:0] (0..9), `idx` in [IDX_W-1:0] (0..FC_IN-1), `a` out signed[7:0], `w` out signed[7:0], `bias` out signed[ACC_W-1:0] | `a = act[idx]`, `w = WF[idx][cls]`, `bias = BF[cls]`. `IDX_W = $clog2(FC_IN)` (minimal 1). |
| `argmax` | Raenaldi | kombinasional | `score` in signed[ACC_W-1:0] x 10, `digit` out [3:0] | indeks skor terbesar; bila seri, indeks terkecil menang. |
| `top` | Raenaldi | sekuensial | `clk` in, `rst` in, `pix_in` in [7:0], `pix_valid` in, `start` in, `digit` out [3:0], `done` out, `score` out signed[ACC_W-1:0] x 10 | Lihat protokol di bawah. `score` untuk verifikasi (boleh dibiarkan tidak terhubung di wrapper FPGA). |

**Protokol `top`** (disetujui):
1. Setelah `rst`, tulis 64 piksel dengan `pix_valid = 1`, satu piksel per siklus, urutan `idx = baris*8 + kolom` (0 sampai 63).
2. Satu siklus pulsa `start` setelah piksel ke-64.
3. FSM mengerjakan, untuk tiap posisi pool `(pi, pj)` dan kanal `ch`, empat posisi conv `(2pi+dy, 2pj+dx)`: `init` MAC dengan bias, 9 langkah `en` memakai `conv3x3`, `relu`, simpan empat hasil, `maxpool2x2`, `requant`, simpan ke memori aktivasi pada `idx = (pi*3 + pj)*F + ch`. Lalu FC: untuk tiap kelas 0..9, `init` dengan `BF`, `FC_IN` langkah `en` memakai `fc_layer`, simpan skor. Terakhir `argmax`.
4. `done` berupa pulsa 1 siklus saat `digit` dan `score` valid; keduanya tertahan sampai `start` berikutnya.
5. Batas waktu untuk testbench: `done` harus muncul dalam 1000 siklus setelah `start` (perkiraan 414 siklus MAC untuk F=1 ditambah overhead; angka terukur menyusul).

**Pemetaan testbench** (tanggung jawab Deftrian):
| Modul | Testbench | Status |
|---|---|---|
| `relu`, `maxpool2x2` | `tb/tb_relu.sv`, `tb/tb_maxpool2x2.sv` | PASS (placeholder), push commit 79dbef7 |
| `requant` | vektor acak + tepi (0, 63, 64, 8128, 8191, 100000) | direncanakan |
| `conv3x3` | semua posisi, kanal, dan `k` dibandingkan dengan Python; jumlah 9 operand + bias harus sama dengan akumulator conv dari model Python (vektor khusus dibuat Deftrian; `golden.txt` hanya memuat skor FC) | direncanakan |
| `mac_int8` | deret `init`/`en` acak dibandingkan dengan model Python; tes prioritas `init` dan `rst` | direncanakan |
| `fc_layer`, `argmax` | operand dibandingkan dengan Python; tes seri untuk `argmax` | direncanakan |
| `top` | 203 vektor `tb/vectors/golden.txt`: `score` harus sama persis dengan `acc0..acc9`, `digit` dengan `digit_hw`; cakupan state dan transisi FSM | direncanakan |

