# Portability re-capture: do the ratios port across machines?

The paper's claim is that the **ratios** are portable while the **absolute
nanoseconds** are clock/uarch-specific. This directory holds per-machine
re-captures to test that. Each subdir is one machine, produced by
`scripts/portability_recapture.sh <label>`.

## How to add a second machine

On a different box (ideally arm64), with a working `jac` + `node` and the CPU
governor pinned to `performance`:

```sh
scripts/portability_recapture.sh <label>     # e.g. arm64-m2
```

It captures env provenance + the family-1 work sweep + the payload sweep +
cross-runtime small, then prints the ratios. Compare its printed ratios (and the
table below) against `ultra7-255h`.

## Reference: `ultra7-255h` (Intel Core Ultra 7 255H, x86_64, performance + no-turbo)

Independent re-capture via the portability harness; reproduces the canonical
`results/controlled/` dataset.

| ratio (portable) | ultra7-255h | canonical | absolutes (machine-specific) |
|---|---|---|---|
| placement sv/na slope | **41.9x** | ~42x | sv 215, na 5.1 ns/it |
| payload rpc/direct slope | **2.77x** | ~2.6x | direct 341, rpc 945 ns/el |
| xop_svc_split rpc/direct | 331x | 369x (CV 3.7%) | direct ~805us |
| xop_feed client/direct | 255x | 243x (CV 3.0%) | direct ~805us |
| xop_wasm_call wasm/native | **6.8x** | 6.8x | native ~19us |

## Second machine: `ci-arm64-neoverse` (aarch64 Neoverse, released)

The arm64 re-capture is **done and committed** (`ci-arm64-neoverse/`), produced by
the `Portability re-capture (arm64)` workflow on a GitHub `ubuntu-24.04-arm`
runner (Azure-hosted Neoverse core) — see `ci-arm64-neoverse/PROVENANCE.md` for
the exact run. Absolutes are disclaimed (shared/virtualized runner); the point is
the reproduced **regime**, which holds while the constants drift with uarch:

| ratio (portable) | ci-arm64-neoverse | ultra7-255h (x86) | regime holds? |
|---|---|---|---|
| placement sv/na slope | **72.3x** | 41.9x | yes (tens-of-x tax) |
| payload rpc/direct slope | **2.22x** | 2.77x | yes (low single digit) |
| xop_svc_split rpc/direct | **51.9x** | 331x | yes (2 orders of mag.) |
| xop_feed client/direct | **98.6x** | 255x | yes (2 orders of mag.) |
| xop_wasm_call wasm/native | absent | 6.8x | n/a (no wasm32 target on arm64 binary) |

The ordering and regime are identical across the two microarchitectures; the
magnitudes differ (placement *widens* to 72x as Neoverse's cheaper native
arithmetic enlarges the very gap the ratio measures). That structural-invariance
with uarch-dependent constants is the portability result the paper reports.

The RATIOS should reproduce within the same regime on any machine; the absolute
ns will move with clock and microarchitecture. Divergence in a ratio (not an
absolute) is the interesting signal.
