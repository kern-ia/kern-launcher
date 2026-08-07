---
title: kern-launcher bootstrap — dev launcher + beta .pkg
tags: [packaging, distribution, dev-experience]
timestamp: "2026-08-07"
---

## What

New repo, `kern-ia` org, sibling of `Kern-Orch`/`Kern-UI`/`kern-memory`. Two deliverables:
a one-click dev launcher (`make dev`) and a repeatable `.pkg` build for beta testers
(`make pkg VERSION=x.y.z`), both wiring the three daemons together (env vars, generated
local tokens, data dirs) without touching any of their own repos.

## Why a new repo, not folded into Kern-Orch

Kern-Orch is a product repo with its own release rhythm; packaging/distribution tooling
has a different one (versions of the whole stack, not of one daemon) and touches every
repo equally — putting it in one product repo would make that repo look like the
authoritative "hub" for the other two, which it isn't. Confirmed with the project owner
before starting (2026-08-07).

## Corrections found during investigation, before writing any script

- **No local `claude` CLI dependency exists in the code.** `KERN_AGENT_CLI` (Kern-Orch)
  is a generic adapter path, and the intended adapter is `kern-agent-cli` — a binary that
  doesn't exist yet (draft spec only, `kern-agent-cli-SPEC.md`, blocked on kern-link's
  owner agreeing where it lives). `kern-link`'s own `pi-ai` CLI does not speak the
  JSON-lines protocol Kern-Orch's `Subprocess` runner expects (checked: zero matches for
  `node_id`/`NodeID` anywhere in `kern-link`). **Decision (confirmed with project owner,
  2026-08-07): ship this launcher with agents in Stub mode for the mid-August demo.**
  `kern-link`'s binary is still built (`bin/pi-ai`) so provider credentials can be set up
  ahead of the adapter existing, but `KERN_AGENT_CLI` is deliberately left unset.
- **NER/onnx is off by default** in both `Kern-Orch` and `kern-memory` (`-tags onnx`
  opt-in, zero cgo otherwise) — never a default-build requirement, never bundled.
- `kern-exec`/`kern-firewall` are both scoped around sandboxing/proxying *real* provider
  calls — with agents in Stub mode, wiring either in now would sandbox/proxy nothing.
  Deferred until `kern-agent-cli` exists and Kern-Orch makes real calls.

## What's built

- `scripts/build-all.sh` — builds `kern-memory`, `kern-orch`, `kern-ui` (mtime-skip
  unchanged ones), optionally `kern-link`'s `pi-ai` and `kern-notify` if those sibling
  repos are present.
- `scripts/dev-launch.command` / `dev-stop.command` — full dev launch: local tokens
  generated once, first-run `kern-ui useradd`, all daemons wired and started, browser
  opened. `kern-notify` starts only if `data/.env.notify` (Telegram credentials) exists —
  never generated, a real secret has to come from the user.
- `pkg/build-pkg.sh` — `pkgbuild` + `productbuild`, one `.pkg` per version, three
  daemons only for v1. `postinstall` creates per-user `LaunchAgents`
  (`~/Library/LaunchAgents/com.kern-ia.*.plist`) and local tokens under
  `~/Library/Application Support/KernIA`.

## What's coming

- `kern-agent-cli` itself — not this repo's to build (see Kern-Orch/kern-link boundary
  above); once it exists, wiring it into the launcher is a one-line env var addition
  (documented in README).
- `kern-exec`/`kern-firewall` in the launcher, once there's a real provider call to
  sandbox/proxy.
- Bundling Python/Tesseract into the `.pkg` (currently a documented prerequisite,
  `preinstall` warns rather than installs).
- A real Developer ID signing identity — the `.pkg` is unsigned today (0 identities
  installed on the build machine), documented as a known Gatekeeper-friction gap in the
  installer's own readme pane, not silently worked around.
