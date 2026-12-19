#!/bin/bash
# Makes the Docker image lindeck-os-builder that container.sh runs: Arch Linux ARM (aarch64) with
# base-devel, the image tools and mkosi from upstream (Arch Linux ARM's mkosi package is version 14
# and doesn't build images), and the user "builder", who may use sudo (makepkg refuses root).
# Needs Docker on an aarch64 host: GitHub's ubuntu-24.04-arm, or Apple Silicon with Colima.
set -euo pipefail
MKOSI=v27
MIRROR=http://fl.us.mirror.archlinuxarm.org
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"; docker rm -f lindeck-os-builder-setup >/dev/null 2>&1 || true' EXIT
curl -fsSL --retry 3 -o "$WORK/arch.tar.gz" "$MIRROR/os/ArchLinuxARM-aarch64-latest.tar.gz"
docker import "$WORK/arch.tar.gz" lindeck-os-builder-base:latest
docker rm -f lindeck-os-builder-setup >/dev/null 2>&1 || true
docker run --name lindeck-os-builder-setup lindeck-os-builder-base:latest bash -c "
set -e
sed -i -e 's/^DownloadUser/#DownloadUser/' -e 's/^CheckSpace/#CheckSpace/' /etc/pacman.conf
pacman-key --init >/dev/null && pacman-key --populate archlinuxarm >/dev/null
pacman -Syu --noconfirm --needed base-devel git sudo python-pip archlinuxarm-keyring arch-install-scripts \
	dosfstools e2fsprogs erofs-utils squashfs-tools xorg-server-xvfb bubblewrap systemd python-pefile zstd
pip install --break-system-packages --no-cache-dir 'git+https://github.com/systemd/mkosi@$MKOSI'
mkosi --version
useradd -m builder
echo 'builder ALL=(ALL) NOPASSWD: ALL' >/etc/sudoers.d/builder
echo \"MAKEFLAGS=\\\"-j\\\$(nproc)\\\"\" >>/etc/makepkg.conf
pacman -Scc --noconfirm >/dev/null"
docker commit lindeck-os-builder-setup lindeck-os-builder:latest
docker rm lindeck-os-builder-setup >/dev/null
docker rmi lindeck-os-builder-base:latest >/dev/null || true
