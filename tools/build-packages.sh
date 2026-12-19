#!/bin/bash
# Builds this repository's Arch packages into a local package repository, repo/<architecture>/, with
# its database lindeck-os.db, which the image build (image/) installs from. Runs on Arch Linux or
# Arch Linux ARM as a user who may use sudo (makepkg installs the build dependencies with it).
# Usage: build-packages.sh [PACKAGE...]   (default: all, in dependency order)
# NOEXTRACT=1: build again in the sources already extracted (makepkg --noextract), after a failure.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
ARCH=$(uname -m)
REPO=$ROOT/repo/$ARCH
ORDER=(lindeck-classic linda-python linda lindeck-os-desktop)
packages=("$@")
[ ${#packages[@]} -gt 0 ] || packages=("${ORDER[@]}")
mkdir -p "$REPO"
# The packages built so far are a repository pacman installs build dependencies from (linda needs
# linda-python).
if ! grep -q '^\[lindeck-os\]' /etc/pacman.conf; then
	printf '\n[lindeck-os]\nSigLevel = Optional TrustAll\nServer = file://%s\n' "$REPO" | sudo tee -a /etc/pacman.conf >/dev/null
fi
[ -f "$REPO/lindeck-os.db.tar.zst" ] || repo-add -q "$REPO/lindeck-os.db.tar.zst"
for p in "${packages[@]}"; do
	echo "== $p"
	cd "$ROOT/packages/$p"
	sudo pacman -Sy >/dev/null
	if [ -n "${NOEXTRACT:-}" ] && [ -d src ]; then
		PKGEXT=.pkg.tar.zst makepkg --syncdeps --noconfirm --force --noextract
	else
		PKGEXT=.pkg.tar.zst makepkg --syncdeps --noconfirm --force --cleanbuild --needed
	fi
	for f in ./*.pkg.tar.zst; do
		mv -f "$f" "$REPO/"
		repo-add -q -R "$REPO/lindeck-os.db.tar.zst" "$REPO/$(basename "$f")"
	done
	rm -rf src pkg
done
ls -l "$REPO"
