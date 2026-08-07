# kern-launcher

**kern-launcher turns "build and wire three Go daemons by hand" into two things: a
one-click dev launcher, and a repeatable `.pkg` build for beta testers.**

It builds nothing new — `kern-orch`, `Kern-UI`, and `kern-memory` are unchanged. This repo
only knows how to build, wire (env vars, tokens), launch, and package them together.

## Assumed layout

`kern-launcher` expects to sit as a sibling of the other `kern-*` repos:

```
SERENIS_PROJET/
  Kern-Orch/
  Kern-UI/
  kern-memory/
  kern-link/      (optional)
  kern-notify/     (optional)
  kern-launcher/    (this repo)
```

Override with `KERN_ORCH_REPO`/`KERN_UI_REPO`/`KERN_MEMORY_REPO`/`KERN_LINK_REPO`/
`KERN_NOTIFY_REPO` env vars if your checkout layout differs.

## Dev: one-click launch

```sh
make dev      # or: double-click scripts/dev-launch.command in Finder
```

Builds `kern-memory`, `kern-orch`, and `kern-ui` (skips a binary if its source hasn't
changed since the last build), generates local dev tokens once (`data/.token-*`, never
committed), creates your first `kern-ui` account on first run, launches all three wired
together, and opens `http://127.0.0.1:7777`.

```sh
make stop     # or: scripts/dev-stop.command
```

### Optional: kern-notify (Telegram relay)

Off by default — a Telegram bot token is a real secret, never generated or guessed by
this repo. To enable it, create `data/.env.notify`:

```sh
TELEGRAM_BOT_TOKEN=...
TELEGRAM_CHAT_ID=...
```

`dev-launch.command` then builds `kern-notify`, creates a dedicated `kern-notify` bot
account in `kern-ui` (password generated once, stored alongside the other tokens), and
starts it. Skipped silently if the file or either variable is missing.

### Known gap: agents run in Stub mode

`kern-orch` picks a real multi-provider LLM adapter via `KERN_AGENT_CLI`, or falls back to
a deterministic **Stub** (fake responses) when it's unset. That adapter —
`kern-agent-cli` — **doesn't exist yet**: it's a draft spec
(`../kern-agent-cli-SPEC.md`) with open design questions, blocked on kern-link's owner
agreeing where it should live. `kern-link`'s own CLI (`pi-ai`) does not speak the
JSON-lines protocol `kern-orch` expects, so it cannot be pointed at directly.

`kern-launcher` builds `kern-link`'s `pi-ai` binary (`bin/pi-ai`) so provider credentials
can be set up ahead of time, but does **not** set `KERN_AGENT_CLI` — every demo run today
uses Stub mode. Once `kern-agent-cli` exists, wiring it in is a one-line addition to
`dev-launch.command` (export `KERN_AGENT_CLI=$LAUNCHER_ROOT/bin/kern-agent-cli` before
starting `kern-orch`).

## Beta: build a `.pkg`

```sh
make pkg VERSION=0.1.0
# or: pkg/build-pkg.sh 0.1.0
```

Produces `KernIA-<version>.pkg` in the repo root. One `.pkg` per version — bump the
version, rerun the same command; that's the whole release process.

**v1 scope**: bundles `kern-memory`, `kern-orch`, `kern-ui` only. `kern-link`/
`kern-notify` stay dev-only opt-ins for now (see "What's not in the `.pkg` yet" below).

Installing runs the three daemons as user-level LaunchAgents
(`~/Library/LaunchAgents/com.kern-ia.*.plist`, `RunAtLoad` + `KeepAlive`) under
`/usr/local/kern-ia`, with data and generated tokens under
`~/Library/Application Support/KernIA`. A Terminal window opens on first install to
create your first `kern-ui` account (password can't be passed through the installer —
`kern-ui useradd` reads it from stdin, on purpose, to avoid it ending up in shell history
or a process list).

### Unsigned — real constraint, not an oversight

No Apple Developer ID certificate is installed on this machine
(`security find-identity -v -p codesigning` → 0 identities). The `.pkg` is unsigned;
Gatekeeper will warn on another Mac. Documented in the installer's readme pane
(`pkg/resources/readme.txt`): right-click → Open the first time, or
`xattr -d com.apple.quarantine /usr/local/kern-ia/bin/*`. Getting a real Developer ID
certificate (Apple Developer Program enrollment) is a separate decision for before a
wider release than this beta — not solved here.

### What's not in the `.pkg` yet

- **`python3`/`tesseract`** (needed only for `courtage-extraction`'s OCR path):
  `preinstall` warns if missing rather than installing them — bundling a Python runtime
  and Tesseract inside a `.pkg` is real, separate work, deferred to keep this first
  package about the convention, not about vendoring every dependency.
- **Ollama + the embedding model** (`kern-memory`'s semantic layer) and the **ONNX NER
  model** (person-name masking): both already opt-in in the daemons themselves — never
  installed by this `.pkg`, matching how they work in dev.
- **`kern-link`/`kern-agent-cli`, `kern-notify`, `kern-exec`, `kern-firewall`**: real
  extensions, each following the same pattern already established here (build step in
  `scripts/build-all.sh`, env block + LaunchAgent in `pkg/scripts/postinstall`) — not
  added to the `.pkg` yet because `kern-agent-cli` doesn't exist (see "Known gap" above),
  which makes `kern-exec`/`kern-firewall` (both scoped around sandboxing/proxying *real*
  provider calls) premature, and `kern-notify` a real but separate scope decision for a
  beta build (it needs a Telegram bot token per install, not something to generate).

## Repo layout

- `scripts/` — dev path: `lib.sh` (shared helpers: repo path resolution, token
  generation, port polling), `build-all.sh`, `dev-launch.command`, `dev-stop.command`,
  `check-prereqs.sh`.
- `pkg/` — beta path: `build-pkg.sh`, `scripts/{preinstall,postinstall}`,
  `distribution.xml.template`, `resources/readme.txt`.
- `docs/index/` — OKF fiches, same convention as every other `kern-*` repo.

## Tests

There is no application logic here to unit-test — this repo is build/launch
orchestration over shell and `pkgbuild`/`productbuild`. Verification is end-to-end: run
`make dev` from a clean sibling checkout and confirm all three daemons come up and a real
chat round-trips; build and install a `.pkg` and confirm the same.
