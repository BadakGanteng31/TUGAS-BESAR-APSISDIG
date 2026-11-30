#!/usr/bin/env python3
"""
analisis_log.py - Ringkas hasil satu run LibreLane menjadi tabel analisis (Markdown)
sesuai "LibreLane Analysis Checklist" di brief dosen (hal. 7):
  Yosys (sel per jenis, flip-flop, luas) - OpenSTA (WNS/TNS, jalur kritis, clock maks)
  OpenROAD (die/core, utilization, daya) - Routing & signoff (wirelength, DRC, LVS, antenna)

Pemakaian (di Ubuntu, dari root repo):
  python3 librelane/scripts/analisis_log.py librelane/runs/RUN_2026-...      # run tertentu
  python3 librelane/scripts/analisis_log.py librelane                         # run terbaru di librelane/runs
  python3 librelane/scripts/analisis_log.py <run> -o docs/analisis_run.md      # simpan ke file

Hanya memakai pustaka standar Python 3. Angka diambil apa adanya dari log;
skrip ini tidak mengarang nilai. Bila sebuah laporan tidak ada, barisnya ditulis "-".
"""
import argparse
import glob
import json
import os
import re
import sys

CORNER_NOM = "nom_tt_025C_1v80"  # corner tipikal Sky130 (dipakai untuk jalur kritis & daya per grup)


# ---------------------------------------------------------------- utilitas
def load_json(path):
    try:
        with open(path) as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def find_step(run, suffix):
    """Folder step terakhir yang namanya berakhiran suffix, mis. 'openroad-stapostpnr'."""
    hits = sorted(d for d in glob.glob(os.path.join(run, f"*-{suffix}")) if os.path.isdir(d))
    return hits[-1] if hits else None


def fmt(v, nd=3):
    if v is None:
        return "-"
    if isinstance(v, float):
        if v == float("inf"):
            return "tidak ada jalur"
        return f"{v:.{nd}f}"
    return str(v)


def resolve_run(path):
    path = os.path.abspath(path)
    if os.path.isfile(os.path.join(path, "final", "metrics.json")):
        return path
    for cand in (os.path.join(path, "runs"), path):
        runs = sorted(glob.glob(os.path.join(cand, "RUN_*")))
        runs = [r for r in runs if os.path.isfile(os.path.join(r, "final", "metrics.json"))]
        if runs:
            return runs[-1]
    sys.exit(f"Tidak menemukan run yang selesai (final/metrics.json) di {path}")


# ---------------------------------------------------------------- parser laporan
def parse_critical_path(rpt):
    """Ambil jalur setup terburuk pertama dari max.rpt OpenSTA."""
    try:
        text = open(rpt).read()
    except OSError:
        return None
    block = text.split("Startpoint:", 2)
    if len(block) < 2:
        return None
    blk = "Startpoint:" + block[1]
    sp = re.search(r"Startpoint:\s*(\S+)(.*)", blk)
    ep = re.search(r"Endpoint:\s*(\S+)(.*)", blk)
    slack = re.search(r"(-?\d+\.\d+)\s+slack \((MET|VIOLATED)\)", blk)
    arrival = re.search(r"(-?\d+\.\d+)\s+data arrival time", blk)
    # Sel di jalur data: baris "<delay> <time> ^/v inst/PIN (cell)" sebelum "data arrival time"
    data_part = blk.split("data arrival time")[0]
    cells = []
    for m in re.finditer(r"(-?\d+\.\d+)\s+(-?\d+\.\d+)\s+[\^v]\s+(\S+)/(\w+)\s+\((\w+)\)", data_part):
        delay, _, inst, pin, cell = m.groups()
        if pin in ("X", "Y", "Q", "Q_N", "COUT", "SUM"):  # pin keluaran = satu tahap sel
            cells.append((inst, cell, float(delay)))
    return {
        "start": sp.group(1) + sp.group(2).strip() if sp else "-",
        "end": ep.group(1) + ep.group(2).strip() if ep else "-",
        "slack": float(slack.group(1)) if slack else None,
        "status": slack.group(2) if slack else "-",
        "arrival": float(arrival.group(1)) if arrival else None,
        "cells": cells,
    }


def parse_power(rpt):
    """Tabel report_power: grup -> (internal, switching, leakage, total) dalam watt."""
    try:
        text = open(rpt).read()
    except OSError:
        return None
    rows = {}
    for m in re.finditer(r"^(Sequential|Combinational|Clock|Macro|Pad|Total)\s+(\S+)\s+(\S+)\s+(\S+)\s+(\S+)",
                         text, re.M):
        rows[m.group(1)] = tuple(float(x) for x in m.group(2, 3, 4, 5))
    return rows or None


def reg_name(run, inst):
    """Nama sinyal RTL yang dikeluarkan flip-flop `inst` (pin Q) menurut netlist final.
    Contoh: _5183_ -> acc[23]. Mengembalikan None bila tidak ketemu (mis. titik awal berupa port)."""
    nl = sorted(glob.glob(os.path.join(run, "final", "nl", "*.nl.v")))
    if not nl or not re.fullmatch(r"[\w\[\]\\.$]+", inst):
        return None
    try:
        text = open(nl[0]).read()
    except OSError:
        return None
    m = re.search(r"\s" + re.escape(inst) + r"\s*\((.*?)\);", text, re.S)
    if not m:
        return None
    q = re.search(r"\.Q\(\s*\\?(\S+?)\s*\)", m.group(1))
    return q.group(1) if q else None


def is_ff(cell):
    return bool(re.search(r"__(df|edf|sdf|dl|sdl)", cell))


# ---------------------------------------------------------------- penyusun laporan
def build(run):
    m = load_json(os.path.join(run, "final", "metrics.json")) or {}
    cfg = load_json(os.path.join(run, "resolved.json")) or {}
    out = []
    w = out.append

    design = cfg.get("DESIGN_NAME", "?")
    period = cfg.get("CLOCK_PERIOD")
    pdk = f"{cfg.get('PDK', '?')} / {cfg.get('STD_CELL_LIBRARY', '?')}"
    w(f"# Analisis LibreLane: `{design}`\n")
    w(f"- Run: `{os.path.basename(run)}`")
    w(f"- PDK / pustaka sel: `{pdk}`")
    w(f"- Target clock: {fmt(period, 2)} ns" + (f" ({1000/period:.1f} MHz)" if period else ""))
    w("")

    # ---- 0. ringkasan signoff
    w("## 0. Ringkasan signoff (checklist minimum dosen)\n")
    w("| Pemeriksaan | Nilai | Status |\n|---|---|---|")
    checks = [
        ("DRC Magic (jumlah pelanggaran)", m.get("magic__drc_error__count")),
        ("DRC KLayout (jumlah pelanggaran)", m.get("klayout__drc_error__count")),
        ("LVS (jumlah error)", m.get("design__lvs_error__count")),
        ("Antenna (net melanggar)", m.get("antenna__violating__nets")),
        ("Setup violation (semua corner)", m.get("timing__setup_vio__count")),
        ("Hold violation (semua corner)", m.get("timing__hold_vio__count")),
        ("Max slew / max cap violation", (m.get("design__max_slew_violation__count") or 0)
         + (m.get("design__max_cap_violation__count") or 0)),
        ("Error flow", m.get("flow__errors__count")),
    ]
    for name, v in checks:
        ok = "-" if v is None else ("✅ bersih" if v == 0 else "❌ cek")
        w(f"| {name} | {fmt(v)} | {ok} |")
    w("")

    # ---- 1. Yosys
    w("## 1. Sintesis Yosys (sebelum place & route)\n")
    syn = find_step(run, "yosys-synthesis")
    stat = load_json(os.path.join(syn, "reports", "stat.json")) if syn else None
    if stat and "design" in stat:
        d = stat["design"]
        types = d.get("num_cells_by_type", {})
        n_ff = sum(n for c, n in types.items() if is_ff(c))
        w("| Besaran | Nilai |\n|---|---|")
        w(f"| Jumlah sel total | {d.get('num_cells', '-')} |")
        w(f"| Jumlah flip-flop/latch | {n_ff} |")
        w(f"| Luas sel total (µm²) | {fmt(d.get('area'), 2)} |")
        if d.get("sequential_area") is not None and d.get("area"):
            w(f"| Luas sel sekuensial (µm²) | {fmt(d['sequential_area'], 2)} "
              f"({100*d['sequential_area']/d['area']:.1f}%) |")
        w(f"| Bit port I/O | {d.get('num_port_bits', '-')} |")
        w("\n**Sel per jenis** (terbanyak dulu):\n")
        w("| Sel standar | Jumlah | Jenis |\n|---|---|---|")
        for c, n in sorted(types.items(), key=lambda x: -x[1]):
            w(f"| `{c}` | {n} | {'sekuensial' if is_ff(c) else 'kombinasional'} |")
    else:
        w("_stat.json Yosys tidak ditemukan._")
    w("")

    # ---- 2. Timing
    w("## 2. Timing OpenSTA (setelah routing, dengan parasitik RCX)\n")
    ws = m.get("timing__setup__ws")
    w("| Besaran | Nilai (ns) |\n|---|---|")
    w(f"| Setup worst slack (corner terburuk) | {fmt(ws)} |")
    w(f"| Setup WNS / TNS | {fmt(m.get('timing__setup__wns'))} / {fmt(m.get('timing__setup__tns'))} |")
    w(f"| Hold worst slack (corner terburuk) | {fmt(m.get('timing__hold__ws'))} |")
    w(f"| Hold WNS / TNS | {fmt(m.get('timing__hold__wns'))} / {fmt(m.get('timing__hold__tns'))} |")
    w(f"| Clock skew terburuk (setup / hold) | {fmt(m.get('clock__skew__worst_setup'))} / "
      f"{fmt(m.get('clock__skew__worst_hold'))} |")
    if period and isinstance(ws, (int, float)) and ws != float("inf") and period - ws > 0:
        w(f"| **Perkiraan Fmax** = 1 / (T − slack terburuk) | **{1000/(period-ws):.1f} MHz** "
          f"(jalur terlama ≈ {period-ws:.3f} ns) |")
    w("\n_Catatan: Fmax di atas perkiraan dari slack di corner terburuk (biasanya ss_100C_1v60), "
      "bukan hasil run ulang pada clock itu. Untuk angka pasti, jalankan ulang dengan CLOCK_PERIOD lebih kecil._\n")

    # slack per corner
    corners = sorted({k.split("__corner:")[1] for k in m if "__corner:" in k and k.startswith("timing__setup__ws")})
    if corners:
        w("| Corner | Setup WS (ns) | Hold WS (ns) |\n|---|---|---|")
        for c in corners:
            w(f"| `{c}` | {fmt(m.get(f'timing__setup__ws__corner:{c}'))} | "
              f"{fmt(m.get(f'timing__hold__ws__corner:{c}'))} |")
        w("")

    sta = find_step(run, "openroad-stapostpnr")
    # jalur kritis diambil dari corner dengan setup slack terburuk (yang menentukan Fmax)
    worst = min(corners, key=lambda c: m.get(f"timing__setup__ws__corner:{c}", float("inf"))) if corners else CORNER_NOM
    cp = parse_critical_path(os.path.join(sta, worst, "max.rpt")) if sta else None
    if cp:
        w(f"**Jalur kritis setup** (corner terburuk `{worst}`):\n")
        for lbl, key in (("Titik awal", "start"), ("Titik akhir", "end")):
            inst = cp[key].split("(")[0]
            rtl = reg_name(run, inst)
            w(f"- {lbl}: `{cp[key]}`" + (f" → register RTL **`{rtl}`**" if rtl else ""))
        w(f"- Waktu tiba data: {fmt(cp['arrival'])} ns, slack: {fmt(cp['slack'])} ns ({cp['status']})\n")
        if cp["cells"]:
            w("| # | Instance | Sel standar | Delay (ns) |\n|---|---|---|---|")
            for i, (inst, cell, dly) in enumerate(cp["cells"], 1):
                w(f"| {i} | `{inst}` | `{cell}` | {dly:.3f} |")
        w("")

    # ---- 3. Floorplan
    w("## 3. Floorplan & placement OpenROAD\n")
    def bbox_wh(key):
        v = m.get(key)
        try:
            x0, y0, x1, y1 = (float(t) for t in str(v).split())
            return f"{x1-x0:.2f} × {y1-y0:.2f}"
        except ValueError:
            return "-"
    w("| Besaran | Nilai |\n|---|---|")
    w(f"| Ukuran die (µm, L × T) | {bbox_wh('design__die__bbox')} |")
    w(f"| Luas die (µm²) | {fmt(m.get('design__die__area'), 2)} |")
    w(f"| Ukuran core (µm, L × T) | {bbox_wh('design__core__bbox')} |")
    w(f"| Luas core (µm²) | {fmt(m.get('design__core__area'), 2)} |")
    w(f"| Luas sel standar (µm²) | {fmt(m.get('design__instance__area__stdcell'), 2)} |")
    u = m.get("design__instance__utilization__stdcell")
    w(f"| Utilization sel standar | {fmt(u*100 if isinstance(u, (int, float)) else None, 1)} % |")
    w(f"| Jumlah pin I/O | {fmt(m.get('design__io'))} |")
    w(f"| Jumlah instance total (termasuk fill/tap) | {fmt(m.get('design__instance__count'))} |")
    w("")
    classes = sorted((k.split("class:")[1], v) for k, v in m.items()
                     if k.startswith("design__instance__count__class:"))
    if classes:
        w("| Kelas instance (setelah PnR) | Jumlah | Luas (µm²) |\n|---|---|---|")
        for cls, n in classes:
            w(f"| {cls} | {n} | {fmt(m.get('design__instance__area__class:' + cls), 2)} |")
        w("")

    # ---- 4. Daya
    w("## 4. Daya OpenROAD\n")
    pw = parse_power(os.path.join(sta, CORNER_NOM, "power.rpt")) if sta else None
    if pw:
        tot = pw.get("Total", (0, 0, 0, 0))[3] or 1
        w(f"Corner `{CORNER_NOM}`, aktivitas default STA (bukan dari simulasi VCD):\n")
        w("| Grup | Internal (mW) | Switching (mW) | Leakage (nW) | Total (mW) | % |\n|---|---|---|---|---|---|")
        for g in ("Sequential", "Combinational", "Clock", "Macro", "Pad", "Total"):
            if g in pw:
                i, s, l, t = pw[g]
                w(f"| {g} | {i*1e3:.4f} | {s*1e3:.4f} | {l*1e9:.3f} | {t*1e3:.4f} | {100*t/tot:.1f} |")
    else:
        w("| Komponen | Nilai (mW) |\n|---|---|")
        for k, lbl in (("power__internal__total", "Internal"), ("power__switching__total", "Switching"),
                       ("power__leakage__total", "Leakage"), ("power__total", "Total")):
            v = m.get(k)
            w(f"| {lbl} | {fmt(v*1e3 if isinstance(v, (int, float)) else None, 5)} |")
    w("")

    # ---- 5. Routing & signoff
    w("## 5. Routing & signoff\n")
    w("| Besaran | Nilai |\n|---|---|")
    w(f"| Wirelength setelah routing (µm) | {fmt(m.get('route__wirelength'))} |")
    w(f"| Wirelength estimasi global route (µm) | {fmt(m.get('global_route__wirelength'))} |")
    w(f"| Kabel terpanjang (µm) | {fmt(m.get('route__wirelength__max'), 2)} |")
    w(f"| Jumlah via | {fmt(m.get('route__vias'))} |")
    w(f"| Jumlah net | {fmt(m.get('route__net'))} |")
    iters = sorted((int(k.split("iter:")[1]), v) for k, v in m.items() if k.startswith("route__drc_errors__iter:"))
    if iters:
        w(f"| DRC detailed routing per iterasi | {' → '.join(str(v) for _, v in iters)} |")
    w(f"| DRC akhir routing | {fmt(m.get('route__drc_errors'))} |")
    w(f"| DRC Magic / KLayout | {fmt(m.get('magic__drc_error__count'))} / {fmt(m.get('klayout__drc_error__count'))} |")
    w(f"| LVS error / net beda / device beda | {fmt(m.get('design__lvs_error__count'))} / "
      f"{fmt(m.get('design__lvs_net_difference__count'))} / {fmt(m.get('design__lvs_device_difference__count'))} |")
    w(f"| Antenna (net / pin melanggar) | {fmt(m.get('antenna__violating__nets'))} / "
      f"{fmt(m.get('antenna__violating__pins'))} |")
    w(f"| IR drop terburuk (V) | {fmt(m.get('ir__drop__worst'), 6)} |")
    w("")

    gds = glob.glob(os.path.join(run, "final", "gds", "*.gds"))
    if gds:
        w(f"GDS: `{os.path.relpath(gds[0], run)}` (buka di KLayout).")
    return "\n".join(out) + "\n"


def main():
    ap = argparse.ArgumentParser(description="Ringkas hasil run LibreLane jadi tabel Markdown.")
    ap.add_argument("run", help="folder RUN_..., folder runs/, atau folder desain (ambil run terbaru)")
    ap.add_argument("-o", "--output", help="simpan ke file .md (default: cetak ke layar)")
    a = ap.parse_args()
    run = resolve_run(a.run)
    text = build(run)
    if a.output:
        with open(a.output, "w", encoding="utf-8") as f:
            f.write(text)
        print(f"Tersimpan: {a.output}  (run: {run})")
    else:
        sys.stdout.write(text)


if __name__ == "__main__":
    main()
