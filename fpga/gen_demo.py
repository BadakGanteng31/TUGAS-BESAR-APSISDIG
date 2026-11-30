"""Bangkitkan ROM demo FPGA dari golden vector resmi (tb/vectors/golden.txt).

Gambar demo d = vektor pertama berlabel d. Keluaran:
  fpga/gen/demo_rom.svh  : isi case ROM, alamat {gambar[3:0], piksel[5:0]}
  fpga/gen/demo_pred.mem : digit_hw model per gambar demo (hex), untuk tb_fpga_top_dev
Jalankan dari root repo:  python fpga/gen_demo.py
"""
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
rows = [list(map(int, b.split())) for b in (ROOT / "tb/vectors/golden.txt").read_text().splitlines()
        if b.strip() and not b.startswith("#")]
demo = [next(r for r in rows if r[1] == d) for d in range(10)]  # r = id label digit_hw px0..63 acc0..9

baris = ["// DIBANGKITKAN oleh fpga/gen_demo.py dari tb/vectors/golden.txt - jangan diedit manual",
         "// ROM demo: alamat {gambar[3:0], piksel[5:0]}; gambar d berisi digit d (vektor pertama berlabel d)"]
for g, r in enumerate(demo):
    for p, v in enumerate(r[3:67]):
        baris.append(f"10'd{g * 64 + p}: pix_rom = 8'd{v};")
baris.append("default: pix_rom = '0;")
out = ROOT / "fpga/gen"
out.mkdir(exist_ok=True)
(out / "demo_rom.svh").write_text("\n".join(baris) + "\n")
(out / "demo_pred.mem").write_text("".join(f"{r[2]:x}\n" for r in demo))
print("demo: id", [r[0] for r in demo], "prediksi", [r[2] for r in demo])
