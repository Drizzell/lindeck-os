#!/bin/bash
# Tests the built system tree (tools/build-image.sh, in the container volume lindeck-os-work) in
# Docker: the tree becomes the image lindeck-os-go:test, with Xvfb, xdotool and xprop added in
# lindeck-os-go-test (and PulseAudio, in place of LinDeck's PulseAudio server), and inside.sh runs LinDeck Classic's tests (classic/test.py) against the
# lindeck-classic package and LINDA's test (linda_test.py).
# Usage: run.sh [--reimport] [classic|linda] [test name filters]
set -euo pipefail
HERE=$(cd "$(dirname "$0")" && pwd)
VOLUME=lindeck-os-work
TREE=/work/src/image/lindeck-go-system
if [ "${1:-}" = --reimport ] || ! docker image inspect lindeck-os-go-test >/dev/null 2>&1; then
	[ "${1:-}" = --reimport ] && shift
	docker run --rm -v "$VOLUME:/work" lindeck-os-builder tar -C "$TREE" -cf - . | docker import - lindeck-os-go:test
	docker rm -f lindeck-os-go-setup >/dev/null 2>&1 || true
	docker run --name lindeck-os-go-setup lindeck-os-go:test bash -c '
		pacman-key --init >/dev/null && pacman-key --populate archlinuxarm >/dev/null
		pacman -Sy --noconfirm --needed xorg-server-xvfb xorg-xprop xorg-xwininfo xdotool xterm pulseaudio >/dev/null
		rm -rf /etc/pacman.d/gnupg /var/cache/pacman/pkg/*'
	docker commit lindeck-os-go-setup lindeck-os-go-test >/dev/null
	docker rm lindeck-os-go-setup >/dev/null
fi
COPYFILE_DISABLE=1 tar --no-xattrs -C "$HERE" --exclude __pycache__ -cf - . |
	docker run --rm -i lindeck-os-go-test bash -c 'mkdir /test && tar -C /test -xf - && exec bash /test/inside.sh "$@"' bash "$@"
