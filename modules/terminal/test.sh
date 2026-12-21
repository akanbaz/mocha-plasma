#!/usr/bin/env bash
# Contract test for the terminal module. Uses a throwaway HOME only.
set -euo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

fail() { printf 'FAIL: %s\n' "$*" >&2; exit 1; }
pass() { printf 'PASS: %s\n' "$*"; }

setup_home() {
    local base=$1
    rm -rf "$base"
    mkdir -p "$base"
    export HOME="$base"
    export XDG_CONFIG_HOME="$HOME/.config"
    export XDG_DATA_HOME="$HOME/.local/share"
    export XDG_STATE_HOME="$HOME/.local/state"
    export XDG_CACHE_HOME="$HOME/.cache"
}

manifest_path() {
    printf '%s/mocha-plasma/modules/terminal/manifest.tsv' "$XDG_STATE_HOME"
}

state_dir() {
    printf '%s/mocha-plasma/modules/terminal' "$XDG_STATE_HOME"
}

target_paths() {
    printf '%s\n' \
        "$XDG_CONFIG_HOME/starship.toml" \
        "$XDG_CONFIG_HOME/alacritty/alacritty.toml" \
        "$XDG_CONFIG_HOME/fish/conf.d/starship.fish" \
        "$XDG_DATA_HOME/konsole/Fish.profile" \
        "$XDG_DATA_HOME/konsole/CatppuccinMocha.colorscheme" \
        "$XDG_CONFIG_HOME/fastfetch/config.jsonc"
}

# --- dry-run creates nothing ---
setup_home "$TMP/dry"
bash "$ROOT/install.sh" --dry-run >/dev/null
[ -z "$(find "$HOME" -mindepth 1 -print -quit)" ] || fail "dry-run created files under HOME"
[ ! -e "$XDG_STATE_HOME" ] || fail "dry-run created state dir"
pass "dry-run creates nothing"

# --- install writes files and manifest ---
setup_home "$TMP/install"
bash "$ROOT/install.sh" >/dev/null
while IFS= read -r dest; do
    [ -f "$dest" ] || fail "missing after install: $dest"
done < <(target_paths)
[ -f "$(manifest_path)" ] || fail "manifest missing after install"
rows=$(wc -l <"$(manifest_path)")
[ "$rows" -eq 6 ] || fail "expected 6 manifest rows, got $rows"
cmp -s "$ROOT/files/starship.toml" "$XDG_CONFIG_HOME/starship.toml" || fail "starship.toml content mismatch"
cmp -s "$ROOT/files/config.jsonc" "$XDG_CONFIG_HOME/fastfetch/config.jsonc" || fail "fastfetch config mismatch"
if grep -q 'ak.txt' "$XDG_CONFIG_HOME/fastfetch/config.jsonc"; then
    fail "fastfetch config still references ak.txt"
fi
[ ! -e "$XDG_CONFIG_HOME/fastfetch/ak.txt" ] || fail "ak.txt was installed"
pass "install writes files and manifest"

# --- second install is idempotent ---
before_rows=$(cat "$(manifest_path)")
bash "$ROOT/install.sh" >/dev/null
after_rows=$(cat "$(manifest_path)")
[ "$before_rows" = "$after_rows" ] || fail "second install changed manifest rows"
[ "$(wc -l <<<"$after_rows")" -eq 6 ] || fail "duplicate manifest rows after second install"
pass "second install exits 0 without duplicate rows"

# --- pre-existing file restored byte-for-byte; added files removed ---
setup_home "$TMP/restore"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME/konsole"
printf 'original-starship-bytes\n' >"$XDG_CONFIG_HOME/starship.toml"
printf 'original-konsole-bytes\n' >"$XDG_DATA_HOME/konsole/Fish.profile"
cp -a "$XDG_CONFIG_HOME/starship.toml" "$TMP/starship.orig"
cp -a "$XDG_DATA_HOME/konsole/Fish.profile" "$TMP/fishprofile.orig"

bash "$ROOT/install.sh" >/dev/null
grep -q $'^replaced\t'"$XDG_CONFIG_HOME/starship.toml"$'\t' "$(manifest_path)" \
    || fail "pre-existing starship.toml not recorded as replaced"
grep -q $'^added\t'"$XDG_CONFIG_HOME/alacritty/alacritty.toml"$'\t' "$(manifest_path)" \
    || fail "new alacritty.toml not recorded as added"

# first backup must survive a second install
bash "$ROOT/install.sh" >/dev/null
backup_starship=$(awk -F '\t' -v d="$XDG_CONFIG_HOME/starship.toml" '$2 == d { print $3 }' "$(manifest_path)")
[ -f "$backup_starship" ] || fail "backup missing for starship.toml"
cmp -s "$TMP/starship.orig" "$backup_starship" || fail "second install overwrote the first backup"

bash "$ROOT/uninstall.sh" >/dev/null
cmp -s "$TMP/starship.orig" "$XDG_CONFIG_HOME/starship.toml" || fail "starship.toml not restored byte-for-byte"
cmp -s "$TMP/fishprofile.orig" "$XDG_DATA_HOME/konsole/Fish.profile" || fail "Fish.profile not restored byte-for-byte"
[ ! -e "$XDG_CONFIG_HOME/alacritty/alacritty.toml" ] || fail "added alacritty.toml still present"
[ ! -e "$XDG_CONFIG_HOME/fish/conf.d/starship.fish" ] || fail "added starship.fish still present"
[ ! -e "$XDG_DATA_HOME/konsole/CatppuccinMocha.colorscheme" ] || fail "added colourscheme still present"
[ ! -e "$XDG_CONFIG_HOME/fastfetch/config.jsonc" ] || fail "added fastfetch config still present"
[ ! -e "$(state_dir)" ] || fail "state dir still present after uninstall"
pass "uninstall restores replaced files and removes added ones"

# --- second uninstall exits 0 ---
bash "$ROOT/uninstall.sh" >/dev/null
pass "second uninstall exits 0"

# --- uninstall --dry-run changes nothing ---
setup_home "$TMP/undodry"
bash "$ROOT/install.sh" >/dev/null
bash "$ROOT/uninstall.sh" --dry-run >/dev/null
[ -f "$XDG_CONFIG_HOME/starship.toml" ] || fail "uninstall --dry-run removed files"
[ -f "$(manifest_path)" ] || fail "uninstall --dry-run removed manifest"
pass "uninstall --dry-run changes nothing"

# --- XDG overrides are honoured ---
setup_home "$TMP/xdg"
export XDG_CONFIG_HOME="$TMP/xdg/custom-config"
export XDG_DATA_HOME="$TMP/xdg/custom-data"
export XDG_STATE_HOME="$TMP/xdg/custom-state"
bash "$ROOT/install.sh" >/dev/null
[ -f "$XDG_CONFIG_HOME/starship.toml" ] || fail "install ignored XDG_CONFIG_HOME"
[ -f "$XDG_DATA_HOME/konsole/Fish.profile" ] || fail "install ignored XDG_DATA_HOME"
[ -f "$(manifest_path)" ] || fail "install ignored XDG_STATE_HOME"
[ ! -e "$HOME/.config/starship.toml" ] || fail "install wrote default config path despite XDG override"
bash "$ROOT/uninstall.sh" >/dev/null
[ ! -e "$XDG_CONFIG_HOME/starship.toml" ] || fail "uninstall left XDG config behind"
pass "XDG paths honoured"

# --- missing optional tools are reported, not fatal ---
setup_home "$TMP/missing"
mkdir -p "$TMP/minbin"
for cmd in bash cp mkdir rm mv cat awk grep wc dirname basename mktemp env chmod find python3; do
    src=$(command -v "$cmd") || fail "need $cmd to build a restricted PATH"
    ln -s "$src" "$TMP/minbin/$cmd"
done
# install.sh uses bash builtins plus cp/mkdir/awk/dirname
out=$(PATH="$TMP/minbin" bash "$ROOT/install.sh")
printf '%s\n' "$out" | grep -q 'skip: starship not found' || fail "missing starship was not reported"
printf '%s\n' "$out" | grep -q 'skip: fish not found' || fail "missing fish was not reported"
[ -f "$XDG_CONFIG_HOME/starship.toml" ] || fail "install aborted when optional tools were missing"
PATH="$TMP/minbin" bash "$ROOT/uninstall.sh" >/dev/null
pass "missing optional tools reported, not fatal"

setup_home "$TMP/symlink"
mkdir -p "$TMP/dotfiles" "$XDG_CONFIG_HOME"
printf 'my-managed-starship\n' >"$TMP/dotfiles/starship.toml"
ln -s "$TMP/dotfiles/starship.toml" "$XDG_CONFIG_HOME/starship.toml"
bash "$ROOT/install.sh" >/dev/null
[ "$(cat "$TMP/dotfiles/starship.toml")" = my-managed-starship ] || fail "install wrote through a symlinked dotfile"
[ ! -L "$XDG_CONFIG_HOME/starship.toml" ] || fail "symlink not replaced by the module's file"
bash "$ROOT/uninstall.sh" >/dev/null
[ "$(readlink "$XDG_CONFIG_HOME/starship.toml")" = "$TMP/dotfiles/starship.toml" ] || fail "symlink not restored"
pass "a symlinked dotfile is replaced, not written through, and comes back on uninstall"

setup_home "$TMP/edits"
bash "$ROOT/install.sh" >/dev/null
printf '# my tweak\n' >>"$XDG_CONFIG_HOME/starship.toml"
out=$(bash "$ROOT/install.sh")
[[ $out == *"kept your edited $XDG_CONFIG_HOME/starship.toml"* ]] || fail "update did not report keeping the edit"
saved=$(find "$XDG_STATE_HOME/mocha-plasma/edited/terminal" -type f -name '*starship.toml.*' | head -1)
[ -n "$saved" ] && grep -q '# my tweak' "$saved" || fail "edited file not kept"
bash "$ROOT/uninstall.sh" >/dev/null
[ -f "$saved" ] || fail "uninstall deleted the kept edit"
pass "an update keeps a copy of a file you edited, and uninstall leaves it"

pass "all terminal module contract checks"
