"""Ekspor parameter INT8 ke SystemVerilog dan golden vector untuk testbench.

Jalankan (dari folder root repo):
    python tb/export_vectors.py          # F=1 (MVP)
    python tb/export_vectors.py 2        # F=2

Keluaran:
    src/cnn_params_pkg.sv            package bobot, bias, SHIFT (dipakai RTL)
    tb/vectors/golden.txt            vektor uji untuk testbench ($fscanf), satu gambar per baris
    tb/vectors/golden_debug.txt      nilai antara per gambar untuk debug per tahap

Urutan indeks (KONTRAK):
    WC[ch][ky*3+kx]            bobot conv, ch = indeks filter
    BC[ch]                     bias conv (domain akumulator)
    flat idx = (pi*3+pj)*F+ch  urutan masukan FC: posisi pool (baris, kolom) dulu, lalu kanal
    WF[idx][k]                 bobot FC, k = kelas 0..9
    BF[k]                      bias FC
    pix idx = baris*8+kolom    urutan piksel gambar
"""
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).parent
ROOT = HERE.parent
sys.path.insert(0, str(HERE))
import quantize_int8 as qi  # noqa: E402
import train_float as tf  # noqa: E402

N_VECTORS = 200  # dari test set, ditambah beberapa kasus tepi


def load_q(f):
    d = np.load(HERE / f"int8_params_F{f}.npz")
    q = {k: d[k] for k in d.files}
    q["shift"] = int(q["shift"])
    return q


def sv_array_1d(vals):
    return "'{" + ", ".join(str(int(v)) for v in vals) + "}"


def write_pkg(q, f, path):
    wc, bc, wf, bf = q["wc_q"], q["bc_q"], q["wf_q"], q["bf_q"]
    lines = [
        "// File ini DIHASILKAN oleh tb/export_vectors.py. Jangan diedit tangan.",
        f"// Model: {f} filter conv 3x3, INT8. Lihat tb/quantize_int8.py untuk aturan aritmetika.",
        "package cnn_params_pkg;",
        f"  localparam int NUM_FILTERS = {f};",
        f"  localparam int FC_IN       = {9 * f};  // 3x3 posisi pool x NUM_FILTERS",
        f"  localparam int SHIFT       = {q['shift']};  // requantize: geser kanan, lalu saturasi atas di 127",
        "",
        "  // Bobot conv: WC[ch][ky*3+kx]",
        "  localparam logic signed [7:0] WC [NUM_FILTERS][9] = '{",
    ]
    lines += ["    " + sv_array_1d(wc[:, ch]) + ("," if ch < f - 1 else "") for ch in range(f)]
    lines += [
        "  };",
        "",
        "  // Bias conv (domain akumulator)",
        "  localparam logic signed [23:0] BC [NUM_FILTERS] = " + sv_array_1d(bc) + ";",
        "",
        "  // Bobot FC: WF[idx][kelas], idx = (pi*3+pj)*NUM_FILTERS+ch",
        "  localparam logic signed [7:0] WF [FC_IN][10] = '{",
    ]
    lines += ["    " + sv_array_1d(wf[i]) + ("," if i < 9 * f - 1 else "") for i in range(9 * f)]
    lines += [
        "  };",
        "",
        "  // Bias FC",
        "  localparam logic signed [23:0] BF [10] = " + sv_array_1d(bf) + ";",
        "endpackage",
        "",
    ]
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text("\n".join(lines), encoding="utf-8")


def main():
    f = int(sys.argv[1]) if len(sys.argv) > 1 else 1
    if not (HERE / f"int8_params_F{f}.npz").exists():
        sys.exit(f"int8_params_F{f}.npz belum ada: jalankan train_float.py lalu quantize_int8.py dulu")
    q = load_q(f)
    _, xte_f, _, yte = tf.load_data()
    xte_i = np.round(xte_f * 16).astype(np.int64)

    imgs = [xte_i[i] for i in range(N_VECTORS)]
    labels = [int(yte[i]) for i in range(N_VECTORS)]
    # kasus tepi: semua nol, semua 16 (maksimum), papan catur
    imgs += [np.zeros((8, 8), np.int64), np.full((8, 8), 16, np.int64),
             (np.indices((8, 8)).sum(axis=0) % 2 * 16).astype(np.int64)]
    labels += [-1, -1, -1]  # -1 = tidak ada label asli

    batch = qi.infer_batch(np.stack(imgs), q)
    out_dir = HERE / "vectors"
    out_dir.mkdir(exist_ok=True)
    with open(out_dir / "golden.txt", "w", encoding="utf-8") as g, \
            open(out_dir / "golden_debug.txt", "w", encoding="utf-8") as d:
        g.write("# id label digit_hw px0..px63 acc0..acc9   (semua desimal, dipisah spasi)\n")
        d.write("# id  a[0..9F-1] (aktivasi setelah requant, urutan idx FC)  pooled[0..9F-1] (sebelum requant)\n")
        for n, img in enumerate(imgs):
            s = qi.infer_one(img, q)
            assert s["acc_f"] == [int(v) for v in batch["acc_f"][n]], f"model skalar != vektor (id {n})"
            assert s["digit"] == int(batch["digit"][n])
            px = " ".join(str(int(v)) for v in img.reshape(-1))
            acc = " ".join(str(v) for v in s["acc_f"])
            g.write(f"{n} {labels[n]} {s['digit']} {px} {acc}\n")
            pooled_flat = [s["pooled"][pi][pj][ch] for pi in range(3) for pj in range(3) for ch in range(f)]
            d.write(f"{n} " + " ".join(str(v) for v in s["a"]) + " | " + " ".join(str(v) for v in pooled_flat) + "\n")

    write_pkg(q, f, ROOT / "src" / "cnn_params_pkg.sv")
    ok = sum(1 for n in range(N_VECTORS) if int(batch["digit"][n]) == labels[n])
    print(f"F={f}: {len(imgs)} vektor ditulis ({N_VECTORS} dari test set + 3 kasus tepi)")
    print(f"  akurasi INT8 pada {N_VECTORS} vektor test: {ok}/{N_VECTORS} = {ok / N_VECTORS * 100:.1f}%")
    print("  tulis: src/cnn_params_pkg.sv, tb/vectors/golden.txt, tb/vectors/golden_debug.txt")


if __name__ == "__main__":
    main()
