# Cross-machine RPC RTT capture (two-box) — turnkey kit

Purpose: measure a **real-network RTT term** for the family-2 RPC comparands,
separated from framework+marshalling. The loopback canonical numbers report an
RTT of tens of microseconds; this campaign replaces it with a genuine LAN/WAN RTT
so the paper can state the wire term on measured ground instead of as future
work. The wire term is always reported *separately* from the marshalling floor —
they are never conflated (`scripts/xtool_rpc.py`).

**Status: DONE.** The real cross-machine WAN run is captured
(`cross-machine/xtool_rpc_wan.json`, 2026-08-01): a local host driving a provider
on an AWS `eu-central-1` (Frankfurt) `t3.small` — a real transatlantic hop —
gives a **median TCP-connect RTT of ~122 ms** (50 samples, IQR 115–193 ms),
`two_box_mode: true`, `loopback: false`, with the `charge:` digest byte-identical
across the network (`oracle_all_comparands_agree: true`). The `fastapi_httpx`
comparand carried the RTT term (the wire is identical across comparands; jac_sv's
marshalling floor is already characterized on loopback, per the caveat below).
The instance/SG/keypair were torn down after capture. This closes the
future-work item; the paper now reports the ~122 ms wire term separately from the
~3.3 ms framework floor (`paper.tex`, Table `tab:rpcfloor`).

Prior validation (retained for provenance): capability is committed and **validated end-to-end** — the full
provider→driver→oracle pipeline was exercised on loopback (2026-08-01):
both providers bind, the two-box driver connects via `--provider-host`,
records a real RTT term (median ~40 µs on loopback), and the digest oracle
holds across comparands (`oracle_all_comparands_agree: true`). See
`cross-machine/xtool_rpc_loopback_selftest.json`. (At the time this block was
written, the one remaining step was a second host; that run has since been done —
see the DONE status at the top.) Output for the real run landed in this same
`results/portability/cross-machine/` bundle; nothing here touches the canonical
loopback dataset.

> Two launcher bugs were found and fixed during that validation (without them the
> second host would have produced nothing): (1) `scripts/xtool_rpc_provider.sh`
> passed a *relative* venv-python path into the jac_sv subshell after a `cd`,
> breaking that launch; (2) `scripts/xtool_rpc.py` marked `--out` `required=True`
> at argparse time, so `--serve` (which needs no `--out`) aborted before its own
> exempting check. Both are fixed; the self-test above is the proof.

---

## 1. Provision a second host (machine B)

Any Linux host machine A can open TCP to works. Cheapest credible options:

| Provider | One-liner | ~cost |
|---|---|---|
| DigitalOcean | `doctl compute droplet create ib-b --size s-2vcpu-2gb --image ubuntu-24-04-x64 --region <r> --ssh-keys <id>` | ~$0.03/hr |
| AWS EC2 | `t3.small`, Ubuntu 24.04 AMI, security group allowing inbound 9000–9002 from machine A's IP | ~$0.02/hr |

Pick a region a real hop away from machine A if you want a WAN RTT (e.g. a
different continent); pick the same region/AZ for a clean LAN RTT. Report which.

**Open ports 9000–9002** (FastAPI / minimal / jac_sv) to machine A's IP only.

## 2. Set up the repo + jac on B

```
git clone <repo> && cd interop-bench
# install jac exactly as machine A did (setup-jac action / released binary)
jac --version
```

## 3. Start the providers on B

```
scripts/xtool_rpc_provider.sh
```

This creates `scripts/.xtool-venv` (fastapi/httpx/uvicorn/pydantic), starts all
three providers on 0.0.0.0:9000/9001/9002, prints the **exact driver command**
(with B's IP filled in), and holds until Ctrl-C.

> **jac_sv reachability caveat.** `fastapi` and `minimal` bind `0.0.0.0` and are
> reachable. `jac start` may bind `127.0.0.1` only. If machine A cannot reach
> `:9002`, either (a) run with `--comparands fastapi_httpx,minimal_http` (the
> two guaranteed-reachable comparands — enough for the RTT term, since jac_sv's
> marshalling floor is already characterized on loopback), or (b) expose jac_sv
> via `ssh -L` / a reverse proxy. The RTT term is identical across comparands
> (same wire), so dropping jac_sv costs nothing for the *RTT* claim.

## 4. Drive from A (the command B prints, e.g.)

```
scripts/.xtool-venv/bin/python scripts/xtool_rpc.py \
  --work 5000 --calls 200 --reps 3 --rtt-samples 50 \
  --provider-host <B-IP> --provider-port 9000 \
  --minimal-port 9001 --jac-sv-url http://<B-IP>:9002 \
  --comparands fastapi_httpx,minimal_http,jac_sv \
  --out results/portability/cross-machine/xtool_rpc_wan.json
```

The client does **not** launch a local server in two-box mode; it connects to B,
and the recorded RTT is a real-network RTT (median of `--rtt-samples` connects).
The run aborts unless every comparand recomputes the byte-identical
`charge:<checksum>` digest — the oracle holds across the network too.

## 5. What to report in the paper

- The RTT term (median + spread) as a **separate** column/sentence from the
  ~3.3 ms framework floor — confirming, on a real network, that the floor is
  framework+marshalling and the wire is additive, not part of the floor.
- Provider region/AZ and the A↔B path (LAN vs WAN), in provenance.
- This closes the "`--provider-host` run cross-machine for a real-network RTT
  term" item the Conclusion lists as future work.
