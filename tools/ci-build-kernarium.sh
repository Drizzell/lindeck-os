#!/bin/bash
# The Kernarium image's whole build, as CI runs it (.github/workflows/kernarium-image.yml, on GitHub's
# ubuntu-24.04-arm): the build container, the packages, the image, copied to OUTPUT_DIR.
# Usage: ci-build-kernarium.sh OUTPUT_DIR
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=$(realpath -m "${1:?output directory}")
echo "== Build container"
"$ROOT/tools/make-builder.sh"
echo "== Packages"
"$ROOT/tools/container.sh" tools/build-packages.sh
echo "== Image"
"$ROOT/tools/container.sh" --root tools/build-kernarium-image.sh /work/output-kernarium
echo "== Output"
rm -rf "$OUT" "$OUT.fetch"
mkdir -p "$OUT.fetch"
"$ROOT/tools/container.sh" --fetch output-kernarium "$OUT.fetch"
mv "$OUT.fetch/output-kernarium" "$OUT"
rm -rf "$OUT.fetch"
ls -l "$OUT"
