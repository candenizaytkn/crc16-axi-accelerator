#!/usr/bin/env python3
"""Parses CRCLOG lines (from Vivado xsim or Verilator) into a results table."""
import sys, csv, re, os
FIELDS = ["cycles", "retired", "stall", "branch", "mispredict", "dmem_wait",
          "axi_wait", "loads", "stores", "load_use", "imem_wait", "flush", "bubble", "hazard"]
METHODS = ["empty", "sw_bit", "sw_table", "hw_byte", "hw_word", "hw_word4"]

def parse(path, tests_file):
    tests = {}
    for line in open(tests_file):
        i, name, n, crc = line.split()
        tests[int(i)] = (name, int(n), crc)
    words = [int(m.group(1), 16) for m in
             (re.search(r"CRCLOG ([0-9a-fA-F]{8})", l) for l in open(path, errors="ignore")) if m]
    assert words[0] == 0xC0DE0001, "start marker missing"
    words = words[1:]
    if words and words[-1] == 0xD0D0D0D0:
        words = words[:-1]
    rows, rec = [], 3 + len(FIELDS)
    for k in range(0, len(words) - rec + 1, rec):
        tag, crc, ok, *cnt = words[k:k + rec]
        t, m = tag >> 8, tag & 0xFF
        name, n, exp = tests[t]
        r = dict(test=name, bytes=n, method=METHODS[m], crc=f"{crc & 0xFFFF:04X}",
                 expected=exp, ok=ok)
        r.update(dict(zip(FIELDS, cnt)))
        rows.append(r)
    return rows

if __name__ == "__main__":
    rows = parse(sys.argv[1], sys.argv[2])
    out = sys.argv[3] if len(sys.argv) > 3 else "results.csv"
    with open(out, "w", newline="") as f:
        wr = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
        wr.writeheader(); wr.writerows(rows)
    base = {r["test"]: r["cycles"] for r in rows if r["method"] == "empty"}
    bad = [r for r in rows if r["method"] != "empty" and r["ok"] != 1]
    print(f"{len(rows)} measurements, {len(bad)} CRC mismatches")
    print(f"{'test':8} {'B':>5} {'method':9} {'cycles':>8} {'net':>8} {'cyc/B':>7} {'CPI':>5} {'axi_wait':>8} {'mispr':>6}")
    for r in rows:
        if r["method"] == "empty":
            continue
        net = r["cycles"] - base[r["test"]]
        print(f"{r['test']:8} {r['bytes']:5} {r['method']:9} {r['cycles']:8} {net:8} "
              f"{net / r['bytes']:7.2f} {r['cycles'] / max(r['retired'], 1):5.2f} {r['axi_wait']:8} {r['mispredict']:6}")
