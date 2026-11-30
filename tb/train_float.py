"""Latih CNN mini (float) untuk digit 8x8 dan ukur akurasinya.

Arsitektur (sama dengan hardware, dengan jumlah filter F yang bisa diatur):
    gambar 8x8 -> conv 3x3 (F filter, tanpa padding) -> ReLU -> max-pool 2x2 -> FC (9F -> 10) -> argmax

Hanya butuh numpy dan scikit-learn.
Jalankan:   python tb/train_float.py
Hasil bobot disimpan ke tb/float_weights_F{F}.npz
"""
import sys
from pathlib import Path

import numpy as np
from sklearn.datasets import load_digits
from sklearn.model_selection import train_test_split

SEED = 0
EPOCHS = 400
LR = 0.01


def load_data():
    d = load_digits()
    x = d.images.astype(np.float64) / 16.0  # piksel 0..16 -> 0..1
    y = d.target
    # split tetap supaya angka bisa dibandingkan antar anggota tim
    return train_test_split(x, y, test_size=0.25, random_state=SEED, stratify=y)


def im2col(x):
    """x: (N,8,8) -> (N,6,6,9) patch 3x3 untuk setiap posisi conv."""
    n = x.shape[0]
    cols = np.empty((n, 6, 6, 9))
    for i in range(6):
        for j in range(6):
            cols[:, i, j, :] = x[:, i:i + 3, j:j + 3].reshape(n, 9)
    return cols


def forward(cols, wc, bc, wf, bf):
    """cols:(N,6,6,9) wc:(9,F) bc:(F,) wf:(9F,10) bf:(10,)"""
    n = cols.shape[0]
    f = wc.shape[1]
    conv = cols @ wc + bc                       # (N,6,6,F)
    act = np.maximum(conv, 0.0)                 # ReLU
    blocks = act.reshape(n, 3, 2, 3, 2, f)      # pool 2x2
    pooled = blocks.max(axis=(2, 4))            # (N,3,3,F)
    flat = pooled.reshape(n, -1)                # (N,9F)
    logits = flat @ wf + bf
    cache = (cols, conv, act, blocks, pooled, flat)
    return logits, cache


def softmax_ce(logits, y):
    z = logits - logits.max(axis=1, keepdims=True)
    p = np.exp(z)
    p /= p.sum(axis=1, keepdims=True)
    loss = -np.log(p[np.arange(len(y)), y] + 1e-12).mean()
    return loss, p


def backward(p, y, cache, wc, wf):
    cols, conv, act, blocks, pooled, flat = cache
    n = cols.shape[0]
    f = wc.shape[1]
    dlog = p.copy()
    dlog[np.arange(n), y] -= 1.0
    dlog /= n
    dwf = flat.T @ dlog
    dbf = dlog.sum(axis=0)
    dflat = dlog @ wf.T
    dpooled = dflat.reshape(n, 3, 3, f)
    # gradien max-pool: hanya ke elemen maksimum di tiap blok 2x2
    mask = (blocks == pooled[:, :, None, :, None, :])
    mask = mask / np.maximum(mask.sum(axis=(2, 4), keepdims=True), 1)  # bagi rata bila seri
    dblocks = mask * dpooled[:, :, None, :, None, :]
    dact = dblocks.reshape(n, 6, 6, f)
    dconv = dact * (conv > 0)
    dwc = np.einsum("nijk,nijf->kf", cols, dconv)
    dbc = dconv.sum(axis=(0, 1, 2))
    return dwc, dbc, dwf, dbf


def train(f, xtr, ytr, xte, yte, verbose=False):
    rng = np.random.default_rng(SEED)
    wc = rng.normal(0, 0.3, (9, f))
    bc = np.zeros(f)
    wf = rng.normal(0, 0.3, (9 * f, 10))
    bf = np.zeros(10)
    params = [wc, bc, wf, bf]
    m = [np.zeros_like(p) for p in params]
    v = [np.zeros_like(p) for p in params]
    cols_tr, cols_te = im2col(xtr), im2col(xte)
    b1, b2, eps = 0.9, 0.999, 1e-8
    for t in range(1, EPOCHS + 1):
        logits, cache = forward(cols_tr, *params)
        loss, p = softmax_ce(logits, ytr)
        grads = backward(p, ytr, cache, params[0], params[2])
        for k, (par, g) in enumerate(zip(params, grads)):
            m[k] = b1 * m[k] + (1 - b1) * g
            v[k] = b2 * v[k] + (1 - b2) * g * g
            mh = m[k] / (1 - b1 ** t)
            vh = v[k] / (1 - b2 ** t)
            par -= LR * mh / (np.sqrt(vh) + eps)
        if verbose and t % 100 == 0:
            print(f"  epoch {t:4d}  loss {loss:.4f}")
    acc_tr = (forward(cols_tr, *params)[0].argmax(1) == ytr).mean()
    acc_te = (forward(cols_te, *params)[0].argmax(1) == yte).mean()
    return params, acc_tr, acc_te


def main():
    xtr, xte, ytr, yte = load_data()
    print(f"train={len(xtr)} test={len(xte)} (seed={SEED})")
    sizes = [int(a) for a in sys.argv[1:]] or [1, 2, 3, 4]
    out = Path(__file__).parent
    for f in sizes:
        params, acc_tr, acc_te = train(f, xtr, ytr, xte, yte, verbose=(len(sizes) == 1))
        n_fc = 9 * f * 10
        print(f"F={f}: akurasi train {acc_tr*100:5.1f}%  test {acc_te*100:5.1f}%  "
              f"(MAC conv/gambar={36*9*f}, MAC FC={n_fc})")
        np.savez(out / f"float_weights_F{f}.npz", wc=params[0], bc=params[1], wf=params[2], bf=params[3])


if __name__ == "__main__":
    main()
