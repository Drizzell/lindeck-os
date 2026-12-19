# LinDeck OS design

Working name. An Arch-based distribution, delivered as whole tested images, whose desktop is
LinDeck Classic (a desktop that works as Windows XP and 7 do) and whose screen reader is LINDA (NVDA
for Linux). The same images serve two targets:

- **PCs** (x86_64, later aarch64): A/B system partitions with automatic rollback and a spoken
  recovery system.
- **LinDeck Go** (aarch64 Android phones, proot): the image's system tree in a folder, updated by
  swapping folders, with rollback and the user's own packages installed again after each update.

This document is updated as each item is done. Status: **done**, **in progress**, **planned**.

## Decisions

| Decision | Choice | Reason |
|---|---|---|
| Base | Arch Linux (x86_64), Arch Linux ARM (aarch64) | LinDeck's image is Arch already; X11 stays packaged; whole-image updates remove Arch's rolling-update risk. |
| Delivery | Whole images, A/B, as SteamOS, ChromeOS and Android do | Chosen by the project owner as the proven approach. |
| Image build | mkosi | Builds Arch images directly; the systemd tool set (systemd-sysupdate, systemd-boot boot counting) KDE Linux uses. |
| PC update and rollback | systemd-sysupdate with systemd-boot boot counting (RAUC as SteamOS uses is the alternative) | Boot counting rolls back by itself, which a blind user needs: the boot menu can't speak. |
| Programs outside the image | PCs: Flatpak and distrobox. LinDeck Go: pacman and the AUR, installed again after each image swap | Flatpak needs user namespaces and bubblewrap, which proot lacks. |
| Delta downloads | desync (casync's format) | Only changed chunks download; needs object storage beside GitHub Releases. |
| Screen reader Python | Arch's Python 3.14 and Arch's Python packages, with LINDA's private modules (wxPython 4.3.2) in /usr/lib/linda/python | As LINDA's own openSUSE packages do; LINDA tests on 3.14. |
| LinDeck Classic's source | This repository (src/lindeck-classic), copied from LinDeck's app (app/src/main/assets/distro/lindeckwm) | This becomes LinDeck Classic's upstream; LinDeck later installs the package instead of carrying a copy. Until then, changes are made in both. |

## Plan

### Step 1: packages and the image build

Done 2026-12-19. Run on the emulator through LinDeck Go's Update System (Step 2). First published 2026-12-19 by LinDeck's image workflow on GitHub's ubuntu-24.04-arm (1 hour; tests: LinDeck Classic 42 of 42, LINDA 5 of 5), with LinDeck 0.3.2 and LinDeck Go 0.1.3, the first versions with Update System. `tools/make-builder.sh` makes the build container; `tools/ci-build.sh` runs the whole build and the tests, as LinDeck's CI does.

| Item | Status | Notes |
|---|---|---|
| Project layout, this document | done | |
| LinDeck Classic as an Arch package (`lindeck-classic`, architecture `any`) | done | `src/lindeck-classic/install.sh` lays it out: `/usr/lib/lindeck-classic`, launchers in `/usr/bin`, desktop entries, `lindeck-session` with `/usr/share/xsessions/lindeck-classic.desktop` for login screens, and `lindeck-mimeapps.list` (the defaults of sessions whose desktop is LinDeck). |
| LINDA's private Python modules (`linda-python`: wxPython 4.3.2 and modules Arch lacks) | done | Sources and checksums from LINDA's `uv.lock`; installed in `/usr/lib/linda/python`, as LINDA's openSUSE package does. wxPython without its AppIndicator backend (`DEFAULT_wxUSE_APPINDICATOR=no`). Arch Linux ARM's Python names distcc's compilers in its build settings: the PKGBUILD sets `gcc` and `g++`. 19 MB. |
| LINDA (`linda`) for Arch's Python | done | Pinned to a commit of LINDA; meson with `-Dprivate_modules=/usr/lib/linda/python`. `/usr/bin/linda` runs `/usr/share/linda/linda.py`; `linda-keyd` and the native libraries are in `/usr/lib/linda`; the User Guide in `/usr/share/doc/linda`. 17 MB. |
| The desktop's package set (`lindeck-os-desktop`, a meta package) | done | Depends on LinDeck Classic, LINDA, Orca, the programs, codecs and fonts of LinDeck's image; installs `/usr/lib/lindeck-os/version`. |
| A local package repository built by `tools/build-packages.sh` | done | `repo/<architecture>/lindeck-os.db`. On a Mac, `tools/container.sh` runs the build in the Arch Linux ARM container `lindeck-os-builder` (Arch Linux ARM's mkosi package is version 14 and broken; the container has mkosi 27 from upstream). |
| mkosi image: LinDeck Go's system tree (aarch64) | done | `image/mkosi.conf` installs `base`, `lindeck-os-desktop` and what LinDeck's session uses; `image/mkosi.postinst.chroot` runs LinDeck's own distro scripts (passed as the build source `lindeck-distro`) for what is LinDeck Go's: pacman's proot settings, Fenrir, the user `user`, sound through LinDeck's PulseAudio server, LinDeck's session scripts, yay. LINDA is reached at LinDeck's paths: `/opt/linda/bin/linda` is LinDeck's wrapper, `linda.real` links to `/usr/bin/linda`. `tools/build-image.sh` packs the tree as LinDeck Go's installation export (`tools/pack.py`, from LinDeck's `tools/image/pack.py`, desktop `lindeck`). `image/mkosi.finalize` writes `resolv.conf`, `hosts` and `hostname` (mkosi mounts the build's `resolv.conf` in the chroot). Package documentation is left out but for LINDA's User Guide. First build, 2026-12-19: a 5.2 GB tree, a 1.14 GB archive in two parts (LinDeck's chroot-built image: 1.17 GB). |
| Tests: the image's LinDeck Classic and LINDA in Xvfb | done | `tests/run.sh` imports the built tree into Docker and runs LinDeck's LinDeck Classic tests (`tests/classic`, from LinDeck's `tools/lindeck-wm-test`) against the package, and `tests/linda_test.py`: LINDA's speech log (level 12) for the Start menu, Notepad, Calculator and Alt+Tab, with a PulseAudio null sink on LinDeck's socket (`/run/lindeck/pulse.sock`) in place of LinDeck's server. 2026-12-19: LinDeck Classic 42 of 42, LINDA 5 of 5. |

### Changes in LinDeck

| Change | Status | Notes |
|---|---|---|
| `lindeck-wm-setup.sh` does nothing where `/usr/lib/lindeck-classic` exists | done | It removes the `/usr/local/bin` launchers, desktop entries and `/etc/xdg/lindeck-mimeapps.list` it made earlier, so the package's programs run. Covers both callers (`desktops.sh install lindeck`, `image-settings.sh`). |
| No Build LINDA, Install LINDA or Remove LINDA Build Files on LinDeck OS | done | `Paths.lindeckOs()`: `/etc/lindeck-image.json` has `"system": "lindeck-os"`. The buttons are hidden and SessionService refuses the jobs. |
| The image offered by Install the Arch Linux ARM Image and LinDeck Go | done | Published in the same pre-release, `image-arch`, with the earlier images' part names (`lindeck-arch-image-<DATE>.tar.zst.NNN`): every LinDeck version, earlier ones too, installs LinDeck OS. LinDeck's `.github/workflows/image.yml` checks out this repository (variable `LINDECK_OS_REPOSITORY`, default `aaron-gh/lindeck-os`) and runs `tools/ci-build.sh`; `tools/image/` is removed from LinDeck. |
| Update System and Return to the Previous System, in LinDeck and LinDeck Go | done | Step 2 below. |

### Step 2: updating installed systems

Done, in LinDeck (ArchImage, InstallationArchive, SessionService, `image-packages.sh`), for LinDeck and LinDeck Go, as one folder swap rather than two alternating folders:

1. **Offer.** The app reads `image.json` at most every 6 hours. Update System is offered when the image is newer than `/etc/lindeck-image.json`'s `built`, or when the installed Arch Linux ARM (proot) system isn't LinDeck OS (an earlier image, or one made with `setup.sh`).
2. **Record.** `image-packages.sh record` runs in the installed system: the explicitly installed packages that pacman's log shows installed there (the image's own were installed before the log was emptied), without MATE, yay and LINDA, split into repository and AUR packages, in `/var/lib/lindeck/`.
3. **Download and swap.** The image extracts beside the installation and is checked part by part, as for Install. The user's line of `/etc/shadow` and the package lists are copied in; then `/home`, `/root`, and `/opt` folders and `/usr/local/bin` files the image doesn't have (not LinDeck's: earlier LINDA builds, LinDeck Classic's launchers, its sudo) are moved in, and moved back if the swap fails. The installed system becomes `<dir>.rollback`, with `.lindeck-moved` listing what was moved. LinDeck's settings stay; a desktop setting of MATE is removed (LinDeck Classic).
4. **Reinstall.** In the updated system: `image-firstboot.sh` (pacman's keyring), `image-packages.sh reinstall` (repository packages as root, one at a time after a failure), then `software.py aur-install` as the user for AUR packages. Packages that fail are named in the job's message. Without a network, the lists stay and the next session start installs them.
5. **Keep or return.** Return to the Previous System moves the listed folders back and puts `<dir>.rollback` in place. The kept system is deleted once a session in the updated one has run for 5 minutes.

Tested 2026-12-19 on the emulator (Android 16, LinDeck Go debug build) from an installation of LinDeck's chroot-built image of 2026-12-18 with a password, a file in the home folder, `/opt/mytool`, `/usr/local/bin/hello.sh`, two repository packages and one AUR package: all carried over; LinDeck Classic and LINDA ran from their packages; Return to the Previous System restored the earlier system with the same files.

Not kept: other changes to system files (edited files in `/etc`, packages the user removed from the image). A two-folder scheme with automatic return when the session or LINDA doesn't come up is still open; today the return is the user's choice.

### Step 3: CI test in QEMU

Planned: every image starts in QEMU in CI and must speak before it is published.

### Later: PCs

Planned: A/B partitions, systemd-sysupdate, boot counting with a health check (LinDeck Classic and
speech up), the spoken recovery system, the live image and the Setup wizard, delta downloads, and the
desktop parts a PC needs (network, power, displays, printers, Bluetooth, a separate lock screen).

## Layout

| Path | What |
|---|---|
| `src/lindeck-classic/` | LinDeck Classic's source |
| `packages/<name>/PKGBUILD` | Arch packages |
| `image/` | mkosi configuration |
| `tools/` | build scripts |
| `tests/` | tests |
