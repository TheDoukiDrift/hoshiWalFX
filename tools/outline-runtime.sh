#!/bin/sh
# SPDX-License-Identifier: GPL-3.0-only
set -eu

mode=$1
cache=$2
root=$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd -P)
model="$cache/birefnet-general-lite.onnx"
if [ -e /etc/NIXOS ]; then
    runtime="$cache/runtime"
else
    runtime="$cache/venv"
fi

case "$mode" in
    setup)
        umask 077
        mkdir -p -- "$cache"
        if [ -e /etc/NIXOS ]; then
            command -v nix >/dev/null || { echo "Nix is not on PATH." >&2; exit 1; }
            nix --extra-experimental-features 'nix-command flakes' build \
                --no-write-lock-file --out-link "$runtime" "path:$root#outline-runtime"
        else
            command -v python3 >/dev/null || { echo "Install Python 3 and its venv module first." >&2; exit 1; }
            python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' \
                || { echo "Outline requires Python 3.11 or newer." >&2; exit 1; }
            python3 -m venv "$runtime" || { echo "Install your distribution's Python venv package." >&2; exit 1; }
            "$runtime/bin/python" -m pip --disable-pip-version-check install \
                --only-binary=:all: -r "$root/tools/outline-requirements.txt" >&2
        fi
        exec "$runtime/bin/python" "$root/tools/outline-setup.py" "$model"
        ;;
    warm)
        [ -x "$runtime/bin/python" ] && [ -f "$model" ] || exit 3
        exec "$runtime/bin/python" "$root/tools/outline-maps.py" "$cache" "$model"
        ;;
    *) exit 2 ;;
esac
