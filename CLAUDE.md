# CLAUDE.md — kern-launcher

## Context

The Kern IA stack is three independently-versioned Go daemons — `kern-orch`, `Kern-UI`,
`kern-memory` — that must find each other over HTTP with matching bearer tokens, plus
optional Python/Tesseract OCR skills and an optional ONNX NER model. None of those repos
contains a cross-repo "run everything" script, and packaging one inside any single
product repo would mix orchestration/distribution tooling into that repo's own history.

`kern-launcher` is that missing piece: a small, dedicated repo that turns "build and wire
three daemons by hand" into two things — a one-click dev launcher, and a repeatable
`.pkg` build for beta testers. It is tooling, not a product repo: it produces no library
other bricks import, and nothing here should ever become a runtime dependency of
`kern-orch`, `Kern-UI`, or `kern-memory`.

## Layout

- `scripts/` — the dev path: build the three binaries, wire env vars, launch/stop them.
- `pkg/` — the beta path: stage a payload, build a `.pkg` via `pkgbuild`/`productbuild`.
- `docs/index/` — OKF fiches, one per real decision made in this repo (same convention as
  every other `kern-*` repo).

## Assumed layout on disk

`kern-launcher` assumes it is a sibling directory of `Kern-Orch`, `Kern-UI`, and
`kern-memory` (same convention `Kern-Orch/go.mod`'s `replace ../Kern-Anon` already relies
on). Scripts resolve those paths relative to `kern-launcher`'s own parent directory —
never hardcoded to one machine's absolute path.

## Rules

- Code, comments, commit messages, and docs are in English — no exceptions, even though
  this is a French team (matches the convention every other `kern-*` repo is moving to).
- Never edit `Kern-Orch`, `Kern-UI`, or `kern-memory` from this repo. If a daemon needs a
  new env var or a new subcommand to be launchable, that change belongs in that daemon's
  own repo, not worked around here.
- Every local secret (dev tokens, beta tokens) is generated at first run, never
  committed, never hardcoded. `.env.dev` and anything under `data/` are gitignored.
- Git-flow: `main` ← `dev` ← `feature/*`, merge `--no-ff`, never commit directly to
  `main`/`dev`.
- One `.pkg` per version. `pkg/build-pkg.sh <version>` is the only supported way to cut
  one — don't hand-run `pkgbuild`/`productbuild` outside that script, or the convention
  drifts from what's documented.
