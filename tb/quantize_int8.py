"""Quantize model float ke INT8 dan bangun model integer bit-exact (acuan hardware).

Aturan aritmetika (INI KONTRAK UNTUK RTL):
  1. Input   : piksel integer 0..16 apa adanya (unsigned, muat di INT8). Tidak ada skala.
  2. Conv    : acc_c = sum_{9 posisi} pix * wc_q  + bc_q          (wc_q INT8 signed, bc_q signed)
  3. ReLU    : r = max(acc_c, 0)
  4. Pool    : p = max dari 4 nilai r (blok 2x2)                  (pool dan requant bertukar urutan tanpa efek,
                                                                   karena keduanya monoton)
  5. Requant : a = min(p >> SHIFT, 127)   (geser kanan aritmetika, dibulatkan ke bawah, saturasi atas 127)
  6. FC      : acc_f[k] = sum_{9F nilai} a * wf_q[.,k] + bf_q[k]
  7. Argmax  : digit = indeks acc_f terbesar; bila seri, indeks TERKECIL menang.

Jalankan:  python tb/quantize_int8.py
Butuh tb/float_weights_F*.npz (dihasilkan oleh train_float.py).
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import train_float as tf  # noqa: E402

HERE = Path(__file__).parent


def quantize(params, xtr_int):
    """params: (wc(9,F), bc(F), wf(9F,10), bf(10)) float, input float = piksel/16."""
    wc, bc, wf, bf = params
    s_w = np.abs(wc).max() / 127.0
    s_f = np.abs(wf).max() / 127.0
    wc_q = np.clip(np.round(wc / s_w), -127, 127).astype(np.int64)
    # real_conv = acc_c * (s_w/16)  ->  bias di domain acc: b * 16 / s_w
    bc_q = np.round(bc * 16.0 / s_w).astype(np.int64)
    # cari SHIFT dari data latih agar aktivasi (setelah ReLU) muat <= 127
    acc = conv_acc(xtr_int, wc_q, bc_q)
    peak = int(np.maximum(acc, 0).max())
    shift = 0
    while (peak >> shift) > 127:
        shift += 1
    s_a = (s_w / 16.0) * (2 ** shift)       # nilai real per 1 satuan aktivasi
    wf_q = np.clip(np.round(wf / s_f), -127, 127).astype(np.int64)
    bf_q = np.round(bf / (s_a * s_f)).astype(np.int64)
    return dict(wc_q=wc_q, bc_q=bc_q, wf_q=wf_q, bf_q=bf_q, shift=shift,
                s_w=s_w, s_f=s_f, s_a=s_a, conv_peak=peak)


def conv_acc(x_int, wc_q, bc_q):
    """x_int:(N,8,8) integer -> acc (N,6,6,F) int64."""
    n = x_int.shape[0]
    cols = np.empty((n, 6, 6, 9), dtype=np.int64)          # integer murni (im2col float tidak dipakai di sini)
    for i in range(6):
        for j in range(6):
            cols[:, i, j, :] = x_int[:, i:i + 3, j:j + 3].reshape(n, 9)
    return cols @ wc_q + bc_q


def infer_batch(x_int, q):
    """Vektorisasi model integer. Mengembalikan dict nilai antara + acc_f."""
    n = x_int.shape[0]
    f = q["wc_q"].shape[1]
    acc_c = conv_acc(x_int, q["wc_q"], q["bc_q"])               # (N,6,6,F)
    relu = np.maximum(acc_c, 0)
    pooled = relu.reshape(n, 3, 2, 3, 2, f).max(axis=(2, 4))    # (N,3,3,F)
    a = np.minimum(pooled >> q["shift"], 127)                   # requant
    flat = a.reshape(n, -1)
    acc_f = flat @ q["wf_q"] + q["bf_q"]                        # (N,10)
    return dict(acc_c=acc_c, pooled=pooled, a=a, acc_f=acc_f, digit=acc_f.argmax(axis=1))


def infer_one(img_int, q):
    """Model skalar, urutan operasinya SAMA seperti FSM hardware. Dipakai untuk golden vector."""
    wc_q, bc_q, wf_q, bf_q, shift = q["wc_q"], q["bc_q"], q["wf_q"], q["bf_q"], q["shift"]
    f = wc_q.shape[1]
    img = [[int(v) for v in row] for row in img_int]
    pooled = [[[0] * f for _ in range(3)] for _ in range(3)]
    conv_out = [[[0] * f for _ in range(6)] for _ in range(6)]
    for ch in range(f):
        for pi in range(3):
            for pj in range(3):
                best = 0                                        # ReLU: nilai awal 0 sama dengan max(.,0)
                for di in range(2):
                    for dj in range(2):
                        i, j = 2 * pi + di, 2 * pj + dj
                        acc = int(bc_q[ch])
                        for ki in range(3):
                            for kj in range(3):
                                acc += img[i + ki][j + kj] * int(wc_q[3 * ki + kj, ch])
                        conv_out[i][j][ch] = acc
                        best = max(best, acc)
                pooled[pi][pj][ch] = best
    flat = [min(pooled[pi][pj][ch] >> shift, 127)
            for pi in range(3) for pj in range(3) for ch in range(f)]
    acc_f = []
    for k in range(10):
        acc = int(bf_q[k])
        for idx, v in enumerate(flat):
            acc += v * int(wf_q[idx, k])
        acc_f.append(acc)
    digit = max(range(10), key=lambda k: (acc_f[k], -k))        # seri: indeks terkecil menang
    return dict(conv_out=conv_out, pooled=pooled, a=flat, acc_f=acc_f, digit=digit)


def bits_signed(v):
    v = int(v)
    b = 1
    while not (-(1 << (b - 1)) <= v < (1 << (b - 1))):
        b += 1
    return b


def main():
    xtr_f, xte_f, ytr, yte = tf.load_data()
    xtr_i = np.round(xtr_f * 16).astype(np.int64)               # kembali ke piksel integer 0..16
    xte_i = np.round(xte_f * 16).astype(np.int64)
    sizes = [int(a) for a in sys.argv[1:]] or [1, 2, 3, 4]
    for f in sizes:
        path = HERE / f"float_weights_F{f}.npz"
        if not path.exists():
            print(f"F={f}: {path.name} belum ada, jalankan train_float.py dulu")
            continue
        w = np.load(path)
        params = (w["wc"], w["bc"], w["wf"], w["bf"])
        q = quantize(params, xtr_i)
        # akurasi float (acuan) vs INT8
        cols_te = tf.im2col(xte_f)
        pred_float = tf.forward(cols_te, *params)[0].argmax(1)
        out = infer_batch(xte_i, q)
        acc_float = (pred_float == yte).mean()
        acc_int = (out["digit"] == yte).mean()
        agree = (out["digit"] == pred_float).mean()
        # cek model skalar == vektor pada 50 gambar pertama
        for k in range(50):
            s = infer_one(xte_i[k], q)
            assert s["acc_f"] == [int(v) for v in out["acc_f"][k]], "model skalar != vektor"
            assert s["digit"] == int(out["digit"][k])
        # rentang akumulator pada seluruh data uji + latih
        all_i = np.concatenate([xtr_i, xte_i])
        all_out = infer_batch(all_i, q)
        peak_conv = int(np.abs(all_out["acc_c"]).max())
        peak_fc = int(np.abs(all_out["acc_f"]).max())
        sat = float((all_out["pooled"] >> q["shift"] > 127).mean()) * 100
        print(f"F={f}: float {acc_float*100:5.1f}%  INT8 {acc_int*100:5.1f}%  "
              f"prediksi sama dg float {agree*100:5.1f}%  SHIFT={q['shift']}")
        print(f"      rentang: |acc conv| maks {peak_conv} ({bits_signed(peak_conv)} bit signed), "
              f"|acc FC| maks {peak_fc} ({bits_signed(peak_fc)} bit signed), "
              f"aktivasi tersaturasi {sat:.2f}%")
        print(f"      bobot: wc_q [{q['wc_q'].min()},{q['wc_q'].max()}], wf_q [{q['wf_q'].min()},{q['wf_q'].max()}], "
              f"bc_q {q['bc_q'].tolist()}, bf_q [{q['bf_q'].min()},{q['bf_q'].max()}]")
        np.savez(HERE / f"int8_params_F{f}.npz", **{k: v for k, v in q.items()})
    print("model skalar (urutan hardware) == model vektor: OK untuk 50 gambar per F")


if __name__ == "__main__":
    main()
