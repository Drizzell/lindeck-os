#!/bin/bash
# Builds LinDeck OS's system tree for LinDeck Go (image/, mkosi) from the packages of repo/aarch64
# (build-packages.sh) and Arch Linux ARM's repositories, and writes it as the installation export
# LinDeck Go downloads (as LinDeck's tools/image/build.sh did): lindeck-arch-image-<DATE>.tar.zst in parts
# of 1 GiB (.001, .002 and so on) and image.json (each part's file, size and SHA-256, the build date,
# LINDA's version). Runs as root on aarch64 Arch Linux or Arch Linux ARM with mkosi 25 or later.
# Usage: build-image.sh LINDECK_DISTRO OUTPUT_DIR
#   LINDECK_DISTRO: LinDeck's distro scripts (app/src/main/assets/distro of a LinDeck checkout).
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
DISTRO_SRC=$(realpath "${1:?LinDeck distro folder}")
OUT=$(realpath -m "${2:?output directory}")
DATE=$(date -u +%Y-%m-%d)
# The name of LinDeck's earlier images: every LinDeck version installs the image of "image-arch" by it.
NAME=lindeck-arch-image-$DATE.tar.zst
REPO=$ROOT/repo/aarch64
[ -f "$DISTRO_SRC/session-base.sh" ] || { echo "$DISTRO_SRC has no LinDeck distro scripts"; exit 1; }
[ -f "$REPO/lindeck-os.db.tar.zst" ] || { echo "No package repository at $REPO: run build-packages.sh"; exit 1; }
mkdir -p "$OUT"

echo "== mkosi"
cd "$ROOT/image"
mkosi --force --package-directory "$REPO" --build-sources "$DISTRO_SRC:lindeck-distro" build
TREE=$ROOT/image/lindeck-go-system
LINDA_VERSION=$(pacman -r "$TREE" -Q linda | cut -d' ' -f2)
echo "${NAME%.tar.zst}" >"$TREE/.lindeck-installed"
cat >"$TREE/etc/lindeck-image.json" <<JSON
{"distribution": "arch", "system": "lindeck-os", "built": "$DATE", "linda": "$LINDA_VERSION"}
JSON

echo "== Write the archive"
# A 128 MiB window (--long=27): the most zstd decoders accept without a setting of their own. Parts of
# 1 GiB: GitHub release assets are at most 2 GiB.
rm -f "$OUT/$NAME".[0-9][0-9][0-9]
python3 "$ROOT/tools/pack.py" "$TREE" | zstd -T0 -19 --long=27 -q |
	split -b 1G -d -a 3 --numeric-suffixes=1 - "$OUT/$NAME."
python3 - "$OUT" "$NAME" "$DATE" "$LINDA_VERSION" <<'PY'
import glob, hashlib, json, os, sys
out, name, date, linda = sys.argv[1:]
parts = []
for path in sorted(glob.glob(os.path.join(out, name + ".[0-9][0-9][0-9]"))):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            h.update(block)
    parts.append({"file": os.path.basename(path), "size": os.path.getsize(path), "sha256": h.hexdigest()})
if not parts:
    sys.exit("No archive parts")
info = {"parts": parts, "size": sum(p["size"] for p in parts), "built": date, "linda": linda}
with open(os.path.join(out, "image.json"), "w") as f:
    json.dump(info, f, indent=1)
print(json.dumps(info))
PY
