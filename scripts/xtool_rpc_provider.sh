#!/usr/bin/env bash
# Turnkey provider launcher for the two-box cross-machine RPC RTT capture.
#
# Run this on the SECOND host (machine B). It brings up all three comparand
# providers that scripts/xtool_rpc.py --provider-host expects, on fixed ports,
# and holds them until Ctrl-C. Then drive from machine A with the command this
# script prints. See results/portability/CROSS_MACHINE_RTT.md for the full flow.
#
# Ports (override with env): FASTAPI=9000  MINIMAL=9001  JAC_SV=9002
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

FASTAPI="${FASTAPI:-9000}"
MINIMAL="${MINIMAL:-9001}"
JAC_SV="${JAC_SV:-9002}"
VENV="scripts/.xtool-venv"

# --- deps: a venv with fastapi/httpx/uvicorn (system-site so jac is visible) ---
if [ ! -x "$VENV/bin/python" ]; then
  echo "[provider] creating $VENV"
  python3 -m venv --system-site-packages "$VENV"
  "$VENV/bin/python" -m pip install --quiet --upgrade pip
  "$VENV/bin/python" -m pip install --quiet fastapi httpx uvicorn pydantic
fi
PY="$ROOT/$VENV/bin/python"

command -v jac >/dev/null || { echo "[provider] ERROR: jac not on PATH (needed for jac_sv)"; exit 1; }

# fastapi/minimal already bind 0.0.0.0 in --serve mode (xtool_rpc.py). jac_sv
# binding is jac-runtime-dependent: if `jac start` binds 127.0.0.1 only, machine
# A cannot reach :$JAC_SV -- run fastapi_httpx,minimal_http only, or front jac_sv
# with an SSH tunnel / reverse proxy. See CROSS_MACHINE_RTT.md.

pids=()
cleanup() { echo; echo "[provider] stopping"; for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done; }
trap cleanup EXIT INT TERM

echo "[provider] starting fastapi on :$FASTAPI"
"$PY" scripts/xtool_rpc.py --serve fastapi --port "$FASTAPI" & pids+=($!)

echo "[provider] starting minimal http.server on :$MINIMAL"
"$PY" scripts/xtool_rpc.py --serve minimal --port "$MINIMAL" & pids+=($!)

echo "[provider] starting jac_sv (jac start billing.jac) on :$JAC_SV"
( cd jac/examples/interopbench/kernels/xop_svc_split \
  && exec "$PY" -m jaclang start billing.jac --port "$JAC_SV" ) & pids+=($!)

sleep 3
IP="$(hostname -I 2>/dev/null | awk '{print $1}' || echo B.B.B.B)"
cat <<EOF

[provider] all three up. Drive from machine A with:

  scripts/.xtool-venv/bin/python scripts/xtool_rpc.py \\
    --work 5000 --calls 200 --reps 3 --rtt-samples 50 \\
    --provider-host $IP --provider-port $FASTAPI \\
    --minimal-port $MINIMAL --jac-sv-url http://$IP:$JAC_SV \\
    --comparands fastapi_httpx,minimal_http,jac_sv \\
    --out results/portability/cross-machine/xtool_rpc_wan.json

Keep this running; Ctrl-C when machine A finishes.
EOF

wait
