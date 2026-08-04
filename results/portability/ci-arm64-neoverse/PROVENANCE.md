# arm64 (Neoverse) portability re-capture — provenance

Source: GitHub Actions `Portability re-capture (arm64)` workflow
(`.github/workflows/portability-arm64.yml`), runner `ubuntu-24.04-arm`
(aarch64, Azure-hosted Neoverse core), run **30479303930** on chess10kp/jaseci
(branch interop-bench, 2026-07-29, status: success, 46m13s).

Captured with `REPS=40 XRUN_INV=20 JOBS=4 scripts/portability_recapture.sh
ci-arm64-neoverse`. Absolutes are disclaimed (shared/virtualized runner,
governor 'unknown'); the deliverable is the qualitative cost REGIME.

Reproduced ratios (from the committed JSON, via the harness fit):
- placement slope sv/na  = 72.3x   (x86 canonical ~42x)
- payload serialization  = 2.22x   (x86 ~2.6x); direct 264 ns/el, rpc 585 ns/el
- xop_svc_split rpc/direct = 51.9x  (x86 ~374x)
- xop_feed client/direct   = 98.6x  (x86 ~241x)
- xop_wasm_call: absent (hosted arm64 release binary omits the wasm32 target)

The regime and ordering reproduce; the magnitudes are uarch-dependent. That
contrast is the portability result.
