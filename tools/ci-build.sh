#!/bin/bash
# The whole build, as CI runs it (LinDeck's .github/workflows/image.yml, on GitHub's ubuntu-24.04-arm):
# the build container, the packages, the image, its tests, and the archive's parts and image.json
# copied to OUTPUT_DIR.
# Usage: ci-build.sh LINDECK_CHECKOUT OUTPUT_DIR
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
LINDECK=$(cd "${1:?LinDeck checkout}" && pwd)
OUT=$(realpath -m "${2:?output directory}")
echo "== Build container"
"$ROOT/tools/make-builder.sh"
echo "== Packages"
"$ROOT/tools/container.sh" tools/build-packages.sh
echo "== Image"
LINDECK=$LINDECK "$ROOT/tools/container.sh" --root tools/build-image.sh /work/lindeck-distro /work/output
echo "== Tests"
"$ROOT/tests/run.sh" --reimport
docker rmi lindeck-os-go-test lindeck-os-go:test >/dev/null 2>&1 || true
echo "== Archive"
rm -rf "$OUT" "$OUT.fetch"
mkdir -p "$OUT.fetch"
"$ROOT/tools/container.sh" --fetch output "$OUT.fetch"
mv "$OUT.fetch/output" "$OUT"
rm -rf "$OUT.fetch"
ls -l "$OUT"
