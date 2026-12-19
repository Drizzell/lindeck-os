# LinDeck OS

An Arch-based distribution, delivered as whole tested images, whose desktop is LinDeck Classic (a
desktop that works as Windows XP and 7 do) and whose screen reader is LINDA (NVDA for Linux). Its
first image is the Linux system of LinDeck Go and of LinDeck's Install the Arch Linux ARM Image
(aarch64, proot). LinDeck OS is a working name.

[DESIGN.md](DESIGN.md) has the decisions, the plan and each item's status.

## Build

On Apple Silicon with Docker (Colima), or on aarch64 Linux with Docker:

```
tools/make-builder.sh                                   # the Arch Linux ARM build container
tools/container.sh tools/build-packages.sh              # lindeck-classic, linda-python, linda, lindeck-os-desktop
LINDECK=../lindeck tools/container.sh --root tools/build-image.sh /work/lindeck-distro /work/output
tests/run.sh --reimport                                 # LinDeck Classic's and LINDA's tests on the image
```

`tools/ci-build.sh LINDECK_CHECKOUT OUTPUT_DIR` runs all of it, as LinDeck's
`.github/workflows/image.yml` does to publish the image.

## Kernarium

On the `kernarium` branch, `image-kernarium/` is the same system as an image for the arm64 Linux
runtime of [Kernarium](https://github.com/imxieyi/Kernarium) on iPhone: systemd, Xorg, LightDM straight
into LinDeck Classic, PipeWire, in Czech. `tools/build-kernarium-image.sh` writes `lindeck.erofs` and
its image boot policy `lindeck.imageboot`; copy both into Kernarium's Documents. Its init keeps the
system's changes and `/home` on Kernarium's data disk (data layout 4). The workflow
`kernarium-image.yml` builds it on GitHub's `ubuntu-24.04-arm`.

## License

GPL-3.0-or-later. LINDA, wxPython and the other sources the packages build are under their own
licenses.
