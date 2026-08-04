#!/usr/bin/env python3
"""Bootstrap confidence intervals for the single-size family-1 bridges table.

Reads the three pinned-governor reps
(results/controlled/bridges_noturbo_small_n20_rep{1,2,3}.json), pools the raw
per-invocation samples_ns per variant across reps (n=60), and reports:
  - median per variant with a percentile bootstrap CI on the median
  - the reference/bridge (or twin) ratio with a paired-resample bootstrap CI

Deterministic: fixed RNG seed, so re-runs reproduce byte-identically.
No re-capture required; this is analysis over already-retained raw samples.
"""
import json
import glob
import statistics
import argparse
from pathlib import Path

REPS = sorted(glob.glob("results/controlled/bridges_noturbo_small_n20_rep*.json"))
B = 10000
SEED = 20260731
CI = (2.5, 97.5)

# (cell source, numerator variant, denominator variant, ratio label)
RATIOS = [
    ("kernels/iop_call.jac", "free", "bridge", "free/bridge"),
    ("kernels/iop_cb.jac", "bridge", "free", "bridge/free (crossing)"),
    ("kernels/iop_symmetric.jac", "sv_local", "na_local", "sv/na placement"),
    ("kernels/iop_ffi_scalar.na.jac", "ffi", "ref", "ffi/ref"),
    ("kernels/iop_ffi_struct.na.jac", "ffi", "ref", "ffi/ref"),
    ("kernels/iop_ffi_vtable.na.jac", "ffi", "ref", "ffi/ref"),
]


class LCG:
    """Deterministic PRNG so CI output is reproducible without numpy."""
    def __init__(self, seed):
        self.s = seed & 0x7FFFFFFF

    def randint(self, n):
        self.s = (self.s * 1103515245 + 12345) & 0x7FFFFFFF
        return self.s % n


def pool(source):
    """Pool samples_ns per variant across all reps for one cell."""
    out = {}
    for rep in REPS:
        cells = json.load(open(rep))["cells"]
        cell = cells[source] if source in cells else next(
            c for c in cells.values() if c.get("source") == source)
        for vname, v in cell["variants"].items():
            out.setdefault(vname, []).extend(v["samples_ns"])
    return out


def pctile(xs, p):
    xs = sorted(xs)
    k = (len(xs) - 1) * p / 100.0
    lo = int(k)
    frac = k - lo
    if lo + 1 < len(xs):
        return xs[lo] + frac * (xs[lo + 1] - xs[lo])
    return xs[lo]


def boot_median_ci(xs, rng):
    n = len(xs)
    meds = []
    for _ in range(B):
        s = sorted(xs[rng.randint(n)] for _ in range(n))
        m = (n - 1) // 2
        meds.append(s[m] if n % 2 else 0.5 * (s[m] + s[m + 1]))
    return statistics.median(xs), pctile(meds, CI[0]), pctile(meds, CI[1])


def boot_ratio_ci(num, den, rng):
    """Independent-resample bootstrap of median(num)/median(den)."""
    nn, nd = len(num), len(den)
    ratios = []
    for _ in range(B):
        a = sorted(num[rng.randint(nn)] for _ in range(nn))
        b = sorted(den[rng.randint(nd)] for _ in range(nd))
        ma = a[nn // 2] if nn % 2 else 0.5 * (a[nn // 2 - 1] + a[nn // 2])
        mb = b[nd // 2] if nd % 2 else 0.5 * (b[nd // 2 - 1] + b[nd // 2])
        ratios.append(ma / mb)
    pt = statistics.median(num) / statistics.median(den)
    return pt, pctile(ratios, CI[0]), pctile(ratios, CI[1])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", action="store_true", help="emit machine-readable JSON")
    args = ap.parse_args()

    if not REPS:
        raise SystemExit("no bridges rep files found under results/controlled/")

    rng = LCG(SEED)
    report = {"reps": REPS, "B": B, "seed": SEED, "ci_pct": CI, "cells": {}}

    for source, numv, denv, label in RATIOS:
        pooled = pool(source)
        n = len(next(iter(pooled.values())))
        entry = {"n_per_variant": n, "variants": {}, "ratio": {}}
        for vname, xs in pooled.items():
            m, lo, hi = boot_median_ci(xs, rng)
            entry["variants"][vname] = {
                "median_ns": round(m), "ci_lo": round(lo), "ci_hi": round(hi),
                "cv_pct": round(100 * statistics.stdev(xs) / statistics.mean(xs), 2),
            }
        pt, lo, hi = boot_ratio_ci(pooled[numv], pooled[denv], rng)
        entry["ratio"] = {"label": label, "point": round(pt, 3),
                          "ci_lo": round(lo, 3), "ci_hi": round(hi, 3)}
        report["cells"][source] = entry

    if args.json:
        print(json.dumps(report, indent=2))
        return

    print(f"# bridges bootstrap CIs (B={B}, seed={SEED}, pooled n=60/variant, {len(REPS)} reps)\n")
    for source, e in report["cells"].items():
        print(f"{source}  (n={e['n_per_variant']}/variant)")
        for vname, v in e["variants"].items():
            print(f"    {vname:10s} median {v['median_ns']:>10,} ns  "
                  f"95% CI [{v['ci_lo']:>10,}, {v['ci_hi']:>10,}]  CV {v['cv_pct']}%")
        r = e["ratio"]
        print(f"    ratio {r['label']:22s} {r['point']}x  "
              f"95% CI [{r['ci_lo']}x, {r['ci_hi']}x]\n")


if __name__ == "__main__":
    main()
