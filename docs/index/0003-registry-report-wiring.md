---
title: Wire the skills-catalogue push (kern-orch -> kern-ui) so the Grimoire isn't empty
tags: [bugfix, registry, dev-launcher, pkg, pkg-linux]
timestamp: "2026-08-07"
---

## What broke

Reported by the project owner after using the running dev launcher: kern-ui's Grimoire
(skills/agents roster) was empty even though kern-orch had real skills loaded. Root
cause: kern-orch does not expose the catalogue for kern-ui to pull — it **pushes** it,
once, at its own startup, via `KERN_REGISTRY_REPORT_URL`/`KERN_SINK_TOKEN`
(`POST /api/v1/registry` on kern-ui, guarded by `requireProducer`, the same token as
`KERN_UI_TOKEN`). None of `dev-launch.command`, the macOS `postinstall`, or the Linux
`kern-ia-setup` ever set those variables, so the push never happened, on any of the three
paths this repo builds.

## Second bug found while fixing the first

Wiring the env vars alone still left the catalogue empty. `kern-orch serve` publishes
**once, at its own startup** (`internal/cmd/serve.go`, intentional — "a dead sink must
never stop the server from listening", so it does not retry). The launcher starts
kern-orch *before* kern-ui is listening (memory, then orch, then ui), so that first,
only push always hit a closed port — `connection refused` in the log, silently ignored
per the design above. Fixed by calling `kern-orch publish-skills` (an existing standalone
command, exists for exactly this: "so a sink can be fed without launching a graph
first") once, explicitly, after all three daemons are confirmed up in all three paths —
`dev-launch.command`, `pkg/scripts/postinstall` (after `launchctl load`, since
LaunchAgents have no load-order guarantee either), and `pkg-linux/kern-ia-setup` (after
`systemctl --user enable --now`, same reasoning — `After=`/`Wants=` only orders start
attempts, not readiness).

## A red herring along the way

While debugging on macOS, a first symptom (`sink answered 401 Unauthorized`) looked like
a token mismatch, but was actually cross-talk from a leftover `colima`/`docker`
port-forward (from an earlier `.deb` demo container, `-p 7777:7777`) still bound to
`*:7777` and colliding with the local `kern-ui` on the same port. Removing the stale
container resolved it before the real (connection-refused/ordering) bug was found —
recorded so a future debugging session doesn't chase the same false lead: a `401` from
this sink specifically means a live process answered and rejected the token, which is a
different failure mode than the ordering bug above (`connection refused`).

## Verified for real

macOS: `curl` against `/api/v1/registry` after `make dev` returns all 9 real skills
(`community-management-agency`, `community-management-agency-auto`, `courtage-banques`,
`courtage-extraction`, `crm-dashboard`, `greeting`, `heartbeat`, `planner`,
`prospection`) with correct `kind` (`agent`/`tool`) for each.
