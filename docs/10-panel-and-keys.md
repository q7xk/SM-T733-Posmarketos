# Panel and power-key mitigations

These are based on the exact downstream workarounds documented on the Nura
wiki (read 2026-12-13). They are **implemented but not tested on hardware**.
They were tested against the downstream 5.4 kernel upstream; this port uses
mainline 7.2.2, so verify them on the first boot.

## 1. Panel death on blank

Problem: any `FBIOBLANK`/DPMS event powers the FT8203 panel off and only a
reboot brings it back. Suspend also reboots.

Shipped mitigation (`packaging/device-samsung-gts7fewifi/powerdevilrc`):

* `TurnOffDisplayWhenIdle=false`
* `DimDisplayWhenIdle=false`
* `LockBeforeTurnOffDisplay=false`
* `AutoSuspendAction=0`
* timeouts set to `2147483647` for `AC`, `Battery` and `LowBattery`

Installed as `/etc/xdg/powerdevilrc` and `/etc/skel/.config/powerdevilrc`.
The kernel cmdline already has `consoleblank=0`.

**Screen off must be done by setting backlight brightness to 0.** The
`gts7fewifi-pon` daemon does this on a short power-key press; the panel itself
stays powered.

If you already have `~/.config/powerdevilrc`, the user file wins. Either delete
it or copy the shipped file over it.

## 2. Power / volume keys

Problem: `qpnp_pon` reports both `KEY_POWER` and `KEY_VOLUMEDOWN` with no
scancodes, so hwdb cannot tell the buttons apart and libinput sees duplicates.

Shipped mitigation:

* `91-gts7fewifi-pon.rules` sets `LIBINPUT_IGNORE_DEVICE=1` for `qpnp_pon`.
* `/usr/bin/gts7fewifi-pon` (Python, `py3-evdev`) grabs the raw node and:
  * short press → backlight 0 / restore previous brightness,
  * long press (≥0.9 s) → `poweroff`,
  * `KEY_VOLUMEDOWN` → re-emitted through uinput so volume control works.
* Enabled automatically by the package post-install script under both OpenRC
  and systemd.

## 3. Verification on hardware

After first boot:

```sh
# daemon running?
rc-service gts7fewifi-pon status            # OpenRC
systemctl status gts7fewifi-pon             # systemd

# raw events (should show POWER/VOLUMEDOWN from qpnp_pon)
evtest /dev/input/eventX

# PowerDevil values actually in use
kreadconfig6 --file powerdevilrc --group AC --key TurnOffDisplayWhenIdle
kreadconfig6 --file powerdevilrc --group AC --key AutoSuspendAction
```

Test sequence:

1. Short power press → screen goes black; backlight brightness reads 0; panel
   still responds to touch.
2. Short press again → picture returns without reboot.
3. Volume buttons change volume once, not twice.
4. Leave the device idle past the old blank timeout → screen must not die.
5. Long power press → clean poweroff (watch for the known SDE panic).

## 4. Revert

If the daemon causes wrong events:

```sh
rc-service gts7fewifi-pon stop              # or systemctl stop ...
rc-update del gts7fewifi-pon default        # disable permanently
```

Removing the udev rule and reinstalling the device package restores libinput
handling of `qpnp_pon`. Do not re-enable DPMS blanking until you have confirmed
the panel survives it on this exact kernel.
