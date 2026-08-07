#!/usr/bin/env bash
# Builds one KernIA-<version>.pkg. Usage: pkg/build-pkg.sh 0.1.0
#
# v1 scope: kern-memory, kern-orch, Kern-UI only (the three daemons needed for a working
# stack). kern-link/kern-notify stay dev-only opt-ins for now — see README "What's not
# in the .pkg yet" for why. Unsigned: no Apple Developer identity is installed on this
# machine (`security find-identity -v -p codesigning` -> 0 identities). Beta testers must
# right-click -> Open the first time (documented in the installer's readme pane).
set -euo pipefail
LAUNCHER_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$LAUNCHER_ROOT"
source scripts/lib.sh
resolve_repo_paths

VERSION="${1:?usage: build-pkg.sh <version>, e.g. 0.1.0}"
BUILD_DIR="$LAUNCHER_ROOT/pkg/build"
PAYLOAD_ROOT="$BUILD_DIR/payload/usr/local/kern-ia"
OUT="$LAUNCHER_ROOT/KernIA-$VERSION.pkg"

rm -rf "$BUILD_DIR"
mkdir -p "$PAYLOAD_ROOT/bin" "$BUILD_DIR/component-pkgs"

bash scripts/build-all.sh --force

cp bin/kern-memory bin/kern-orch bin/kern-ui "$PAYLOAD_ROOT/bin/"
rsync -a --exclude='__pycache__' --exclude='.pytest_cache' --exclude='._*' \
  --exclude='*_test.py' --exclude='.DS_Store' \
  "$KERN_ORCH_REPO/skills/" "$PAYLOAD_ROOT/skills/"
rsync -a --exclude='._*' --exclude='.DS_Store' web-dist/ "$PAYLOAD_ROOT/web-dist/"

pkgbuild \
  --root "$BUILD_DIR/payload" \
  --identifier com.kern-ia.stack \
  --version "$VERSION" \
  --scripts pkg/scripts \
  --install-location / \
  "$BUILD_DIR/component-pkgs/KernIA-stack.pkg"

sed "s/__VERSION__/$VERSION/" pkg/distribution.xml.template > "$BUILD_DIR/distribution.xml"

productbuild \
  --distribution "$BUILD_DIR/distribution.xml" \
  --package-path "$BUILD_DIR/component-pkgs" \
  --resources pkg/resources \
  "$OUT"

echo "built (unsigned): $OUT"
echo "beta testers: right-click -> Open the first time (Gatekeeper — no Developer ID cert installed yet)"
