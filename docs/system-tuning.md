# System tuning (optional, needs root)

These changes reach below your desktop: packages, services and files under `/etc`. Modules never
use root, so nothing here runs on its own. Each section says what it changes, how to check it worked,
and how to undo it. Run only the parts you want. Everything was tried on CachyOS with KDE Plasma 6.

What you can do **without** root is a module instead:
[`external-display`](../modules/external-display/README.md) makes a connected monitor the primary
display at every login.

- [CPU scheduler (sched-ext)](#cpu-scheduler-sched-ext)
- [Thermal daemon (Intel only)](#thermal-daemon-intel-only)
- [Power profile](#power-profile)
- [The BORE kernel](#the-bore-kernel)
- [Login screen on the external monitor](#login-screen-on-the-external-monitor)
- [Faster boot](#faster-boot)

## CPU scheduler (sched-ext)

A [sched-ext](https://github.com/sched-ext/scx) scheduler such as `scx_bpfland` keeps the desktop
responsive under load (builds, games, many browser tabs). CachyOS ships the tools (`scx-scheds`,
`scx-tools`, and the GUI **scx-manager**); `scx_loader` starts your choice at every boot.

```bash
sudo pacman -S --needed scx-scheds scx-tools
sudo mkdir -p /etc/scx_loader
printf 'default_sched = "scx_bpfland"\ndefault_mode = "Gaming"\n' | sudo tee /etc/scx_loader/config.toml
sudo systemctl enable --now scx_loader.service
```

The mode in `config.toml` is case-sensitive: `Auto`, `Gaming`, `PowerSave`, `LowLatency` or `Server`.
`Auto` is a good choice on a laptop that often runs on battery.

- **Check:** `scxctl get` says `running Bpfland in Gaming mode`.
- **Undo:** `sudo systemctl disable --now scx_loader.service && sudo rm /etc/scx_loader/config.toml`
  (the kernel's own scheduler takes over at once).

## Thermal daemon (Intel only)

`thermald` keeps recent Intel laptop CPUs out of thermal throttling and emergency shutdowns. It does
nothing useful on AMD, so check first:

```bash
grep -m1 vendor_id /proc/cpuinfo          # GenuineIntel → go ahead
sudo pacman -S --needed thermald
sudo systemctl enable --now thermald
```

- **Check:** `systemctl is-active thermald` says `active`.
- **Undo:** `sudo systemctl disable --now thermald && sudo pacman -R thermald`

## Power profile

`power-profiles-daemon` remembers the last profile you picked, so this is set once (no root needed;
the battery applet in the panel does the same):

```bash
powerprofilesctl set performance     # plugged in most of the time
powerprofilesctl set balanced        # a laptop you carry around (the default)
```

- **Check:** `powerprofilesctl get`.
- **Undo:** `powerprofilesctl set balanced`.

## The BORE kernel

CachyOS's `linux-cachyos-bore` kernels use the BORE scheduler tuned for desktop responsiveness;
the `-lto` build adds compiler optimisations. It installs **beside** your current kernel, so you can
always boot the old one.

```bash
sudo pacman -S --needed linux-cachyos-bore-lto linux-cachyos-bore-lto-headers
```

The package's bootloader hook adds a boot entry. Reboot and pick the new kernel once in the boot
menu; if `/boot/limine.conf` has `remember_last_entry: yes` it keeps booting it. Don't edit
`default_entry` by hand: Limine's tools rewrite that file on every kernel update.

- **Check:** `uname -r` ends in `-cachyos-bore-lto`, and `zcat /proc/config.gz | grep CONFIG_SCHED_BORE`
  shows `=y`.
- **Undo:** boot your previous kernel from the menu, then
  `sudo pacman -R linux-cachyos-bore-lto linux-cachyos-bore-lto-headers`.
- **Later:** once the new kernel has served you well, you may remove the old one the same way.
  Keep at least one kernel you know boots (CachyOS also offers `linux-cachyos-lts`).

## Login screen on the external monitor

With a laptop on a dock, the login screen can open on the laptop panel because the monitor isn't
ready yet when the login manager starts. [`docs/system/wait-external-display`](system/wait-external-display)
holds the login manager back until a docked monitor is connected: it returns at once when one is,
after one second when no USB-C dock is attached (so laptop-only boots aren't slowed), and after five
seconds at most.

Find your login manager first:

```bash
systemctl status display-manager | head -1    # e.g. plasmalogin.service or sddm.service
```

Then install the script and a drop-in for that service (here `plasmalogin.service`; use yours). The
commands run from a copy of this repository; with the AUR package the script is at
`/usr/share/doc/mocha-plasma/docs/system/wait-external-display`.

```bash
sudo install -D -m 0755 docs/system/wait-external-display /usr/local/sbin/wait-external-display
sudo mkdir -p /etc/systemd/system/plasmalogin.service.d
printf '[Service]\nExecStartPre=-/usr/local/sbin/wait-external-display\n' \
    | sudo tee /etc/systemd/system/plasmalogin.service.d/wait-external-display.conf
sudo systemctl daemon-reload
```

This adds the wait in front of what the service already does. The `-` before the path means a failing
script can never stop the login screen from starting. Plasma's login manager also runs
`udevadm settle --timeout=10` first, which waits for every device (up to 10 s). If boot time matters
to you, you can replace that wait with this one by putting an empty `ExecStartPre=` line before
the new one in the drop-in; keep it if anything else at login needs all devices ready.

- **Check:** reboot docked: the login screen appears on the monitor. `systemd-analyze blame | grep plasmalogin`
  shows how long it waited.
- **Undo:** `sudo rm -f /etc/systemd/system/plasmalogin.service.d/wait-external-display.conf /usr/local/sbin/wait-external-display && sudo systemctl daemon-reload`

## Faster boot

Optional, each with its trade-off:

- **NetworkManager-wait-online** holds back services that ask for a network until one is up. A desktop
  rarely needs it: `sudo systemctl disable NetworkManager-wait-online.service`. Undo: `enable` it again.
  Keep it if you mount network shares at boot.
- **Boot menu timeout:** Limine's `timeout:` in `/boot/limine.conf`. Two seconds still leaves time to
  pick another kernel or OS.
- **Boot splash:** removing `splash` from the `KERNEL_CMDLINE` line in `/etc/default/limine` and `plymouth` from
  `HOOKS` in `/etc/mkinitcpio.conf`, then `sudo limine-update`, saves a little time and shows boot
  messages instead. Undo by putting both back and running `sudo limine-update` again.
- **Find what's slow:** `systemd-analyze` and `systemd-analyze blame`. A USB drive plugged in at power-on
  can add seconds of firmware time.
