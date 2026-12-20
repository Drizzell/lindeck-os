#!/bin/bash
# Builds LinDeck OS for Kernarium (image-kernarium/, mkosi) from the packages of repo/aarch64
# (build-packages.sh) and Arch Linux ARM's repositories, and writes to OUTPUT_DIR:
#   lindeck.erofs      the system, an EROFS image (Zstandard) Kernarium boots read-only;
#   lindeck.imageboot  Kernarium's image boot policy for it: its init, data layout and disk size;
#   SHA256SUMS
# Copy lindeck.erofs and lindeck.imageboot into Kernarium's Documents together. Runs as root on
# aarch64 Arch Linux or Arch Linux ARM with mkosi 25 or later and erofs-utils.
# Usage: build-kernarium-image.sh OUTPUT_DIR
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=$(realpath -m "${1:?output directory}")
REPO=$ROOT/repo/aarch64
TREE=$ROOT/image-kernarium/lindeck-kernarium-system
[ -f "$REPO/lindeck-os.db.tar.zst" ] || { echo "No package repository at $REPO: run build-packages.sh"; exit 1; }
mkdir -p "$OUT"

echo "== mkosi"
cd "$ROOT/image-kernarium"
mkosi --force --package-directory "$REPO" build
LINDA_VERSION=$(pacman -r "$TREE" -Q linda | cut -d' ' -f2)
cat >"$TREE/etc/lindeck-image.json" <<JSON
{"distribution": "arch", "system": "lindeck-os", "target": "kernarium", "built": "$(date -u +%Y-%m-%d)", "linda": "$LINDA_VERSION"}
JSON

echo "== Checks"
fail() { echo "check failed: $*"; exit 1; }
[ -x "$TREE/usr/lib/lindeck-kernarium/init" ] || fail "no init"
[ -d "$TREE/usr/lib/lindeck-kernarium/root" ] || fail "no mount point for the new root"
[ "$(readlink "$TREE/usr/bin/init" || readlink "$TREE/usr/sbin/init" || true)" != "" ] || fail "no /sbin/init"
for f in usr/lib/systemd/systemd usr/bin/Xorg usr/bin/lightdm usr/bin/linda usr/bin/lindeck-wm \
	usr/bin/espeak-ng usr/bin/mkfs.ext4 usr/bin/e2fsck usr/bin/resize2fs usr/bin/pivot_root \
	usr/share/xsessions/lindeck-classic.desktop usr/lib/systemd/system/linda-keyd.service; do
	[ -e "$TREE/$f" ] || fail "missing /$f"
done
for p in thunderbird transmission-gtk; do
	! pacman -r "$TREE" -Q "$p" >/dev/null 2>&1 || fail "$p is installed"
done
[ ! -e "$TREE/etc/pulse/client.conf.d/lindeck.conf" ] || fail "LinDeck Go's sound redirection is there"
[ "$(readlink "$TREE/etc/systemd/system/getty@tty1.service")" = /dev/null ] || fail "getty@tty1 is not masked"
[ -L "$TREE/etc/systemd/system/timers.target.wants/lindeck-kernarium-report.timer" ] || fail "no boot report"
[ -L "$TREE/etc/systemd/system/multi-user.target.wants/sshd.service" ] || fail "sshd is not enabled"
[ "$(readlink "$TREE/etc/systemd/system/display-manager.service")" = /usr/lib/systemd/system/lightdm.service ] ||
	fail "LightDM is not the display manager"
[ -L "$TREE/etc/systemd/system/multi-user.target.wants/linda-keyd.service" ] || fail "linda-keyd is not enabled"
[ "$(readlink "$TREE/etc/systemd/system/default.target")" = /usr/lib/systemd/system/graphical.target ] ||
	fail "the default target is not graphical.target"
du -sh "$TREE"

echo "== EROFS"
rm -f "$OUT/lindeck.erofs"
mkfs.erofs --quiet -L lindeck-os -zzstd,level=15 -C65536 "$OUT/lindeck.erofs" "$TREE"
fsck.erofs "$OUT/lindeck.erofs"
cat >"$OUT/lindeck.imageboot" <<'POLICY'
init=/usr/lib/lindeck-kernarium/init
data_layout=4
data_gib=32
POLICY
(cd "$OUT" && sha256sum lindeck.erofs lindeck.imageboot >SHA256SUMS)
ls -l "$OUT"
