#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-2.0-or-later
# Local acceptance harness for the Mocha for Plasma merge.
#
# Runs every check that needs no running Plasma and no private user config. All scratch
# work goes to a mktemp dir; HOME, the XDG dirs and the session bus are redirected there, so
# nothing here can write into the real user's config or reach plasmashell. No network, no
# privileges. Plasma-level tests (tools/test-load.sh, tools/test-migrate.sh,
# dock/scripts/smoke-test.sh) run their own isolated session and are not part of this harness.
#
#   tools/check.sh              run all checks
#   tools/check.sh --help       usage
#   tools/check.sh --selftest   break a shell file in a temp copy and verify we catch it

set -uo pipefail

usage() {
    cat <<'EOF'
Usage: tools/check.sh [--help | --selftest]

Run the local acceptance checks for Mocha for Plasma (no running Plasma needed):

  bash-syntax      bash -n on ./mocha-plasma and every *.sh in the repo
  shellcheck       shellcheck -S warning on the same files, one line per finding (SKIP if not installed)
  python-compile   in-memory compile() of every *.py in tools/, modules/, dock/, widgets/ and common/
  build            python3 tools/build.py
  gen-style-check  python3 tools/gen-style.py --check
  dock-lint        bash dock/scripts/lint.sh
  module-tests     bash modules/*/test.sh, each in a throwaway HOME
  json-validity    json.load() on every module.json and metadata.json
  pinned-helper    every modules/*/pinned.sh copy is identical

Each check prints PASS, FAIL (with the command and the last lines of output) or
SKIP (with a reason), and the run ends with "passed N, failed N, skipped N".
Exit status is 0 only when no check failed; SKIPs do not fail.

  --help       show this text and exit
  --selftest   copy the tree to a temp dir, inject a shell syntax error there,
               run that copy's harness and require it to fail; the working tree
               is left untouched
EOF
}

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd) || exit 1
cd "$ROOT" || exit 1

passed=0
failed=0
skipped=0

pass() {
    printf 'PASS %s\n  command: %s\n' "$1" "$2"
    passed=$((passed + 1))
}

skip() {
    printf 'SKIP %s (%s)\n' "$1" "$2"
    [[ -n ${3:-} ]] && printf '  command: %s\n' "$3"
    skipped=$((skipped + 1))
}

fail() {
    printf 'FAIL %s\n  command: %s\n  output (last lines):\n' "$1" "$2"
    if [[ -s $3 ]]; then
        local lines
        lines=$(wc -l < "$3")
        if ((lines <= 80)); then
            sed 's/^/    /' "$3"
        else
            tail -n 80 "$3" | sed 's/^/    /'
        fi
    else
        printf '    (no output)\n'
    fi
    failed=$((failed + 1))
}

summary() {
    printf 'passed %d, failed %d, skipped %d\n' "$passed" "$failed" "$skipped"
    ((failed == 0))
}

# "bash -n <files...>", "shellcheck -S warning <files...>", etc., for readable logs.
cmd_with_files() {
    local prefix=$1
    shift
    printf '%s' "$prefix"
    printf ' %q' "$@"
}

scratch=$(mktemp -d -t mocha-check.XXXXXX) || exit 1
trap 'rm -rf "$scratch"' EXIT
export HOME="$scratch/home"
export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share" \
       XDG_CACHE_HOME="$HOME/.cache" XDG_STATE_HOME="$HOME/.local/state"
export PYTHONDONTWRITEBYTECODE=1
# No check may reach the running desktop: point the session bus at a socket that doesn't exist.
export DBUS_SESSION_BUS_ADDRESS="unix:path=$scratch/no-bus" TMPDIR="$scratch"
mkdir -p "$HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_STATE_HOME" || exit 1

SHELL_FILES=()
PY_FILES=()
JSON_FILES=()

# Generated dirs are skipped everywhere; modules/ may not exist yet.
collect_files() {
    local f d roots=()
    case $1 in
        shell)
            [[ -f ./mocha-plasma ]] && SHELL_FILES+=("./mocha-plasma")
            while IFS= read -r -d '' f; do SHELL_FILES+=("$f"); done < <(
                find . -type d \( -name .git -o -name build -o -name dist -o -name __pycache__ \) -prune -o \
                     -type f -name '*.sh' -print0 | LC_ALL=C sort -z)
            ;;
        python)
            for d in tools modules dock widgets common; do [[ -d $d ]] && roots+=("$d"); done
            if ((${#roots[@]})); then
                while IFS= read -r -d '' f; do PY_FILES+=("$f"); done < <(
                    find "${roots[@]}" -type d \( -name build -o -name dist -o -name __pycache__ -o -name .git \) -prune -o \
                         -type f -name '*.py' -print0 | LC_ALL=C sort -z)
            fi
            ;;
        json)
            while IFS= read -r -d '' f; do JSON_FILES+=("$f"); done < <(
                find . -type d \( -name .git -o -name build -o -name dist -o -name __pycache__ \) -prune -o \
                     -type f \( -name module.json -o -name metadata.json \) -print0 | LC_ALL=C sort -z)
            ;;
    esac
}

run_checks() {
    local log=$scratch/check.log cmd t id h mlog details c
    collect_files shell
    collect_files python
    collect_files json

    # 1. bash syntax: the CLI (no extension) plus every .sh under the repo.
    cmd=$(cmd_with_files 'bash -n (each of)' "${SHELL_FILES[@]}")
    if ((${#SHELL_FILES[@]} == 0)); then
        skip bash-syntax "no shell files found" "$cmd"
    elif (rc=0; for f in "${SHELL_FILES[@]}"; do bash -n "$f" || rc=1; done; exit "$rc") >"$log" 2>&1; then
        # one file per call: "bash -n a b" checks only a and hands b to it as an argument
        pass bash-syntax "$cmd"
    else
        fail bash-syntax "$cmd" "$log"
    fi

    # 2. shellcheck on exactly the same set, only when installed.
    cmd=$(cmd_with_files 'shellcheck -f gcc -S warning' "${SHELL_FILES[@]}")   # one line per finding
    if ! command -v shellcheck >/dev/null 2>&1; then
        skip shellcheck "shellcheck not installed" "$cmd"
    elif shellcheck -f gcc -S warning "${SHELL_FILES[@]}" >"$log" 2>&1; then
        pass shellcheck "$cmd"
    else
        fail shellcheck "$cmd" "$log"
    fi

    # 3. Python syntax, compiled in memory so no __pycache__ is left in the tree.
    #    (python3 -m py_compile writes .pyc even with PYTHONDONTWRITEBYTECODE=1.)
    cmd="$(cmd_with_files 'python3 -' "${PY_FILES[@]}")  # compile(open(f).read(), f, 'exec') per file"
    if ((${#PY_FILES[@]} == 0)); then
        skip python-compile "no .py files found" "$cmd"
    elif python3 - "${PY_FILES[@]}" >"$log" 2>&1 <<'PY'
import sys
bad = []
for path in sys.argv[1:]:
    try:
        with open(path, encoding="utf-8") as fh:
            compile(fh.read(), path, "exec")
    except Exception as exc:
        bad.append("%s: %s" % (path, exc))
for line in bad:
    print(line)
sys.exit(1 if bad else 0)
PY
    then
        pass python-compile "$cmd"
    else
        fail python-compile "$cmd" "$log"
    fi

    # 4. Widget build (writes only gitignored build/ and dist/).
    cmd='python3 tools/build.py'
    if python3 tools/build.py >"$log" 2>&1; then
        pass build "$cmd"
    else
        fail build "$cmd" "$log"
    fi

    # 5. Kept styles must match the generator.
    cmd='python3 tools/gen-style.py --check'
    if python3 tools/gen-style.py --check >"$log" 2>&1; then
        pass gen-style-check "$cmd"
    else
        fail gen-style-check "$cmd" "$log"
    fi

    # 6. Dock lint (self-contained; skips tools it cannot find).
    cmd='bash dock/scripts/lint.sh'
    if bash dock/scripts/lint.sh >"$log" 2>&1; then
        pass dock-lint "$cmd"
    else
        fail dock-lint "$cmd" "$log"
    fi

    # 7. Every module contract test, each with its own throwaway HOME/XDG dirs.
    local module_tests=()
    for t in modules/*/test.sh; do
        [[ -f $t ]] && module_tests+=("$t")
    done
    if ((${#module_tests[@]} == 0)); then
        skip module-tests "no modules yet" 'bash modules/*/test.sh'
    else
        details=''
        for t in "${module_tests[@]}"; do
            id=${t#modules/}; id=${id%%/*}
            h="$scratch/home/$id"
            mkdir -p "$h/.config" "$h/.local/share" "$h/.local/state" "$h/.cache"
            mlog="$scratch/module-$id.log"
            c="HOME=$h XDG_CONFIG_HOME=$h/.config XDG_DATA_HOME=$h/.local/share XDG_STATE_HOME=$h/.local/state bash $t"
            if (cd "modules/$id" && env HOME="$h" XDG_CONFIG_HOME="$h/.config" \
                    XDG_DATA_HOME="$h/.local/share" XDG_STATE_HOME="$h/.local/state" \
                    XDG_CACHE_HOME="$h/.cache" bash "${t##*/}") >"$mlog" 2>&1; then
                :
            else
                details+="  command: $c"$'\n'"  output (last lines):"$'\n'
                details+=$(tail -n 80 "$mlog" | sed 's/^/    /')$'\n'
            fi
        done
        if [[ -n $details ]]; then
            printf 'FAIL module-tests\n%s' "$details"
            failed=$((failed + 1))
        else
            pass module-tests "$(cmd_with_files 'bash modules/*/test.sh (temp HOME each)' "${module_tests[@]}")"
        fi
    fi

    # 8. The CLI's modules, --dry-run and apply, with stubbed Plasma tools.
    cmd='bash tools/test-cli.sh'
    if [[ ! -f tools/test-cli.sh ]]; then
        skip cli "tools/test-cli.sh not present" "$cmd"
    elif bash tools/test-cli.sh >"$log" 2>&1; then
        pass cli "$cmd"
    else
        fail cli "$cmd" "$log"
    fi

    # 9. Every module and widget metadata file must be valid JSON.
    cmd="$(cmd_with_files 'python3 -' "${JSON_FILES[@]}")  # json.load() per file"
    if ((${#JSON_FILES[@]} == 0)); then
        skip json-validity "no module.json or metadata.json found" "$cmd"
    elif python3 - "${JSON_FILES[@]}" >"$log" 2>&1 <<'PY'
import json, sys
bad = []
for path in sys.argv[1:]:
    try:
        with open(path, encoding="utf-8") as fh:
            json.load(fh)
    except Exception as exc:
        bad.append("%s: %s" % (path, exc))
for line in bad:
    print(line)
sys.exit(1 if bad else 0)
PY
    then
        pass json-validity "$cmd"
    else
        fail json-validity "$cmd" "$log"
    fi

    # 10. Modules that download from upstream share one helper; every copy must stay identical.
    mapfile -t pinned < <(find modules -mindepth 2 -maxdepth 2 -name pinned.sh 2>/dev/null | sort)
    cmd="cmp ${pinned[*]:-modules/*/pinned.sh}"
    if ((${#pinned[@]} < 2)); then
        skip pinned-helper "fewer than two modules use pinned.sh" "$cmd"
    else
        : >"$log"
        for f in "${pinned[@]:1}"; do cmp "${pinned[0]}" "$f" >>"$log" 2>&1 || true; done
        if [ -s "$log" ]; then fail pinned-helper "$cmd" "$log"; else pass pinned-helper "$cmd"; fi
    fi

    summary
}

selftest() {
    local tmp copy out target candidate rc=0
    tmp=$(mktemp -d -t mocha-selftest.XXXXXX) || {
        printf 'FAIL selftest (cannot create temp dir)\n'
        return 1
    }
    copy="$tmp/repo"
    out="$tmp/out.log"
    mkdir -p "$copy" || { printf 'FAIL selftest (cannot create temp copy)\n'; rm -rf "$tmp"; return 1; }

    if ! { tar -C "$ROOT" --exclude='./.git' --exclude='./build' --exclude='./dist' \
                  --exclude='./dock/dist' --exclude='./smoke-logs' --exclude='__pycache__' \
                  -cf - . | tar -C "$copy" -xf -; } >"$out" 2>&1; then
        printf 'FAIL selftest (tree copy failed)\n  output (last lines):\n'
        tail -n 20 "$out" | sed 's/^/    /'
        rm -rf "$tmp"
        return 1
    fi

    # Break a checked shell file in the copy, never the harness itself.
    for candidate in tools/test-load.sh tools/test-migrate.sh; do
        if [[ -f $copy/$candidate ]]; then target=$candidate; break; fi
    done
    if [[ -z ${target:-} ]]; then
        while IFS= read -r -d '' candidate; do
            [[ $candidate == ./tools/check.sh ]] && continue
            target=${candidate#./}
            break
        done < <(cd "$copy" && find . -type f -name '*.sh' -print0 | LC_ALL=C sort -z)
    fi
    if [[ -z ${target:-} ]]; then
        printf 'FAIL selftest (no .sh file in the copy to break)\n'
        rm -rf "$tmp"
        return 1
    fi

    printf '\nif then\n' >>"$copy/$target"
    if bash -n "$copy/$target" >/dev/null 2>&1; then
        printf 'FAIL selftest (injected text did not break %s)\n' "$target"
        rm -rf "$tmp"
        return 1
    fi

    # Child mode: the env guard stops the copy's harness from running the selftest again.
    MOCHA_CHECK_CHILD=1 bash "$copy/tools/check.sh" >"$out" 2>&1
    local child_rc=$?
    if ((child_rc != 0)) && grep -q '^FAIL bash-syntax' "$out" && grep -Fq -- "$target" "$out"; then
        printf 'PASS selftest (broke %s; child exited %d with FAIL bash-syntax)\n' "$target" "$child_rc"
        rc=0
    else
        printf 'FAIL selftest (broke %s; child exited %d; expected FAIL bash-syntax)\n' "$target" "$child_rc"
        printf '  output (last lines):\n'
        tail -n 20 "$out" | sed 's/^/    /'
        rc=1
    fi
    rm -rf "$tmp"
    return "$rc"
}

case ${1:-} in
    -h|--help)
        usage
        exit 0
        ;;
    --selftest)
        # A child harness never runs the selftest: no recursion.
        if [[ -z ${MOCHA_CHECK_CHILD:-} ]]; then
            selftest
            exit $?
        fi
        ;;
    '')
        ;;
    *)
        printf 'tools/check.sh: unknown argument: %s (try --help)\n' "${1:-}" >&2
        exit 2
        ;;
esac

run_checks
exit $?
