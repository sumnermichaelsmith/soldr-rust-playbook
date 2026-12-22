<div align="center">

# 🧭 The soldr Rust Repo Playbook

**How to stand up a brand-new Rust repository that builds instantly, lints once, and runs CI on the Forge CI fast path — using [`soldr`](https://github.com/forge-ci/soldr) and the policy in [`forge-ci/ci.yml`](https://github.com/forge-ci/ci.yml).**

[![soldr](https://img.shields.io/badge/builds%20via-soldr-8957e5?style=flat-square)](https://github.com/forge-ci/soldr)
[![policy](https://img.shields.io/badge/policy-forge--ci%2Fci.yml-1f6feb?style=flat-square)](https://github.com/forge-ci/ci.yml)
[![template](https://img.shields.io/badge/reference%20repo-template--python--rust--cmd-2ea44f?style=flat-square)](https://github.com/zackees/template-python-rust-cmd)
[![demo](https://img.shields.io/badge/runnable%20demo-soldr--rust--demo-dea584?style=flat-square)](https://github.com/sumnermichaelsmith/soldr-rust-demo)

[**The map**](#the-map) · [**Step 1 · create**](#step-1--create-the-repository) · [**Steps 2–7 · wire**](#step-2--install-soldr) · [**Step 8 · local loop**](#step-8--the-local-loop) · [**Step 9 · CI**](#step-9--wire-github-actions) · [**Checklist**](#the-nine-item-readiness-checklist) · [**Troubleshooting**](#troubleshooting)

</div>

---

## The 30-second version

```bash
gh repo create my-rust-tool --public --clone && cd my-rust-tool
cargo init --lib                                     # or copy a layout, see Step 3
uv tool install --upgrade soldr                      # the front door
printf '[toolchain]\nchannel = "1.98.1"\ncomponents = ["rustfmt", "clippy"]\n' > rust-toolchain.toml
soldr cargo test && soldr lint rust --check
```

Then copy the `[profile.*.package."*"]` block, the `[workspace.metadata.soldr]` manifest, `ci/check_manifest.py`, and the `.github/workflows/ci.yml` gate from the **[demo repo](https://github.com/sumnermichaelsmith/soldr-rust-demo)** — and, if you want the full contract, adopt `ci.toml` schema 3 the way the **[reference template](https://github.com/zackees/template-python-rust-cmd)** does.

> [!TIP]
> The single highest-leverage decision is **the pinned toolchain**. Everything else in this playbook is plumbing; `1.98.1` is what makes the cache shared with every sister repository.

---

## What you get, and from where

| Capability | Enabled by | Where it lives |
| --- | --- | --- |
| Instant tool execution (`maturin`, `nextest`, `cargo-deny`, …) | `soldr <tool>` | no repo config — built in |
| Transparent compilation cache, shared across branches/worktrees | `soldr cargo …` + `soldr-daemon` | no repo config — built in |
| Cross-repo third-party cache hits (`0/187 → ≥85–90%`) | fleet toolchain pin + canonical dependency profiles | `rust-toolchain.toml`, `Cargo.toml` (`RUST-035`) |
| One lint engine, local == CI | `[workspace.metadata.soldr.lint]` + `soldr lint` | `Cargo.toml` (`RUST-034`) |
| One prescribed test DAG | `soldr ci-test` when Dylint libraries are declared; `soldr cargo test` otherwise | no repo config |
| A 5-second fail-fast PR gate | install-nothing precheck | `ci/check_manifest.py`, `ci.yml` (`GEN-036`) |
| Dell-first Linux runners with hosted fail-open | `forge-ci/ci.yml/actions/pool-select` | `.github/workflows/ci.yml` (`GEN-034`) |
| Warm node-local toolchain + dual-key zccache | `forge-ci/setup-soldr@v0` on pooled runners | `.github/workflows/ci.yml` (`CACHE-042`) |
| A machine-checkable CI contract | `ci.toml` schema 3 + `ci_lint` | `ci.toml` |

---

## The map

```mermaid
flowchart TD
    A(["🚦 1 · create the repository"]) --> B(["🧰 2 · install soldr"])
    B --> C(["🗂️ 3 · lay out the workspace"])
    C --> D(["📌 4 · pin the fleet toolchain"])
    D --> E(["⚖️ 5 · canonical dependency profiles"])
    E --> F(["🔍 6 · declare the lint manifest"])
    F --> G(["🎯 7 · declare targets"])
    G --> H(["🔁 8 · the local loop"])
    H --> I(["🤖 9 · wire GitHub Actions"])
    I --> J(["📜 10 · adopt the ci.toml contract"])
    J --> K(["🚀 11 · merge queue & cache lineage"])
    K --> L(["✅ 12 · the nine-item checklist"])
    style A fill:#1f6feb,color:#fff
    style H fill:#8957e5,color:#fff
    style I fill:#2ea44f,color:#fff
    style L fill:#dea584,color:#000
```

---

## Prerequisites

| Tool | Why | Install |
| --- | --- | --- |
| `git` ≥ 2.40 | commits, worktrees | `pacman -S git` / `apt install git` / `brew install git` |
| [`gh`](https://cli.github.com) | repo creation, signing in | `pacman -S github-cli` / `apt install gh` |
| [`uv`](https://docs.astral.sh/uv/) | installs `soldr` and pinned tools | `curl -LsSf https://astral.sh/uv/install.sh \| sh` |
| Rust (optional) | `soldr` provisions its own pinned toolchain | — |

`soldr` bootstraps `rustup` itself when the machine has none, so a system Rust is a convenience, not a requirement.

---

## Step 1 — Create the repository

```bash
gh repo create my-rust-tool --public --clone
cd my-rust-tool
```

Or start from the reference template — **the recommended path once you have read this guide**:

```bash
gh repo create my-rust-tool \
  --template zackees/template-python-rust-cmd --public --clone
```

> [!IMPORTANT]
> The template is a **Python + Rust amalgam**. If your project is pure Rust, start from the minimal **[soldr-rust-demo](https://github.com/sumnermichaelsmith/soldr-rust-demo)** instead and add the Python pieces later — the Rust wiring is identical.

---

## Step 2 — Install soldr

```bash
uv tool install --upgrade soldr     # install and upgrade are the same command
soldr --version
soldr status                        # root, cache, embedded zccache version
```

`~/.soldr/` is the official cache root; development builds use `~/.soldr-dev/`. `SOLDR_CACHE_DIR` selects an explicit root.

Optional, for worker offload and node-local caches:

```bash
soldr pair          # browser pairing with Forge CI, saved for future commands
soldr sign status   # confirm the pairing
```

```mermaid
flowchart LR
    q{"which Rust command do you need?"}
    q -->|"cargo build / test / clippy"| c["soldr cargo …<br/><i>dispatch mode → cargo → cache mode</i>"]
    q -->|"any ecosystem tool"| f["soldr nextest / maturin / deny …<br/><i>tool-fetch mode: download once, run</i>"]
    q -->|"health & cache"| s["soldr status · cache · doctor · gc"]
    style c fill:#8957e5,color:#fff
    style f fill:#1f6feb,color:#fff
    style s fill:#2ea44f,color:#fff
```

---

## Step 3 — Lay out the workspace

The minimal layout that carries every best practice:

```text
my-rust-tool/
├── Cargo.toml                 # workspace + profiles + soldr lint manifest
├── rust-toolchain.toml        # channel 1.98.1
├── clippy.toml                # test/const carve-outs for the unwrap/expect ban
├── .cargo/config.toml         # optional mold linker recipe
├── ci/check_manifest.py       # install-nothing precheck
├── .github/workflows/ci.yml   # the one PR entrypoint
└── crates/
    ├── my-core/               # publish = false — behaviour
    └── my-tool/               # the amalgam + binary + integration tests
```

**Rules of thumb**

- A **private** crate holds behaviour; the **amalgam** crate re-exports it and owns the binary. Internals can churn without moving the public surface.
- **Binaries are declared, not discovered** (`[rust.tests]` in `ci.toml`, `[[bin]]` in `Cargo.toml`). One integration-test entrypoint per binary is cheaper than five linker invocations.
- Nothing generated belongs in-tree: `/target` is ignored, and soldr's cache lives in `~/.soldr/`.

---

## Step 4 — Pin the fleet toolchain

```toml
# rust-toolchain.toml
[toolchain]
channel = "1.98.1"
components = ["rustfmt", "clippy"]
```

Why this matters (`RUST-035`): zccache keys include the compiler version and flags. A repository on `1.95.0` and a sister on `1.98.1` share **nothing**. On 2026-11-29 a fresh `forge-ci/lokr` build hit `0` of `187` third-party compiles despite 94 of those crates having been compiled fleet-wide that day — purely from toolchain/profile drift.

**Dylint never overrides this pin.** Lint libraries carry their own nightly `rust-toolchain.toml` and stay in their own partition; the workspace pin wins for everything else.

---

## Step 5 — Canonical dependency profiles

```toml
# Cargo.toml
[profile.dev.package."*"]
debug = false
opt-level = 0
codegen-units = 256

[profile.test.package."*"]
debug = false
opt-level = 0
codegen-units = 256
```

`package."*"` matches every **non-workspace** dependency. Workspace crates keep their own settings. Setting `codegen-units = 256` explicitly is mandatory whenever `[profile.dev]`/`[profile.test]` overrides `codegen-units` — omitting it caused 19 shared-crate misses in one PR until fixed.

Also: **no undeclared global `--cfg` rustflags.** A global `--cfg tokio_unstable` in `.cargo/config.toml` partitions every third-party crate out of the shared cache. Use a crate-scoped cfg mechanism, or record a scoped, expiring `[[exceptions]]` entry.

```mermaid
flowchart LR
    subgraph repoA["repo A"]
        a1["rustc 1.98.1<br/>debug=false<br/>opt-level=0<br/>cgu=256"]
    end
    subgraph repoB["repo B"]
        b1["rustc 1.98.1<br/>debug=false<br/>opt-level=0<br/>cgu=256"]
    end
    a1 -->|"identical inputs"| key[("zccache key<br/><i>content address</i>")]
    b1 -->|"identical inputs"| key
    key --> hit["✅ shared artifact<br/>cross-repo hit"]
    style key fill:#8957e5,color:#fff
    style hit fill:#2ea44f,color:#fff
```

---

## Step 6 — Declare the lint manifest

Declare it **once** in root `Cargo.toml`; both local runs and CI execute the same command (`RUST-034`):

```toml
[workspace.metadata.soldr.lint]
steps = ["fmt", "clippy"]            # add "dylint" when dylints/ exists
# dylint_targets = "all"             # "all" | "host" | explicit triple list

# Optional: fast static / Python / policy checks that run in the same pass.
# extra = [["python3", "ci/check_manifest.py"]]
```

```bash
soldr lint rust --check               # the one command
```

What the manifest unlocks:

| Capability | Effect |
| --- | --- |
| Single-pass metadata | `cargo metadata` invocations drop from **81 → 1** |
| Shared host-triple Dylint store | cross-target lints reuse host-compiled cdylibs (**64 → 8** builds) |
| Paired-worker offload | `SOLDR_REMOTE_BUILD=1` sends Rust passes to the warm Dell worker, runs `extra` locally |
| Identical local == CI plans | one verdict, one cache, no bespoke `ci/push_*.py` wrappers |

> [!NOTE]
> Lint never runs under the local workflow replay (`bosn`/`act`) — host `soldr lint` is the single engine (`GATE-016`).

---

## Step 7 — Declare targets

```toml
[workspace.metadata.soldr]
targets = [
    "x86_64-unknown-linux-gnu",
    "aarch64-unknown-linux-gnu",
    "x86_64-pc-windows-msvc",
    "aarch64-pc-windows-msvc",
    "x86_64-apple-darwin",
    "aarch64-apple-darwin",
]
```

This list is authoritative for `soldr lint`, `soldr prepare --target all`, and any `ci.toml` `[platforms]` table (`ci_lint` checks the two stay identical, `CT-006`). Cross targets must be provisioned declaratively — `rust-toolchain.toml` `[toolchain].targets` — or imperatively via `soldr rustup target add`; otherwise the first compile fails with `E0463: can't find crate for core`.

| Platform id | Target triple | Runner |
| --- | --- | --- |
| `linux-x64` | `x86_64-unknown-linux-gnu` | `ubuntu-24.04` |
| `linux-arm64` | `aarch64-unknown-linux-gnu` | `ubuntu-24.04-arm` |
| `windows-x64` | `x86_64-pc-windows-msvc` | `windows-2025` |
| `windows-arm64` | `aarch64-pc-windows-msvc` | `windows-11-arm` |
| `macos-arm64` | `aarch64-apple-darwin` | `macos-15` |
| `macos-x64` | `x86_64-apple-darwin` | `macos-15-intel` |

**Linking is the other half of speed.** soldr caches `rustc`, not `ld`. On Linux, mold is a 5–10× linking win:

```toml
[target.x86_64-unknown-linux-gnu]
linker = "clang"
rustflags = ["-C", "link-arg=-fuse-ld=mold"]
```

---

## Step 8 — The local loop

```bash
soldr cargo build --release       # or: soldr build --release
soldr cargo test --workspace      # or: soldr test --workspace
soldr cargo test --workspace      # the test domain, or `soldr ci-test` with Dylint
soldr lint rust --check           # fmt + clippy (across targets) + dylint
soldr status                      # what the cache is doing
```

```mermaid
sequenceDiagram
    autonumber
    participant D as Developer
    participant S as soldr
    participant C as cargo
    participant W as soldr RUSTC_WRAPPER
    participant Z as embedded zccache
    D->>S: soldr cargo test
    S->>C: exec cargo
    loop per crate
        C->>W: compile crate
        W->>Z: hash inputs, look up
        alt warm cache
            Z-->>W: artifact
        else cold
            Z->>Z: run rustc, store artifact
            Z-->>W: artifact
        end
        W-->>C: emit artifact
    end
    C-->>D: ✅ tests
```

**Testing strategy, in one line:** use `soldr ci-test` — it requires at least one library under `[workspace.metadata.dylint]`; a repo without Dylint libraries runs `soldr cargo test --workspace` instead. A hand-rolled `fmt && clippy && nextest && --doc` sequence recompiles the same crates several times and drifts from what CI runs. `soldr ci-test --explain-plan --format json` shows the DAG without compiling; `--no-run --target <triple>` writes a nextest archive for replay on the target.

---

## Step 9 — Wire GitHub Actions

One entrypoint, an install-nothing precheck, and Dell-first routing with hosted fail-open:

```mermaid
flowchart TB
    e(["pull_request · push:main · merge_group"]) --> sel{"select-pool"}
    sel -->|"lease"| dell["🖥️ Dell pool<br/>node-local soldr + zccache"]
    sel -.->|"fork / outage"| hosted["☁️ ubuntu-24.04"]
    dell --> pre["precheck<br/><i>installs nothing</i>"]
    hosted --> pre
    pre --> lint["lint · soldr lint rust --check"]
    pre --> test["test · soldr cargo test"]
    lint --> gate(["CI OK"])
    test --> gate
    style sel fill:#1f6feb,color:#fff
    style pre fill:#dea584,color:#000
    style gate fill:#2ea44f,color:#fff
```

The job skeleton (full file in [`snippets/ci.yml`](snippets/ci.yml)):

```yaml
on:
  pull_request:
  push: { branches: [main] }
  merge_group:
permissions: { contents: read }
jobs:
  select-pool:
    runs-on: ${{ vars.FORGE_QUICK_LABELS != '' && fromJSON(vars.FORGE_QUICK_LABELS) || 'ubuntu-24.04' }}
    timeout-minutes: 2
    permissions: { contents: read, id-token: write }
    outputs: { runs-on: ${{ steps.pool.outputs.runs-on }} }
    steps:
      - id: pool
        uses: forge-ci/ci.yml/actions/pool-select@<40-hex-sha>
        with:
          labels: ${{ vars.FORGE_POOL_LABELS }}
          onboarded-labels: ${{ vars.FORGE_POOL_LABELS }}
          fallback: ubuntu-24.04
  lint:
    needs: [select-pool, precheck]
    runs-on: ${{ fromJSON(needs.select-pool.outputs.runs-on) }}
    steps:
      - uses: actions/checkout@<40-hex-sha>
      - uses: forge-ci/setup-soldr@v0
        with: { cache: true }
      - run: soldr lint rust --check
```

Policy notes that bite in practice:

| Rule | Requirement |
| --- | --- |
| `GEN-001` / `GEN-008` | **One** PR entrypoint workflow. Matrix/packaging work gets its own workflow, never a second gate. |
| `GEN-002` | The first job installs nothing (`ubuntu-24.04` ships python3 + yq). |
| `GEN-034` | Pool routing via `actions/pool-select` with `min-idle ≤ 4`; bypasses need both `bypass-reason` and an RFC 3339 `bypass-until`. |
| `RUST-034` / `GATE-016` | `soldr lint` is the single lint engine and never runs under local workflow replay. |
| `CACHE-041` | Large inter-job handoffs (cross-built bundles, `zstd -9` nextest archives) stream through `artifacts.forge-ci.com` with fail-open `actions/upload-artifact@v4`. Never put linked tests, nextest archives, wheels, or `target/` trees in Actions Cache (`CACHE-007`, `CACHE-008`). |
| `GEN-036` | Fail-fast gates heavy matrices; classify exits as `ok` / `command_failed` / `worker_fault`. |
| `GEN-021` | A default-branch push may skip a required job only through **verified reuse** — never a blanket `if:` or a deleted `push:` trigger. |

---

## Step 10 — Adopt the `ci.toml` contract

`ci.toml` schema 3 is the machine-checkable contract: it never generates YAML, it **bounds** what the YAML may do and decides what each run selects. `ci_lint` (stdlib-only Python, pinned by the `linter` key) checks it in the install-nothing precheck.

```toml
schema  = 3
profile = "rust-cli"        # rust-cli · rust-bin-app · rust-library · rust-pypi-app · cpp-rust-library
linter  = "forge-ci/ci.yml@<40-hex-sha>"   # MUST equal the workflow's pinned .ci-lint checkout (CT-004)

[platforms]
linux-x64 = { target = "x86_64-unknown-linux-gnu", runs-on = "ubuntu-24.04", group = "linux" }

[suites]
unit = { run = "soldr cargo test --workspace", required = true }

[flow.pr]
platforms = ["linux-x64"]
suites    = ["unit"]

[flow.main]
extends = "pr"
cache   = "write"
```

Canonical, complete examples to copy from:

- **[`examples/rust-pypi-app/ci.toml`](https://github.com/forge-ci/ci.yml/blob/main/examples/rust-pypi-app/ci.toml)** — every table, with the reasoning inline.
- **[`zackees/template-python-rust-cmd/ci.toml`](https://github.com/zackees/template-python-rust-cmd/blob/main/ci.toml)** — the reference repository (`ci.yml#6`), including the `ci_lint` precheck job in its workflow.
- **[`forge-ci/soldr/ci.toml`](https://github.com/forge-ci/soldr/blob/main/ci.toml)** — a large pure-Rust repository's contract.

Run it locally before pushing:

```bash
git clone https://github.com/forge-ci/ci.yml /tmp/ci-lint
PYTHONPATH=/tmp/ci-lint python3 -P -m ci_lint precheck --repo .
```

> [!WARNING]
> `ci_lint` precheck is strict (`CT-001`..`CT-003`): unknown keys, wrong types, and dangling references all fail. A finding is resolved by fixing the repo, updating policy, or recording a **scoped, expiring** `[[exceptions]]` entry with rule, path, reason, issue URL and expiry date.

---

## Step 11 — Merge queue, verified reuse, cache lineage

```mermaid
flowchart LR
    main[("main<br/><i>cache writer</i>")]
    subgraph branches["feature branches"]
        f1["feat-a"]
        f2["feat-b"]
    end
    f1 -->|"restore lineage:<br/>own branch → PR base → main"| main
    f2 -->|"restore lineage"| main
    f1 -.->|"branch-local save<br/><i>push only, not pull_request</i>"| f1
    main --> mq["merge queue<br/><i>CI OK on merge commit</i>"]
    mq -->|"byte-identical tree + green proving run"| reuse["verified reuse<br/>may skip the fast lane<br/><i>GEN-021</i>"]
    style main fill:#8957e5,color:#fff
    style reuse fill:#2ea44f,color:#fff
```

- Heavy cache-producing CI runs on **branch pushes**, not `pull_request`, so each feature branch gets one useful lineage instead of a duplicate merge-ref one.
- A default-branch push may skip a required job only when one merged PR already proved a byte-identical tree — `[reuse.default-branch] mode = "enforce"`, `required-jobs = "plan"`, `max-age-hours`.
- `dylint` and platform lanes keep running on every `main` push: they are the cache writers, and skipping them pays back the saving many times over.

---

## The nine-item readiness checklist

From [`docs/forge-ci-readiness.md`](https://github.com/forge-ci/ci.yml/blob/main/docs/forge-ci-readiness.md) — apply in one pass:

| # | Requirement | Exact file / setting | Rule |
| --- | --- | --- | --- |
| 1 | Declare targets and lint steps once | `Cargo.toml`: `[workspace.metadata.soldr]`, `[...soldr.lint]`, `[...dylint]` | `RUST-034` |
| 2 | One lint command everywhere | `soldr lint rust --check` | `RUST-034` |
| 3 | Pin the fleet stable toolchain | `rust-toolchain.toml`: `channel = "1.98.1"` | `RUST-035` |
| 4 | Canonical dependency profile block | `[profile.dev.package."*"]`, `[profile.test.package."*"]`; no global `--cfg` rustflags | `RUST-035` |
| 5 | Pin `setup-soldr` `v0.9.65+` (or `@v0`), threads uncapped | workflow; no global `NEXTEST_TEST_THREADS=1` | `RUST-034`, `RUST-035` |
| 6 | Route eligible Linux jobs Dell-first | `forge-ci/ci.yml/actions/pool-select` | `GEN-034` |
| 7 | Stream large inter-job handoffs | `artifacts.forge-ci.com` + `zstd -9` + fail-open fallback | `CACHE-041` |
| 8 | Respect RO base invariants; drop redundant caches | never mutate `nodeSoldrRoot`; omit `dylint-output`/`cook`/PR-delta Actions caches | `RUST-035`, `CACHE-042` |
| 9 | Fail-fast gate + `outcome_kind` | precheck before matrices; `ok`/`command_failed`/`worker_fault` | `GEN-036` |

---

## Reference implementations

| Repository | What it is | Use it when |
| --- | --- | --- |
| **[zackees/template-python-rust-cmd](https://github.com/zackees/template-python-rust-cmd)** | The canonical reference repository built in `ci.yml#6`: Python+Rust amalgam, `ci.toml` schema 3, `ci_lint` precheck, Dylint library, wheel + CLI smoke, platform lanes, cache families | You want **everything**, including the Python packaging layer. **This is the template the policy points at.** |
| **[sumnermichaelsmith/soldr-rust-demo](https://github.com/sumnermichaelsmith/soldr-rust-demo)** | Minimal pure-Rust workspace: pinned toolchain, profiles, lint manifest, install-nothing precheck, Dell-first gate | You want the **Rust-only** core with nothing to delete. |
| **[forge-ci/soldr](https://github.com/forge-ci/soldr)** | The tool itself; a large pure-Rust repo whose `Cargo.toml` manifest and `ci.toml` are the upstream source of this pattern | You are debugging the cache/lint behaviour itself. |
| **[forge-ci/zccache](https://github.com/forge-ci/zccache)** | Second large Rust repo aligned to the same manifest | Compare two manifests that share cache keys. |

> [!TIP]
> Read the reference template's `.github/workflows/ci.yml` next to its `ci.toml`. Every YAML decision should be derivable from the contract — that is the whole design.

---

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `soldr: command not found` | `uv` installed into a non-PATH location, or shell not reloaded | `uv tool update-shell`, reopen the terminal |
| `error[E0463]: can't find crate for core/std` | cross target not provisioned | declare it in `rust-toolchain.toml` `[toolchain].targets`, or `soldr rustup target add <triple>` |
| Cache hits near zero locally | different toolchain/profile/flags than the cache writer | align Step 4–5 exactly; run `soldr doctor` |
| `soldr lint` proposes a default target set | manifest missing | add `[workspace.metadata.soldr]` and `[...soldr.lint]` |
| CI lint job runs 25 min then fails | no fail-fast precheck | add the install-nothing precheck and gate compile jobs on it |
| `ci_lint` precheck fails on `CT-004` | `ci.toml` `linter` pin ≠ workflow `.ci-lint` checkout ref | make both the same 40-hex SHA |
| Actions cache thrash / `10 GiB` cap | hosted-only cache strategy on a pooled repo | route Dell-first (`pool-select`); drop redundant Action caches (`CACHE-042`) |
| `workspace root manifest ... does not exist` on replay | nextest archive needs the project source | pass `--workspace-remap <checkout>` |

---

## Rule index

| Family | Where the rules live |
| --- | --- |
| `CT-*` (contract) | [`docs/ci-toml.md`](https://github.com/forge-ci/ci.yml/blob/main/docs/ci-toml.md) |
| `GEN-*` (general) | [`docs/policy-general.md`](https://github.com/forge-ci/ci.yml/blob/main/docs/policy-general.md) |
| `RUST-*` (Rust) | [`docs/policy-rust.md`](https://github.com/forge-ci/ci.yml/blob/main/docs/policy-rust.md) |
| `CACHE-*` (cache) | [`docs/policy-general.md`](https://github.com/forge-ci/ci.yml/blob/main/docs/policy-general.md), [`docs/artifact-cache.md`](https://github.com/forge-ci/ci.yml/blob/main/docs/artifact-cache.md) |
| Readiness contract | [`docs/forge-ci-readiness.md`](https://github.com/forge-ci/ci.yml/blob/main/docs/forge-ci-readiness.md) |
| Attestations | [`docs/ci-attestations.md`](https://github.com/forge-ci/ci.yml/blob/main/docs/ci-attestations.md) |

<div align="center">

---

*Playbook maintained against `forge-ci/ci.yml` policy, December 2026. Snippets are unlicensed facts about a public policy; copy freely.*

</div>
