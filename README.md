# interop-paper

Reproducibility package for **"What Does a Language Boundary Cost? A Workload
Characterization of a Multi-Target Compiler"** — the *interop-bench* benchmark
suite that measures the cost of Jac's marshalled cross-codespace boundaries
(`sv ↔ na`, `na ↔ C`, loopback RPC, generated clients, wasm hosts).

This repository isolates the **methods** (benchmark kernels, harness, drivers,
and orchestration scripts) and the **results** (captured datasets, portability
bundles, and the paper) from the Jac/Jaseci compiler source tree, so the
experiment is self-contained and citable.

> **Provenance.** Extracted from the `jaseci` repository, branch `interop-bench`,
> at commit `c827a9270` (`c827a927026837b5d49395ffd741fdc4e038a889`). The
> compiler itself is **not** vendored here; see *Prerequisites* below.

## Layout

The original in-tree paths are preserved verbatim, because the orchestration
scripts address them by those exact paths:

| Path | Contents |
|---|---|
| `jac/examples/interopbench/` | **Methods.** Benchmark kernels (`kernels/`), measurement & audit harness (`harness/`), and one-command reproduction scripts (`run_all.sh`, `run_bridges.sh`, `run_xruntime.sh`, `ci_*.sh`). |
| `scripts/` | **Methods.** Canonical pipeline (`run_canonical.sh`), controlled/no-turbo sweeps (`sweep_controlled.py`, `payload_sweep_controlled.py`), cross-tool comparand harnesses (`xtool_ffi.py`, `xtool_rpc.py`), environment capture (`capture_env.py`), and the manifest audit (`audit.py`). |
| `jac/tests/compiler/passes/native/test_interopbench_bridges.jac` | Compiler regression gate (digest-identity oracle). |
| `results/` | **Results.** `paper-canonical/` (the single artifact set the paper is built from), `controlled/` (no-turbo captures), `portability/` (cross-machine bundles), `archive/` (quarantined historical captures — never deleted). |
| `paper.tex`, `paper.md` | The paper. |
| `.github/workflows/` | Reproducibility CI: `portability-arm64.yml`, `provenance.yml`. |
| `INTEROP_BENCH.md` | Authoritative methodology + phase acceptance criteria. |
| `STEPS.md` | The plan that produced the canonical dataset. |

## Prerequisites

The kernels are `.jac` programs, so the suite needs the **Jac compiler/runtime
installed** (it is *not* included here). Jac ships as a self-contained native
binary — no system Python, pip, Node, or C toolchain required to install it:

```bash
curl -fsSL https://raw.githubusercontent.com/jaseci-labs/jaseci/main/scripts/install.sh | bash
jac install                 # first run: pulls the bundled python + npm deps
```

Per-cell extras (only for the cells that need them):

- `iop_ffi_*` (C-ABI fixtures): a C compiler (`cc`).
- `xop_feed*`, `xop_wasm_call` (cross-runtime): Node.js.
- Cross-tool comparands (`scripts/xtool_*.py`): a venv from
  `scripts/xtool-requirements.txt`.

`scripts/capture_env.py` records the toolchain + machine it runs on into every
result's `env.json`, so a captured dataset always carries its own provenance.

## Reproducing

One command produces the canonical artifact set the paper reports:

```bash
scripts/run_canonical.sh     # -> results/paper-canonical/
```

Individual experiment families (run from `jac/examples/interopbench/`):

```bash
cd jac/examples/interopbench
./run_all.sh                 # native-bridge suite
./run_all.sh --experimental  # both suites (cross-runtime opt-in)
```

Controlled (no-turbo) captures and portability re-captures:

```bash
python3 scripts/sweep_controlled.py --out results/controlled/sweep_perf.json
scripts/portability_recapture.sh
```

The compiler regression gate:

```bash
jac test jac/tests/compiler/passes/native/test_interopbench_bridges.jac
```

See `INTEROP_BENCH.md` for the full cell catalog, oracle definitions, result
schema, and the scope-of-valid-conclusions caveat ("how to read the numbers").

## How to read the numbers

The **differential-identity / regression layer is load-bearing**: byte-identical
digests across each oracle group are a real correctness witness, and the
manifest/IR/ABI audits are structural facts. The **performance layer is narrow**:
the only defensible timing conclusions concern *these exact microprograms at the
chosen size on the measured machine*. See the "How to read the numbers" section
of `INTEROP_BENCH.md` before quoting any figure.
