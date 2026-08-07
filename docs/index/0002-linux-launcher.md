---
title: Linux packaging path (.deb + systemd --user)
tags: [packaging, distribution, linux]
timestamp: "2026-08-07"
---

## What

Second, independent beta packaging path, `pkg-linux/`, alongside the existing macOS
`.pkg` (`pkg/`) — neither replaces the other. `pkg-linux/build-deb.sh <version> [arch]`
cross-compiles the three daemons (`GOOS=linux`, works from macOS or Linux since the
default build has zero cgo) and produces `kern-ia_<version>_<arch>.deb`.

## Why a separate path, not a shared one

Correction mid-session: I had assumed the beta target platform from the dev machine
(macOS) without asking. The project owner's correction: beta testers run both macOS and
Linux, and "la version la plus fonctionnelle est sur Linux." `.pkg`/LaunchAgents and
`.deb`/systemd `--user` share no mechanism (different init systems, different install
locations, different secret-provisioning story), so this is genuinely two packages, not
one templated across platforms.

## Design differences from the macOS `.pkg`

- **Root/user split is explicit, not implicit.** `dpkg`'s `postinst` runs as root and
  only ever touches `/opt/kern-ia` (the static payload) and
  `/usr/lib/systemd/user/*.service` (unit *files*, not enabled units). All per-user state
  (tokens, data dirs, the `kern-ui` account, and actually enabling+starting the units)
  happens in `kern-ia-setup`, a script installed to `/usr/bin` that the **user** runs
  once, as themselves — never as root, since `systemctl --user` units run as the invoking
  user and a root-owned `~/.config/kern-ia` would make no sense. The macOS `postinstall`
  fakes this split with `sudo -u "$CONSOLE_USER"`, detecting the console user from
  `/dev/console` — Linux packages don't get a reliable equivalent of "who's installing
  this" inside `postinst`, so splitting the script in two is more honest than guessing.
- **Same working-directory bug, same fix.** Skills declare relative script paths
  (`skills/greeting/tool.py`), resolved against the daemon's own cwd — the systemd units
  set `WorkingDirectory=/opt/kern-ia`, mirroring the macOS LaunchAgent's equivalent fix
  (found and fixed there first, during dev-launcher verification, before this Linux path
  was even started — see `dev-launch.command`'s comment on the same bug).

## Verified for real (2026-08-07)

No native Linux machine available — used `colima`/`docker` to get a real Debian arm64
container instead. Built `kern-ia_0.0.1_arm64.deb` with a real `dpkg-deb` inside the
container, installed it with `dpkg -i` (real dependency/postinst execution, not a dry
run), ran `kern-ia-setup`'s token-generation and `kern-ui useradd` steps as a non-root
user, started all three daemons directly with the generated `~/.config/kern-ia/env`,
logged in over HTTP, and dispatched the `greeting` skill through the full stack — real
response back (`"Bonjour, linux deb real test !"`), including a real `python3`
dependency failure caught and fixed by installing `python3` in the container (exactly
what `postinst`'s prerequisite warning is meant to flag).

**Not verified**: the `systemctl --user enable --now` step itself. A bare
`debian:bookworm` container has no init/dbus session (`PID 1` was `sleep infinity`, not
`systemd`) — `systemctl --user status` fails with "Failed to connect to bus: No medium
found" regardless of packaging correctness. Needs a systemd-capable container image
(e.g. `jrei/systemd-debian`) or a real machine/VM to close this gap.

## What's coming

Same list as the macOS `.pkg`'s "What's not in the `.pkg` yet" — Python/Tesseract
bundling, `kern-agent-cli`/`kern-link`/`kern-notify`/`kern-exec`/`kern-firewall`
extensions — applies identically here, not duplicated per-platform.
