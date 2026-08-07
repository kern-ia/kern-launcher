#!/usr/bin/env bash
# Builds one kern-ia_<version>_<arch>.deb. Usage: pkg-linux/build-deb.sh 0.0.1 [amd64|arm64]
#
# Cross-compiles from this machine (default build has zero cgo for all three daemons —
# onnx/NER is opt-in only, see README) so this works from macOS or Linux alike.
set -euo pipefail
LAUNCHER_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$LAUNCHER_ROOT"
source scripts/lib.sh
resolve_repo_paths

VERSION="${1:?usage: build-deb.sh <version> [amd64|arm64]}"
ARCH="${2:-amd64}"
GOARCH="$ARCH"

BUILD_DIR="$LAUNCHER_ROOT/pkg-linux/build"
PKG_ROOT="$BUILD_DIR/kern-ia_${VERSION}_${ARCH}"
OUT="$LAUNCHER_ROOT/kern-ia_${VERSION}_${ARCH}.deb"

rm -rf "$BUILD_DIR"
mkdir -p "$PKG_ROOT/DEBIAN" \
  "$PKG_ROOT/opt/kern-ia/bin" \
  "$PKG_ROOT/usr/bin" \
  "$PKG_ROOT/usr/lib/systemd/user"

echo "cross-compiling for linux/$GOARCH..."
(cd "$KERN_MEMORY_REPO" && CGO_ENABLED=0 GOOS=linux GOARCH="$GOARCH" \
  go build -o "$PKG_ROOT/opt/kern-ia/bin/kern-memory" ./cmd/kern-memory)
(cd "$KERN_ORCH_REPO" && CGO_ENABLED=0 GOOS=linux GOARCH="$GOARCH" \
  go build -o "$PKG_ROOT/opt/kern-ia/bin/kern-orch" .)
(cd "$KERN_UI_REPO" && npm --prefix web run build && CGO_ENABLED=0 GOOS=linux GOARCH="$GOARCH" \
  go build -o "$PKG_ROOT/opt/kern-ia/bin/kern-ui" ./cmd/kern-ui)

rsync -a --exclude='__pycache__' --exclude='.pytest_cache' --exclude='._*' \
  --exclude='*_test.py' --exclude='.DS_Store' \
  "$KERN_ORCH_REPO/skills/" "$PKG_ROOT/opt/kern-ia/skills/"
rsync -a --exclude='._*' --exclude='.DS_Store' \
  "$KERN_UI_REPO/internal/httpapi/dist/" "$PKG_ROOT/opt/kern-ia/web-dist/"

cp pkg-linux/kern-ia-setup "$PKG_ROOT/usr/bin/kern-ia-setup"
chmod 755 "$PKG_ROOT/usr/bin/kern-ia-setup"
cp pkg-linux/systemd/*.service "$PKG_ROOT/usr/lib/systemd/user/"

sed -e "s/__VERSION__/$VERSION/" -e "s/__ARCH__/$ARCH/" \
  pkg-linux/debian/control.template > "$PKG_ROOT/DEBIAN/control"
cp pkg-linux/debian/postinst "$PKG_ROOT/DEBIAN/postinst"
cp pkg-linux/debian/prerm "$PKG_ROOT/DEBIAN/prerm"
chmod 755 "$PKG_ROOT/DEBIAN/postinst" "$PKG_ROOT/DEBIAN/prerm"

if command -v dpkg-deb >/dev/null 2>&1; then
  dpkg-deb --build --root-owner-group "$PKG_ROOT" "$OUT"
  echo "built: $OUT"
else
  echo "dpkg-deb not found on this machine — staged package tree left at $PKG_ROOT"
  echo "build it on/via a Linux host: dpkg-deb --build --root-owner-group '$PKG_ROOT' '$OUT'"
fi
