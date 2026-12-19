#!/bin/bash
# Installs LinDeck Classic under DESTDIR (the package's root, for makepkg) with prefix /usr:
# the Python package in /usr/lib/lindeck-classic, launchers in /usr/bin, desktop entries, the
# session for login screens, and the file associations of LinDeck Classic's sessions.
# Usage: install.sh DESTDIR
set -euo pipefail
DESTDIR=${1:?DESTDIR}
HERE=$(cd "$(dirname "$0")" && pwd)
LIB=/usr/lib/lindeck-classic
install -d "$DESTDIR$LIB/lindeckwm" "$DESTDIR/usr/bin" "$DESTDIR/usr/share/applications" "$DESTDIR/usr/share/xsessions"
install -m 644 "$HERE"/lindeckwm/*.py "$DESTDIR$LIB/lindeckwm/"
install -m 755 "$HERE"/lindeck-*.py "$HERE/software.py" "$DESTDIR$LIB/"
for n in wm explorer taskmgr notepad calc cmd pictures control; do
	printf '#!/bin/sh\nexec python3 %s/lindeck-%s.py "$@"\n' "$LIB" "$n" >"$DESTDIR/usr/bin/lindeck-$n"
	chmod 755 "$DESTDIR/usr/bin/lindeck-$n"
done
install -m 755 "$HERE/lindeck-session" "$DESTDIR/usr/bin/lindeck-session"
# Programs that open a terminal (Terminal=true entries; GLib's xdg-terminal-exec): Command Prompt.
printf '#!/bin/sh\nexec lindeck-cmd -x "$@"\n' >"$DESTDIR/usr/bin/xdg-terminal-exec"
chmod 755 "$DESTDIR/usr/bin/xdg-terminal-exec"

cat >"$DESTDIR/usr/share/xsessions/lindeck-classic.desktop" <<'ENTRY'
[Desktop Entry]
Type=Application
Name=LinDeck Classic
Comment=A desktop that works as Windows XP and 7 do, with the LINDA screen reader
Exec=lindeck-session
DesktopNames=LinDeck
ENTRY

MIMES=$(python3 -c "
import sys; sys.path.insert(0, '$HERE')
from lindeckwm.archive import MIME_TYPES; print(';'.join(MIME_TYPES) + ';')")
TEXT="text/plain;text/x-log;text/x-readme;text/markdown;application/x-shellscript;text/x-python;text/csv;application/json;application/xml;text/xml;"
IMAGES="image/png;image/jpeg;image/gif;image/bmp;image/tiff;image/webp;image/svg+xml;image/x-icon;image/avif;image/heic;image/jxl;"
entry() { # file name, then the entry's lines
	local file=$DESTDIR/usr/share/applications/$1
	shift
	{
		echo "[Desktop Entry]"
		echo "Type=Application"
		echo "Terminal=false"
		echo "OnlyShowIn=LinDeck;"
		printf '%s\n' "$@"
	} >"$file"
}
entry lindeck-explorer.desktop "Name=Explorer" "GenericName=File Manager" "Comment=Browse files and folders, and open compressed folders" \
	"Exec=lindeck-explorer %U" "Icon=system-file-manager" "Categories=GTK;Utility;FileManager;Core;" "MimeType=inode/directory;$MIMES"
entry lindeck-notepad.desktop "Name=Notepad" "GenericName=Text Editor" "Comment=Edit text files" \
	"Exec=lindeck-notepad %F" "Icon=accessories-text-editor" "Categories=GTK;Utility;TextEditor;" "MimeType=$TEXT"
entry lindeck-calc.desktop "Name=Calculator" "Comment=Arithmetic and scientific calculations" "Exec=lindeck-calc" \
	"Icon=accessories-calculator" "Categories=GTK;Utility;Calculator;"
entry lindeck-cmd.desktop "Name=Command Prompt" "GenericName=Terminal" "Comment=Run commands in a shell" "Exec=lindeck-cmd" \
	"Icon=utilities-terminal" "Categories=GTK;Utility;TerminalEmulator;"
entry lindeck-pictures.desktop "Name=Picture Viewer" "GenericName=Image Viewer" "Comment=View pictures" \
	"Exec=lindeck-pictures %F" "Icon=image-x-generic" "Categories=GTK;Graphics;Viewer;" "MimeType=$IMAGES"
entry lindeck-control.desktop "Name=Control Panel" "Comment=Change the computer's settings" "Exec=lindeck-control" \
	"Icon=preferences-system" "Categories=GTK;Settings;"
entry lindeck-taskmgr.desktop "Name=Task Manager" "Comment=See and end running programs and processes" \
	"Exec=lindeck-taskmgr" "Icon=utilities-system-monitor" "Categories=GTK;System;Monitor;"

# Defaults of LinDeck Classic's sessions (XDG_CURRENT_DESKTOP LinDeck): folders and compressed files
# in Explorer, text in Notepad, pictures in Picture Viewer, PDF documents in Firefox.
{
	echo "[Default Applications]"
	for m in inode/directory ${MIMES//;/ }; do echo "$m=lindeck-explorer.desktop"; done
	for m in ${TEXT//;/ }; do echo "$m=lindeck-notepad.desktop"; done
	for m in ${IMAGES//;/ }; do echo "$m=lindeck-pictures.desktop"; done
	echo "application/pdf=firefox.desktop"
} >"$DESTDIR/usr/share/applications/lindeck-mimeapps.list"
