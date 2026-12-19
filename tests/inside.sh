#!/bin/bash
# In the test container: an X server, a session bus with AT-SPI, then the tests.
#   inside.sh classic [filters]: LinDeck Classic's tests (classic/test.py), as root, as LinDeck's own.
#   inside.sh linda: LINDA's test (linda_test.py), as the user "user".
#   inside.sh: both.
set -u
which=${1:-all}
[ $# -gt 0 ] && shift
export DISPLAY=:1 LANG=en_US.UTF-8
Xvfb :1 -screen 0 1280x800x24 -nolisten tcp >/tmp/xvfb.log 2>&1 &
for _ in $(seq 50); do xdpyinfo >/dev/null 2>&1 && break; sleep 0.1; done
# As lindeck-session and LinDeck's desktops.sh start LinDeck Classic.
export GTK_MODULES=gail:atk-bridge NO_AT_BRIDGE=0 GTK_A11Y=atspi
export XDG_CURRENT_DESKTOP=LinDeck XDG_SESSION_DESKTOP=lindeck
session() { # user, command...
	local user=$1 home
	shift
	home=$(getent passwd "$user" | cut -d: -f6)
	install -d -m 700 -o "$user" "/tmp/runtime-$user"
	runuser -u "$user" -- env HOME="$home" USER="$user" XDG_RUNTIME_DIR="/tmp/runtime-$user" dbus-run-session -- bash -c '
		gsettings set org.gnome.desktop.interface toolkit-accessibility true 2>/dev/null
		/usr/lib/at-spi-bus-launcher --launch-immediately >/dev/null 2>&1 &
		sleep 1
		exec "$@"' bash "$@"
}
status=0
if [ "$which" = all ] || [ "$which" = classic ]; then
	echo "== LinDeck Classic"
	passwd -d root >/dev/null
	mkdir -p /root/Desktop /root/Documents
	session root python3 /test/classic/test.py "$@" || status=1
fi
if [ "$which" = all ] || [ "$which" = linda ]; then
	echo "== LINDA"
	# In place of LinDeck's PulseAudio server: a null sink on its socket (the image's
	# /etc/pulse/client.conf.d/lindeck.conf).
	install -d -m 755 -o user /run/lindeck
	install -d -m 700 -o user /tmp/runtime-user
	runuser -u user -- env HOME=/home/user XDG_RUNTIME_DIR=/tmp/runtime-user pulseaudio --daemonize=yes \
		--exit-idle-time=-1 -n --load=module-null-sink \
		--load="module-native-protocol-unix socket=/run/lindeck/pulse.sock auth-anonymous=1"
	session user python3 /test/linda_test.py || status=1
fi
exit $status
