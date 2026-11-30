"""Buat vektor uji unit (golden) untuk relu dan maxpool2x2.

Jalankan dari root repo:  python tb/gen_unit_vectors.py
Keluaran:
    tb/vectors/relu.txt      baris: din expected      (desimal bertanda)
    tb/vectors/maxpool.txt   baris: a b c d expected  (desimal bertanda)

Aturan golden (sama dengan kontrak di docs/tubes-context.md bagian 7):
    relu(x)        = max(x, 0)
    maxpool(a..d)  = max(a, b, c, d)    (perbandingan bertanda)
Lebar akumulator ACC_W = 24 bit bertanda -> rentang [-2^23, 2^23-1].
"""
import random
from pathlib import Path

ACC_W = 24
LO, HI = -(1 << (ACC_W - 1)), (1 << (ACC_W - 1)) - 1
OUT = Path(__file__).parent / "vectors"
N_RAND = 2000
random.seed(0)


def relu(x):
    return x if x > 0 else 0


def rand_val():
    r = random.random()
    if r < 0.4:   # rentang realistis hasil conv/pool (terukur sekitar 14 bit)
        return random.randint(-(1 << 13), (1 << 13) - 1)
    if r < 0.8:   # penuh 24 bit
        return random.randint(LO, HI)
    return random.choice([0, 1, -1, 2, -2, 127, 128, -128, -129, LO, HI, LO + 1, HI - 1])


def main():
    OUT.mkdir(parents=True, exist_ok=True)

    # relu: kasus tepi dulu, lalu acak
    edge = [0, 1, -1, 2, -2, 127, 128, -128, -129, 255, 256, LO, LO + 1, HI, HI - 1]
    vals = edge + [rand_val() for _ in range(N_RAND)]
    with open(OUT / "relu.txt", "w") as f:
        f.write("# din expected\n")
        for x in vals:
            f.write(f"{x} {relu(x)}\n")

    # maxpool: tepi (semua sama, semua negatif, maksimum di tiap posisi, LO/HI), lalu acak
    rows = [(0, 0, 0, 0), (5, 5, 5, 5), (-1, -2, -3, -4), (LO, LO, LO, LO), (HI, HI, HI, HI), (LO, HI, LO, HI)]
    for pos in range(4):
        t = [1, 2, 3, 4]
        t[pos] = 100
        rows.append(tuple(t))
        t = [-100, -50, -75, -60]
        t[pos] = -1
        rows.append(tuple(t))
    rows += [tuple(rand_val() for _ in range(4)) for _ in range(N_RAND)]
    with open(OUT / "maxpool.txt", "w") as f:
        f.write("# a b c d expected\n")
        for r in rows:
            f.write(" ".join(str(v) for v in r) + f" {max(r)}\n")

    print(f"relu.txt: {len(vals)} vektor, maxpool.txt: {len(rows)} vektor -> {OUT}")


if __name__ == "__main__":
    main()
