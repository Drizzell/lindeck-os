#!/bin/bash
# Runs a command of this repository in the Arch Linux ARM build container (lindeck-os-builder), for
# working on a Mac with Docker (Colima shares only the home folder, so the repository is copied in).
# The container's /work volume (lindeck-os-work) keeps repo/ and the image output between runs.
#   container.sh tools/build-packages.sh [PACKAGE...]
#   container.sh --root COMMAND...        as root (the image build)
#   container.sh --fetch PATH DEST        copies /work/PATH out of the volume to DEST
# With LINDECK set to a LinDeck checkout, its distro scripts (app/src/main/assets/distro) are copied
# to /work/lindeck-distro, for build-image.sh:
#   LINDECK=../lindeck container.sh --root tools/build-image.sh /work/lindeck-distro /work/output
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
IMAGE=lindeck-os-builder
VOLUME=lindeck-os-work
if [ "${1:-}" = --fetch ]; then
	docker run --rm -v "$VOLUME:/work" "$IMAGE" tar -C /work -cf - "$2" | tar -C "$3" -xf -
	exit
fi
user=builder
if [ "${1:-}" = --root ]; then
	user=root
	shift
fi
# Copies the repository, without repo/ and output/, over the volume's copy.
COPYFILE_DISABLE=1 tar --no-xattrs -C "$ROOT" --exclude ./repo --exclude ./image/mkosi.output --exclude ./image/mkosi.cache --exclude ./image/lindeck-go-system --exclude ./.git -cf - . |
	docker run --rm -i --privileged -v "$VOLUME:/work" "$IMAGE" bash -c '
		mkdir -p /work/src && tar -C /work/src -xf - && chown -R builder: /work' 
if [ -n "${LINDECK:-}" ]; then
	COPYFILE_DISABLE=1 tar --no-xattrs -C "$LINDECK/app/src/main/assets/distro" -cf - . |
		docker run --rm -i -v "$VOLUME:/work" "$IMAGE" bash -c '
			rm -rf /work/lindeck-distro && mkdir -p /work/lindeck-distro && tar -C /work/lindeck-distro -xf -'
fi
docker run --rm --privileged -e NOEXTRACT -v "$VOLUME:/work" -w /work/src "$IMAGE" bash -c '
	mkdir -p /work/repo && chown builder: /work/repo && ln -sfn /work/repo /work/src/repo
	if [ "$0" = root ]; then exec "$@"; fi
	exec runuser -u builder -- "$@"' "$user" "$@"
