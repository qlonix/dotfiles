#!/bin/sh
set -u

case ${1-} in
    -h|--help)
        echo "Usage: $0 [-h|--help]"
        echo "Back up conflicting files, link dotfiles, set up location tools and reload running tmux."
        exit 0 ;;
esac

warnings=0
failures=0
backup_dir=
warn() {
    warnings=$((warnings + 1))
    printf 'Warning: %s\n' "$*" >&2
}

CDPATH=
repo_dir=$(cd -P "$(dirname "$0")" && pwd -P) || {
    echo "Cannot locate checkout to link dotfiles." >&2
    exit 1
}
echo "Installing from $repo_dir"
expected="$HOME/dotfiles"
if [ "$expected" -ef "$repo_dir" ]; then
    echo "OK: $expected resolves to this checkout."
elif [ -e "$expected" ] || [ -L "$expected" ]; then
    warn ".tmux.conf will use scripts from $expected, not this checkout ($repo_dir)."
elif ln -s "$repo_dir" "$expected"; then
    echo "Linked $expected -> $repo_dir for .tmux.conf scripts."
else
    warn "Cannot create $expected for .tmux.conf scripts."
fi

backup() {
    if [ -z "$backup_dir" ]; then
        root="$HOME/.dotfiles-backup"
        mkdir -p "$root" || return 1
        # Never merge two runs' backups, even within the same second.
        stamp=$(date +%Y%m%d-%H%M%S) || return 1
        if [ -e "$root/$stamp" ] || [ -L "$root/$stamp" ]; then
            sleep 1
            stamp=$(date +%Y%m%d-%H%M%S) || return 1
        fi
        mkdir "$root/$stamp" || return 1
        backup_dir="$root/$stamp"
    fi
    mv "$1" "$backup_dir/$2" || return 1
    echo "Backed up $1 to $backup_dir/$2"
}

for name in .zshenv .zshrc .vimrc .tmux.conf .screenrc .nethackrc; do
    src="$repo_dir/$name"
    dest="$HOME/$name"
    if [ -L "$dest" ] && [ "$dest" -ef "$src" ]; then
        echo "OK: $dest already links to $src"
        continue
    fi
    if [ -e "$dest" ] || [ -L "$dest" ]; then
        if ! backup "$dest" "$name"; then
            echo "Error: cannot back up $dest, skipping link." >&2
            failures=$((failures + 1))
            continue
        fi
    fi
    if ln -s "$src" "$dest"; then
        echo "Linked $dest -> $src"
    else
        echo "Error: cannot link $dest -> $src" >&2
        failures=$((failures + 1))
    fi
done

find_demo() {
    for base do
        demo="$base/geoclue-2.0/demos/where-am-i"
        if [ -f "$demo" ] && [ -x "$demo" ]; then
            echo "OK: found $demo"
            return 0
        fi
    done
    return 1
}

setup_linux() {
    if ! find_demo /usr/lib /usr/libexec /usr/local/lib /usr/local/libexec; then
        if [ -z "${DISPLAY-}${WAYLAND_DISPLAY-}" ]; then
            echo "Skipping missing GeoClue demo tools on a headless machine."
        elif command -v apt-get >/dev/null 2>&1; then
            echo "Installing geoclue-2.0-demo with sudo for tmux weather (where-am-i is missing)."
            sudo apt-get install -y geoclue-2.0-demo || warn "GeoClue demo installation failed."
        else
            echo "No apt-get or where-am-i. Install geoclue-2.0-demo manually."
        fi
    fi

    conf=/etc/geoclue/geoclue.conf
    if [ ! -f "$conf" ]; then
        echo "Skipping BeaconDB setup: $conf is absent."
    elif grep -q '^url=' "$conf"; then
        echo "Leaving $conf unchanged: active url= already present."
    elif [ "$?" -ne 1 ]; then
        warn "Cannot check active URL in $conf, leaving it unchanged."
    elif grep -q '^#url=https://location\.services\.mozilla\.com' "$conf"; then
        echo "Replacing the retired Mozilla endpoint with BeaconDB in $conf using sudo."
        sudo sed -i 's|^#url=https://location.services.mozilla.com.*|url=https://api.beacondb.net/v1/geolocate|' /etc/geoclue/geoclue.conf ||
            warn "Failed to configure BeaconDB."
    elif [ "$?" -ne 1 ]; then
        warn "Cannot check Mozilla endpoint in $conf."
    else
        echo "Skipping BeaconDB setup: no commented Mozilla URL in $conf."
    fi
}

os=$(uname -s)
if [ -e "$HOME/.oh-my-zsh" ] || [ -L "$HOME/.oh-my-zsh" ]; then
    echo "OK: $HOME/.oh-my-zsh already exists."
elif [ "$os" = Darwin ] || [ -n "${DISPLAY-}${WAYLAND_DISPLAY-}" ]; then
    if command -v git >/dev/null 2>&1; then
        echo "Cloning Oh My Zsh into $HOME/.oh-my-zsh."
        git clone --depth=1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh" ||
            warn "Failed to clone Oh My Zsh."
    else
        warn "Cannot clone Oh My Zsh because git is missing."
    fi
else
    echo "Skipping Oh My Zsh on a headless machine. Using the hand-written zsh config."
fi

echo "Checking location tools for $os"
case "$os" in
    Darwin)
        scripts="$repo_dir/scripts"
        build="$scripts/build_get_location.sh"
        contents="$scripts/get_location.app/Contents"
        binary="$contents/MacOS/get_location"
        if ! command -v swiftc >/dev/null 2>&1; then
            warn "swiftc missing. Install Xcode Command Line Tools for the tmux weather location helper."
        elif [ -x "$binary" ] && [ -f "$contents/Info.plist" ] &&
             [ ! "$build" -nt "$binary" ] && [ ! "$scripts/get_location.swift" -nt "$binary" ] &&
             [ ! "$scripts/get_location.plist" -nt "$binary" ] &&
             codesign --verify "$scripts/get_location.app" 2>/dev/null; then
            echo "OK: get_location.app is up to date."
        else
            echo "Building get_location.app for tmux weather."
            "$build" || warn "Failed to build the CoreLocation helper."
        fi ;;
    Linux) setup_linux ;;
    FreeBSD)
        find_demo /usr/local/libexec /usr/local/lib ||
            echo "Missing where-am-i. Install it manually with pkg install geoclue." ;;
    *) echo "Skipping OS-specific setup for $os." ;;
esac

if command -v tmux >/dev/null 2>&1 && tmux list-sessions >/dev/null 2>&1; then
    echo "Reloading $HOME/.tmux.conf to restart the weather daemon."
    tmux source-file "$HOME/.tmux.conf" || warn "tmux reload failed."
else
    echo "Skipping reload: tmux is absent or no server is running."
fi

echo "Done: $failures dotfile link failures, $warnings warnings."
[ "$failures" -eq 0 ]
