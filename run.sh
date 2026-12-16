#!/bin/sh
# Builds Dovy CRM and starts it on http://127.0.0.1:8411.
#
#   ./run.sh                              build and start
#   ./run.sh --import FILE                load FILE (JSON) into the data first
#   ./run.sh --allow-sending              start with sending through Amazon SES on
#   ./run.sh --port 8500 --data DIR       other options go to dovy_crm as they are
#
# It uses the Dovy checkout beside this folder (../dovy), as the build
# needs its Dovy-DB sources, and builds that checkout's compiler first
# (with nice, so the machine stays usable). Cargo only rebuilds it when
# ../dovy changed.
set -e
cd "$(dirname "$0")"

DOVY_DIR="${DOVY_DIR:-../dovy}"
if [ ! -d "$DOVY_DIR" ]; then
    echo "Dovy CRM needs a Dovy checkout beside it. Get one with:" >&2
    echo "  git clone https://github.com/nassimus26/dovy.git $DOVY_DIR" >&2
    exit 1
fi

if command -v cargo >/dev/null 2>&1; then
    echo "== Building the Dovy compiler in $DOVY_DIR"
    (cd "$DOVY_DIR" && nice -n 19 cargo build --release -p dovy_cli --bin dovy)
    DOVY="$DOVY_DIR/target/release/dovy"
elif [ -x "$DOVY_DIR/target/release/dovy" ]; then
    DOVY="$DOVY_DIR/target/release/dovy"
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
