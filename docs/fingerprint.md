# Fingerprint login on CachyOS (optional, needs root)

How to use a laptop fingerprint reader for `sudo`, admin prompts, the login screen and the lock
screen, while your password keeps working everywhere. Nothing in this project does this for you:
every step changes system files, and each one has an undo below.

## 1. Is your reader supported?

```bash
lsusb | grep -iE 'finger|biometric|synaptics|goodix|elan|validity|broadcom|egis|focal'
```

Compare its `vendor:product` ID with the [libfprint supported devices](https://fprint.freedesktop.org/supported-devices.html).

- **Listed:** install the standard stack and go to step 3.

  ```bash
  sudo pacman -S --needed fprintd
  ```

- **Broadcom ControlVault 3** (`0a5c:5842` to `0a5c:5845`, found in many Dell Latitudes): not driven by
  stock libfprint. See step 2.
- **Anything else unlisted:** look for a `libfprint-*-tod*` driver for your ID in the AUR. Without one, the
  reader won't work on Linux yet.

## 2. Broadcom ControlVault 3 (AUR driver)

These readers need Broadcom's proprietary "touch OEM driver" (TOD) plugin, and a libfprint that can
load it:

| Package | From | Why |
|---|---|---|
| `libfprint-tod` | AUR | libfprint with the TOD plugin loader; **replaces** `libfprint` |
| `libfprint-2-tod1-broadcom` | AUR | Broadcom's driver and firmware for `0a5c:5842`–`5845` (`0a5c:586x` readers need `-cv3plus` instead) |
| `fprintd` | extra | the fingerprint service and its PAM module |

AUR helpers can't swap `libfprint` for `libfprint-tod` unattended. Build both AUR packages, then
install them together in one command (paths shown for `paru`; `yay` keeps builds in `~/.cache/yay`).
Name the newest build of each, not a `-debug` package:

```bash
cd ~/.cache/paru/clone
ls libfprint-tod/*.pkg.tar.zst libfprint-2-tod1-broadcom/*.pkg.tar.zst
sudo pacman -U libfprint-tod/libfprint-tod-<version>-x86_64.pkg.tar.zst \
    libfprint-2-tod1-broadcom/libfprint-2-tod1-broadcom-<version>-x86_64.pkg.tar.zst
```

pacman offers to remove `libfprint`, which `libfprint-tod` replaces: answer yes. Don't remove
`libfprint` by hand first: if the install then fails, `fprintd` is left without one.

**The first start flashes the reader's firmware** (one to five minutes; the USB ID briefly changes to
`0a5c:5841`). systemd's default start timeout kills `fprintd` part-way through, so give it time first:

```bash
sudo mkdir -p /etc/systemd/system/fprintd.service.d
printf '[Service]\nTimeoutStartSec=10min\nTimeoutStopSec=2min\n' | sudo tee /etc/systemd/system/fprintd.service.d/timeout.conf
sudo systemctl daemon-reload
fprintd-list "$USER"     # starts fprintd; wait for it to finish before enrolling
```

**If enrolling stops part-way** with `enroll-disconnected` or "Device disabled to prevent
overheating", USB power saving is suspending the reader. Keep it powered (use your reader's product
ID from `lsusb`):

```bash
echo 'ACTION=="add|bind", SUBSYSTEM=="usb", ATTR{idVendor}=="0a5c", ATTR{idProduct}=="5843", TEST=="power/control", ATTR{power/control}="on"' \
    | sudo tee /etc/udev/rules.d/61-fingerprint-no-autosuspend.rules
sudo udevadm control --reload && sudo udevadm trigger
```

This driver keeps scanning between touches, so the pad can still warm up during a long enrolment.
If it gives up around the ninth or tenth touch, let it cool for a minute and enrol again.

**If the reader is in the power button:** Plasma's power-button action (the shutdown menu) cancels the
scan. System Settings → Power Management → "When power button pressed" → **Do nothing** lets a short
press reach the reader; holding the button still powers off.

## 3. Enrol and test

```bash
fprintd-enroll -f right-index-finger
fprintd-enroll -f right-middle-finger      # a second finger
fprintd-verify -f any
```

Enrol two fingers: with the Broadcom driver, verifying against a single enrolled finger can hang.
Prints are stored in `/var/lib/fprint/`.

## 4. Where to accept a fingerprint

**Leave `/etc/pam.d/system-auth` alone.** Adding `pam_fprintd` there affects every way of logging in,
including remote ones, and has been part of real vulnerabilities (CVE-2024-37408). Add it per service
instead, always *before* the password line and as `sufficient`, so a failed or skipped scan falls
through to your password.

| Where | File | Line to add as the first `auth` line |
|---|---|---|
| `sudo` | `/etc/pam.d/sudo` (back it up first: `sudo cp /etc/pam.d/sudo /etc/pam.d/sudo.bak`) | `auth sufficient pam_fprintd.so max-tries=3 timeout=10` |
| Admin prompts (polkit) | copy `/usr/lib/pam.d/polkit-1` to `/etc/pam.d/polkit-1` | `auth sufficient pam_fprintd.so max-tries=3 timeout=10` |
| Login screen | your login manager's file: copy `/usr/lib/pam.d/plasmalogin` to `/etc/pam.d/`; for SDDM, back up `/etc/pam.d/sddm` and edit it | `auth sufficient pam_fprintd.so max-tries=3 timeout=30` |

A file in `/etc/pam.d/` takes precedence over the one of the same name in `/usr/lib/pam.d/`, and package
updates leave it alone.

**At the login screen**, a fingerprint can't unlock KWallet (it needs your password), so Wi-Fi and
browser passwords may ask for it after a fingerprint login. Use the password at login if that bothers
you.

**The lock screen** already offers the fingerprint next to the password once `fprintd` works (Plasma's
own `kde-fingerprint` PAM file); nothing to change. Guides for older Plasma versions patch
`LockScreen.qml` so the reader starts before the screen wakes: don't, as package updates overwrite it and
Plasma 6.8's lock screen no longer has the code they change.

Test in a second terminal before closing the first: `sudo -k && sudo true`.

## Undo

```bash
# PAM: back to password only
sudo cp /etc/pam.d/sudo.bak /etc/pam.d/sudo          # the backup you made
sudo rm -f /etc/pam.d/polkit-1 /etc/pam.d/plasmalogin  # only the copies you made (SDDM: restore your backup)

# Broadcom extras
sudo rm -rf /etc/systemd/system/fprintd.service.d && sudo systemctl daemon-reload
sudo rm -f /etc/udev/rules.d/61-fingerprint-no-autosuspend.rules && sudo udevadm control --reload

# prints, then packages
fprintd-delete "$USER"
sudo pacman -Rns libfprint-2-tod1-broadcom     # Broadcom only: the driver first
sudo pacman -S libfprint                       # replaces libfprint-tod (answer yes); fprintd keeps working
# or, to drop fingerprint support altogether: sudo pacman -Rns fprintd libfprint-tod
```
