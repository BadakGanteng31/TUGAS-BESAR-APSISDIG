"""Buat vektor uji unit (golden) untuk modul datapath: relu, maxpool2x2, mac_int8, conv3x3.

Jalankan dari root repo:  python tb/gen_unit_vectors.py
Keluaran (tb/vectors/):
    relu.txt      acc expected_q                         (desimal bertanda)
    maxpool.txt   a b c d expected                       (urutan: a lebih dulu, d terakhir)
    mac.txt       rst en clr init a b expected_acc       (expected sesudah tepi clock)
    conv3x3.txt   oy ox k expected_pix_addr expected_w

Aturan golden (acuan: docs/tubes-context.md bagian 7 dan 10; tb/quantize_int8.py):
    relu       q = min(127, max(0, acc) >> SHIFT)        (requant sebelum max-pool; setara karena monoton)
    maxpool    dout = max dari 4 masukan berurutan; masukan pertama memakai clr=1
    mac_int8   rst: acc=0. en&clr: acc=init+a*b. en&!clr: acc=acc+a*b. en=0: tahan. Lebar 24 bit bertanda.
    conv3x3    pix_addr = (oy+ky)*8 + (ox+kx), k = ky*3+kx; w = WC[0][k]
SHIFT, NUM_FILTERS dibaca dari src/cnn_params_pkg.sv; bobot dari tb/int8_params_F{F}.npz.
"""
import random
import re
from pathlib import Path

import numpy as np

HERE = Path(__file__).parent
ROOT = HERE.parent
OUT = HERE / "vectors"
ACC_W = 24
LO, HI = -(1 << (ACC_W - 1)), (1 << (ACC_W - 1)) - 1
random.seed(0)


def read_pkg():
    txt = (ROOT / "src" / "cnn_params_pkg.sv").read_text()
    f = int(re.search(r"NUM_FILTERS\s*=\s*(\d+)", txt).group(1))
    sh = int(re.search(r"SHIFT\s*=\s*(\d+)", txt).group(1))
    return f, sh


def wrap24(x):
    x &= (1 << ACC_W) - 1
    return x - (1 << ACC_W) if x & (1 << (ACC_W - 1)) else x


def rand_acc():
    r = random.random()
    if r < 0.4:
        return random.randint(-(1 << 13), (1 << 13) - 1)  # rentang realistis (terukur sekitar 14 bit)
    if r < 0.8:
        return random.randint(LO, HI)
    return random.choice([0, 1, -1, 63, 64, 8127, 8128, 8191, 8192, 100000, LO, LO + 1, HI, HI - 1])


def rand_i8():
    return random.choice([-128, -127, -1, 0, 1, 127]) if random.random() < 0.3 else random.randint(-128, 127)


def gen_relu(shift):
    vals = [0, 1, -1, 63, 64, 65, 127 * 64 - 1, 127 * 64, 127 * 64 + 63, 128 * 64, 129 * 64, LO, LO + 1, HI, HI - 1]
    vals += [rand_acc() for _ in range(2000)]
    with open(OUT / "relu.txt", "w") as f:
        f.write("# acc expected_q\n")
        for x in vals:
            f.write(f"{x} {min(127, max(0, x) >> shift)}\n")
    return len(vals)


def gen_maxpool():
    rows = [(0, 0, 0, 0), (5, 5, 5, 5), (-1, -2, -3, -4), (-128, -128, -128, -128), (127, 127, 127, 127), (-128, 127, -128, 127)]
    for pos in range(4):
        t = [1, 2, 3, 4]
        t[pos] = 100
        rows.append(tuple(t))
        t = [-100, -50, -75, -60]
        t[pos] = -1
        rows.append(tuple(t))
    rows += [tuple(rand_i8() for _ in range(4)) for _ in range(2000)]
    with open(OUT / "maxpool.txt", "w") as f:
        f.write("# a b c d expected   (a diberi clr=1; b,c,d clr=0)\n")
        for r in rows:
            f.write(" ".join(str(v) for v in r) + f" {max(r)}\n")
    return len(rows)


def gen_mac():
    acc = 0
    lines = [(1, 0, 0, 0, 0, 0, 0)]  # reset awal
    for _ in range(4000):
        rst = 1 if random.random() < 0.02 else 0
        en = 1 if random.random() < 0.85 else 0
        clr = 1 if random.random() < 0.2 else 0
        init = random.choice([0, LO, HI]) if random.random() < 0.2 else random.randint(LO, HI)
        a, b = rand_i8(), rand_i8()
        if rst:
            acc = 0
        elif en:
            acc = wrap24((init if clr else acc) + a * b)
        lines.append((rst, en, clr, init, a, b, acc))
    with open(OUT / "mac.txt", "w") as f:
        f.write("# rst en clr init a b expected_acc\n")
        for ln in lines:
            f.write(" ".join(str(v) for v in ln) + "\n")
    return len(lines)


def gen_conv(wc):
    n = 0
    with open(OUT / "conv3x3.txt", "w") as f:
        f.write("# oy ox k expected_pix_addr expected_w\n")
        for oy in range(6):
            for ox in range(6):
                for k in range(9):
                    ky, kx = divmod(k, 3)
                    f.write(f"{oy} {ox} {k} {(oy + ky) * 8 + (ox + kx)} {int(wc[k][0])}\n")
                    n += 1
    return n


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    nf, shift = read_pkg()
    wc = np.load(HERE / f"int8_params_F{nf}.npz")["wc_q"]
    print(f"SHIFT={shift} NUM_FILTERS={nf}")
    print(f"relu.txt {gen_relu(shift)} vektor, maxpool.txt {gen_maxpool()}, mac.txt {gen_mac()}, conv3x3.txt {gen_conv(wc)}")


if __name__ == "__main__":
    main()
