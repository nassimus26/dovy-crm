#!/bin/sh
# Builds Dovy CRM and starts it on http://127.0.0.1:8411.
#
#   ./run.sh                              build and start
#   ./run.sh --import FILE                load FILE (JSON) into the data first
#   ./run.sh --allow-sending              start with sending through Amazon SES on
#   ./run.sh --port 8500 --data DIR       other options go to dovy_crm as they are
#
# The compiler comes from the Dovy checkout beside this folder (../dovy, or
# DOVY_DIR); the build also needs its Dovy-DB sources. Your checkout is never
# changed: run.sh fetches origin/main into it and builds from a separate git
# worktree at $DOVY_DIR/target/crm-dovy (ignored by git), so the CRM always
# builds with the published compiler even when ../dovy holds other work.
# DOVY_REF=local builds ../dovy exactly as it is; DOVY_REF=<ref> picks a ref.
# Builds run under nice, so the machine stays usable; Cargo only rebuilds
# what changed.
set -e
cd "$(dirname "$0")"

DOVY_DIR="${DOVY_DIR:-../dovy}"
if [ ! -d "$DOVY_DIR" ]; then
    echo "Dovy CRM needs a Dovy checkout beside it. Get one with:" >&2
    echo "  git clone https://github.com/nassimus26/dovy.git $DOVY_DIR" >&2
    exit 1
fi

DOVY_REF="${DOVY_REF:-origin/main}"
SRC="$DOVY_DIR"
if [ "$DOVY_REF" != "local" ] && git -C "$DOVY_DIR" rev-parse --git-dir >/dev/null 2>&1; then
    if [ "$DOVY_REF" = "origin/main" ]; then
        echo "== Fetching origin/main into $DOVY_DIR"
        git -C "$DOVY_DIR" fetch --quiet origin main:refs/remotes/origin/main ||
            echo "   (fetch failed, using the origin/main already there)" >&2
    fi
    SRC="$(cd "$DOVY_DIR" && pwd)/target/crm-dovy"
    if [ ! -e "$SRC/.git" ]; then
        git -C "$DOVY_DIR" worktree prune
        mkdir -p "$DOVY_DIR/target"
        git -C "$DOVY_DIR" worktree add --detach --quiet "$SRC" "$DOVY_REF"
    else
        git -C "$SRC" checkout --detach --quiet "$DOVY_REF"
    fi
    echo "== Dovy sources: $DOVY_REF ($(git -C "$SRC" log --oneline -1))"
fi

if command -v cargo >/dev/null 2>&1; then
    echo "== Building the Dovy compiler in $SRC"
    (cd "$SRC" && nice -n 19 cargo build --release -p dovy_cli --bin dovy)
    DOVY="$SRC/target/release/dovy"
elif [ -x "$SRC/target/release/dovy" ]; then
    DOVY="$SRC/target/release/dovy"
else
    echo "Cargo (Rust) is needed to build the Dovy compiler: https://rustup.rs" >&2
    exit 1
fi

echo "== Building Dovy CRM"
nice -n 10 "$DOVY" build --release

IMPORT=""
DATA="data"
next_is_data=""
for a in "$@"; do
    if [ -n "$next_is_data" ]; then DATA="$a"; next_is_data=""; fi
    [ "$a" = "--data" ] && next_is_data=1
done
# Takes --import FILE out of the arguments; the rest go to dovy_crm.
n=$#
i=0
while [ $i -lt $n ]; do
    a="$1"; shift; i=$((i + 1))
    if [ "$a" = "--import" ]; then
        IMPORT="$1"; shift; i=$((i + 1))
    else
        set -- "$@" "$a"
    fi
done

if [ -n "$IMPORT" ]; then
    echo "== Importing $IMPORT"
    ./target/release/dovy_crm import "$IMPORT" --data "$DATA"
fi

echo "== Starting Dovy CRM (Ctrl+C to stop)"
exec ./target/release/dovy_crm "$@"
