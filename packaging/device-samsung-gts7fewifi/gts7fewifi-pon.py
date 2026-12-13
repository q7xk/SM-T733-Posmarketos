#!/usr/bin/env python3
"""Power/volume key workaround for the Samsung Galaxy Tab S7 FE Wi-Fi.

The PMIC PON block reports KEY_POWER and KEY_VOLUMEDOWN on one evdev node and
provides no scancodes, so hwdb cannot tell the physical buttons apart. Follow
the upstream Nura workaround:

  * short press: toggle backlight brightness to 0 and back (the panel must
    never receive DPMS or FBIOBLANK),
  * long press: power off,
  * KEY_VOLUMEDOWN events are re-emitted through uinput so volume control
    keeps working.

The raw device is grabbed so libinput cannot also process its events.
"""
from __future__ import annotations

import glob
import subprocess
import sys
import time

import evdev
from evdev import InputDevice, UInput, ecodes

LONG_PRESS_S = 0.9
RETRY_S = 0.2
KEY_CODES = (ecodes.KEY_POWER, ecodes.KEY_VOLUMEDOWN)


def find_pon_device():
    for path in evdev.list_devices():
        try:
            device = InputDevice(path)
        except OSError:
            continue
        if device.name.strip() == "qpnp_pon":
            return device
        device.close()
    return None


def backlight_files():
    return sorted(glob.glob("/sys/class/backlight/*/brightness"))


def read_levels(paths):
    levels = {}
    for path in paths:
        try:
            with open(path) as f:
                levels[path] = int(f.read().strip())
        except (OSError, ValueError):
            continue
    return levels


def write_levels(levels):
    for path, value in levels.items():
        try:
            with open(path, "w") as f:
                f.write(str(value))
        except OSError:
            pass


def poweroff():
    for command in (("/sbin/poweroff",), ("/usr/bin/systemctl", "poweroff"),
                    ("/usr/bin/loginctl", "poweroff")):
        try:
            subprocess.run(command, check=False, timeout=10)
            return
        except (OSError, subprocess.SubprocessError):
            continue
    print("gts7fewifi-pon: no working poweroff command", file=sys.stderr)


def main() -> int:
    device = None
    while device is None:
        device = find_pon_device()
        if device is None:
            time.sleep(RETRY_S)

    try:
        device.grab()
    except OSError as e:
        print(f"gts7fewifi-pon: grab failed: {e}", file=sys.stderr)

    uinput = UInput({ecodes.EV_KEY: [ecodes.KEY_VOLUMEDOWN]},
                    name="gts7fewifi-pon", version=1)

    pressed_at = None
    saved_levels = {}
    try:
        for event in device.read_loop():
            if event.type != ecodes.EV_KEY or event.code not in KEY_CODES:
                continue

            if event.code == ecodes.KEY_VOLUMEDOWN:
                uinput.write(ecodes.EV_KEY, ecodes.KEY_VOLUMEDOWN, event.value)
                uinput.syn()

            if event.value == 1:
                if pressed_at is None:
                    pressed_at = time.monotonic()
                continue

            if event.value != 0 or pressed_at is None:
                continue

            duration = time.monotonic() - pressed_at
            pressed_at = None

            if duration >= LONG_PRESS_S:
                poweroff()
                continue

            paths = backlight_files()
            levels = read_levels(paths)
            if any(value > 0 for value in levels.values()):
                saved_levels = levels
                write_levels({path: 0 for path in levels})
            elif saved_levels:
                write_levels(saved_levels)
                saved_levels = {}
    except KeyboardInterrupt:
        pass
    finally:
        uinput.close()
        device.close()
    return 0


if __name__ == "__main__":
    sys.exit(main())
