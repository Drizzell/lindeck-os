"""LINDA with LinDeck Classic in the image: LINDA starts from the package, and what it speaks for the
Start menu, Notepad and Alt+Tab is in its log (log level 12, input and output: "Speaking [...]").
Runs as the user "user" in an X session with AT-SPI (inside.sh)."""
import os
import re
import subprocess
import sys
import tempfile
import time

OUT = tempfile.mkdtemp(prefix="linda-test-")
LOG = f"{OUT}/linda.log"
CONFIG = os.path.expanduser("~/.config/linda-test")
failures = []


def sh(*argv):
	return subprocess.run(argv, capture_output=True, text=True).stdout


def key(k, delay=1.0):
	sh("xdotool", "key", k)
	time.sleep(delay)


def spoken():
	try:
		with open(LOG, errors="replace") as f:
			text = f.read()
	except OSError:
		return []
	return re.findall(r"Speaking \[(.*?)\]\n", text, re.S)


def expect_speech(label, pattern, since, timeout=15):
	end = time.time() + timeout
	while time.time() < end:
		new = spoken()[since:]
		if any(re.search(pattern, s) for s in new):
			print(f"ok   {label}")
			return
		time.sleep(0.5)
	failures.append(label)
	print(f"FAIL {label}: no speech matching {pattern!r}; spoken: {spoken()[since:][-8:]}")


def main():
	os.makedirs(CONFIG, exist_ok=True)
	with open(os.path.join(CONFIG, "nvda.ini"), "w") as f:
		f.write("[general]\nshowWelcomeDialogAtStartup = False\n[update]\nautoCheckForUpdates = False\n"
				"askedAllowUsageStats = True\nallowUsageStats = False\n")
	wm = subprocess.Popen(["lindeck-wm", "--no-autostart"], stderr=open(f"{OUT}/wm.log", "w"))
	time.sleep(4)
	linda = subprocess.Popen(["/opt/linda/bin/linda", "-l", "12", "-f", LOG, "-c", CONFIG],
							 stdout=open(f"{OUT}/linda.out", "w"), stderr=subprocess.STDOUT)
	end = time.time() + 90
	while time.time() < end and not any("LINDA" in s or "NVDA" in s for s in spoken()):
		if linda.poll() is not None:
			break
		time.sleep(1)
	if linda.poll() is not None or not spoken():
		print("FAIL LINDA started: no speech")
		print(open(f"{OUT}/linda.out", errors="replace").read()[-3000:])
		print(open(LOG, errors="replace").read()[-3000:] if os.path.exists(LOG) else "no log")
		return 1
	print("ok   LINDA started")
	time.sleep(3)

	n = len(spoken())
	key("super")
	expect_speech("Windows key: Start menu", r"Start|All Programs", n)
	key("Escape")

	n = len(spoken())
	subprocess.Popen(["lindeck-notepad"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
	expect_speech("Notepad", r"Untitled - Notepad", n, timeout=30)

	n = len(spoken())
	subprocess.Popen(["lindeck-calc"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
	expect_speech("Calculator", r"Calculator", n, timeout=30)

	n = len(spoken())
	sh("xdotool", "keydown", "alt")
	time.sleep(0.3)
	key("Tab")
	expect_speech("Alt+Tab", r"Notepad", n)
	sh("xdotool", "keyup", "alt")
	time.sleep(1)

	linda.terminate()
	wm.terminate()
	print(f"{len(failures)} failed" if failures else "all passed")
	return 1 if failures else 0


if __name__ == "__main__":
	sys.exit(main())
