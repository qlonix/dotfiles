#!/bin/bash
set -u

scripts_dir="$(CDPATH= cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)" || exit 0

# Rebuild the macOS helper when its inputs change.
if [[ "$(uname -s)" == Darwin ]]; then
    binary="$scripts_dir/get_location.app/Contents/MacOS/get_location"
    if [[ ! -f "$binary" ||
          "$scripts_dir/get_location.swift" -nt "$binary" ||
          "$scripts_dir/get_location.plist" -nt "$binary" ||
          "$scripts_dir/build_get_location.sh" -nt "$binary" ]]; then
        "$scripts_dir/build_get_location.sh" >> /tmp/tmux_bootstrap.log 2>&1
    fi
fi

# Restart the daemon to pick up code changes. The pattern is anchored
# to the daemon's exact command line so shells or editors that merely
# mention the file name are never matched.
pkill -f "^python3 ${scripts_dir}/tmux_daemon[.]py$" || true
sleep 0.3
nohup python3 "$scripts_dir/tmux_daemon.py" </dev/null >> /tmp/tmux_daemon.log 2>&1 &

exit 0
