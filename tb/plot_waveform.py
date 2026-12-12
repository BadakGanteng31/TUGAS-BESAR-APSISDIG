"""Gambar waveform bagian kontrol dari tb/tb_top_dev.vcd (milik Raenaldi, bahan laporan).

Jalankan dari root repo setelah `bash tb/run_dev.sh`:
    python tb/plot_waveform.py
Hasil: docs/gambar/waveform_awal_conv.png dan docs/gambar/waveform_akhir_fc.png
"""
import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

VCD = "tb/tb_top_dev.vcd"
PERIODE = 10_000  # ps, clock 10 ns di tb_top_dev
NAMA_STATE = ["IDLE", "LOAD", "CONV", "FC", "DRAIN", "DONE"]

# (judul di gambar, jalur sinyal di VCD, jenis)
SINYAL = [
    ("state", "tb_top_dev.dut.u_ctrl.state", "state"),
    ("k", "tb_top_dev.dut.k", "bus"),
    ("j", "tb_top_dev.dut.j", "bus"),
    ("j_prev", "tb_top_dev.dut.j_prev", "bus"),
    ("mac_clr", "tb_top_dev.dut.mac_clr", "bit"),
    ("pool_en", "tb_top_dev.dut.pool_en", "bit"),
    ("pool_clr", "tb_top_dev.dut.pool_clr", "bit"),
    ("feat_we", "tb_top_dev.dut.feat_we", "bit"),
    ("am_en", "tb_top_dev.dut.am_en", "bit"),
    ("am_clr", "tb_top_dev.dut.am_clr", "bit"),
    ("done", "tb_top_dev.dut.done", "bit"),
    ("acc", "tb_top_dev.dut.acc", "signed"),
    ("digit", "tb_top_dev.dut.digit", "bus"),
]


def baca_vcd(path, dicari):
    """Kembalikan {jalur: [(waktu, nilai_int_atau_None), ...]} untuk jalur yang dicari."""
    lingkup, id_ke_jalur, lebar = [], {}, {}
    perubahan = {p: [] for p in dicari}
    t = 0
    with open(path) as f:
        for baris in f:
            kata = baris.split()
            if not kata:
                continue
            if kata[0] == "$scope":
                lingkup.append(kata[2])
            elif kata[0] == "$upscope":
                lingkup.pop()
            elif kata[0] == "$var":
                jalur = ".".join(lingkup + [kata[4]])
                if jalur in perubahan:
                    id_ke_jalur.setdefault(kata[3], []).append(jalur)
                    lebar[jalur] = int(kata[2])
            elif kata[0].startswith("#"):
                t = int(kata[0][1:])
            elif kata[0][0] in "01xz" and len(kata) == 1:
                for jalur in id_ke_jalur.get(kata[0][1:], []):
                    nilai = None if kata[0][0] in "xz" else int(kata[0][0])
                    perubahan[jalur].append((t, nilai))
            elif kata[0][0] == "b" and len(kata) == 2:
                for jalur in id_ke_jalur.get(kata[1], []):
                    bit = kata[0][1:]
                    nilai = None if any(c in "xz" for c in bit) else int(bit, 2)
                    # acc signed: VCD menulis bit tanpa nol di depan, jadi hanya lebar penuh yang negatif
                    if nilai is not None and lebar[jalur] > 4 and len(bit) == lebar[jalur] and bit[0] == "1":
                        nilai -= 1 << lebar[jalur]
                    perubahan[jalur].append((t, nilai))
    return perubahan


def nilai_saat(daftar, t):
    v = None
    for tw, nv in daftar:
        if tw > t:
            break
        v = nv
    return v


def gambar(data, t0, n_siklus, judul, keluaran):
    # sampel di tengah siklus (setelah tepi naik), satu nilai per siklus
    waktu = [t0 + i * PERIODE + PERIODE // 2 for i in range(n_siklus)]
    fig, axes = plt.subplots(len(SINYAL), 1, figsize=(max(12, 0.45 * n_siklus), 0.55 * len(SINYAL) + 1), sharex=True)
    for ax, (label, jalur, jenis) in zip(axes, SINYAL):
        nilai = [nilai_saat(data[jalur], t) for t in waktu]
        ax.set_yticks([])
        ax.set_ylabel(label, rotation=0, ha="right", va="center", fontsize=9)
        for s in ax.spines.values():
            s.set_visible(False)
        if jenis == "bit":
            xs, ys = [], []
            for i, v in enumerate(nilai):
                xs += [i, i + 1]
                ys += [v or 0, v or 0]
            ax.plot(xs, ys, color="tab:blue", lw=1.2)
            ax.set_ylim(-0.3, 1.3)
        else:
            mulai = 0
            for i in range(1, n_siklus + 1):
                if i == n_siklus or nilai[i] != nilai[mulai]:
                    ax.add_patch(plt.Rectangle((mulai, 0.1), i - mulai, 0.8, fill=False, ec="tab:green", lw=1))
                    v = nilai[mulai]
                    if v is None:
                        teks = "x"
                    elif jenis == "state":
                        teks = NAMA_STATE[v] if v < len(NAMA_STATE) else str(v)
                    else:
                        teks = str(v)
                    if i - mulai >= (1 if jenis != "signed" else 2):
                        ax.text((mulai + i) / 2, 0.5, teks, ha="center", va="center",
                                fontsize=6 if i - mulai == 1 else 7)
                    mulai = i
            ax.set_ylim(0, 1)
    axes[-1].set_xlim(0, n_siklus)
    axes[-1].set_xlabel("siklus clock (relatif)")
    fig.suptitle(judul, fontsize=11)
    fig.tight_layout()
    fig.savefig(keluaran, dpi=150)
    print("ditulis:", keluaran)


def main():
    data = baca_vcd(VCD, [j for _, j, _ in SINYAL])
    st = data["tb_top_dev.dut.u_ctrl.state"]
    t_conv = next(t for t, v in st if v == 2)    # gambar pertama masuk CONV
    t_drain = next(t for t, v in st if v == 4)   # gambar pertama masuk DRAIN
    gambar(data, t_conv - 2 * PERIODE, 42,
           "Awal konvolusi: hasil grup sebelumnya ditulis-balik pada k=0 grup berikutnya",
           "docs/gambar/waveform_awal_conv.png")
    gambar(data, t_drain - 22 * PERIODE, 26,
           "Akhir FC: skor kelas 8 dan 9 ke argmax, DRAIN, DONE, digit diperbarui",
           "docs/gambar/waveform_akhir_fc.png")


if __name__ == "__main__":
    main()
