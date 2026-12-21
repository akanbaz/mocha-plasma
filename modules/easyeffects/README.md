# EasyEffects presets

Output presets for [EasyEffects](https://github.com/wwmm/easyeffects) from
[JackHack96/EasyEffects-Presets](https://github.com/JackHack96/EasyEffects-Presets):

| Preset | What it's for |
|---|---|
| Perfect EQ | A balanced EQ curve for music |
| Boosted | Stronger lows and highs |
| Advanced Auto Gain | Laptop speakers: fuller sound, even loudness across speech and music |
| Loudness+Autogain | Laptop speakers: loudness compensation, bass, auto gain, compressor, crossfeed |
| Dolby Atmos | A wider, roomier sound (EQ, bass, stereo widening, a little reverb) |
| Speaker Sync | Speakers: tightens timing and stereo image |

It installs the files and **never selects a preset**: open EasyEffects → **Presets** and load the one
you want.

The upstream presets that use impulse-response (`.irs`) files ("Bass Boosted", "Bass Enhancing +
Perfect EQ") are left out: those files were captured from commercial audio products and aren't ours
to pass on.

## How it installs

Downloads the presets from GitHub at a pinned commit (`1ac92c9`), checks each file against the SHA-256
in `sources.tsv`, and installs nothing at all if a single file doesn't match. It picks the preset
folder the way upstream's installer does: EasyEffects 8 and later use
`~/.local/share/easyeffects/output/`, older versions `~/.config/easyeffects/output/`; the Flatpak
uses its own folders under `~/.var/app/com.github.wwmm.easyeffects/`.

## Requirements

- EasyEffects (`easyeffects`, or the Flatpak). Without it the module skips cleanly and installs nothing.
- `curl`.

## Files it writes

In the preset folder (see above): `output/<preset>.json` for the six presets, and
`JackHack96-presets-LICENSE`. A preset of the same name you already had is backed up first. What it
added or replaced is recorded in `~/.local/state/mocha-plasma/modules/easyeffects/`.

## Undo

```bash
mocha-plasma remove easyeffects      # or: ./uninstall.sh
```

This removes the six presets (restoring any of yours it replaced) and leaves your other presets alone.
A preset you have loaded keeps playing until you pick another.

## Network

At install time only: one HTTPS download from `codeload.github.com` (GitHub's archive host) of
`JackHack96/EasyEffects-Presets` at the pinned commit. Nothing runs in the background.

## Updating the pin

Change `commit=` in `install.sh`, regenerate `sources.tsv` (`path<TAB>sha256` for each file used),
then run `./test.sh` and `MOCHA_TEST_NETWORK=1 ./test.sh`.

## Licence

The presets are MIT-licensed by their authors; the licence is installed next to them.
