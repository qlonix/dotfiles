#!/usr/bin/env python3
"""Keep AP-to-location mappings private by storing them only on this machine."""
import json
import os
import shutil
import subprocess
import sys
import tempfile

def _known_places_path():
    config = os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config")
    return os.path.join(config, "tmux_daemon", "known_places.json")

def _load_places(path):
    try:
        with open(path, encoding="utf-8") as f:
            places = json.load(f)
    except FileNotFoundError:
        return []
    if not isinstance(places, list) or not all(isinstance(p, dict) for p in places):
        raise ValueError(f"Invalid place list in {path}")
    return places

def _save_places(path, places):
    directory = os.path.dirname(path)
    os.makedirs(directory, mode=0o700, exist_ok=True)
    tmp = tempfile.NamedTemporaryFile(mode="w", encoding="utf-8", dir=directory, delete=False)
    try:
        with tmp:
            json.dump(places, tmp, indent=2)
            tmp.write("\n")
        os.replace(tmp.name, path)
    except BaseException:
        os.unlink(tmp.name)
        raise

def _fields(line):
    fields = [""]
    chars = iter(line)
    for char in chars:
        if char == ":":
            fields.append("")
        elif char == "\\":
            fields[-1] += next(chars, "")
        else:
            fields[-1] += char
    return fields

def _scan():
    if not shutil.which("nmcli"):
        raise ValueError("nmcli is required to scan for Wi-Fi access points")
    out = subprocess.run(["nmcli", "-t", "-f", "BSSID,SSID,SIGNAL", "dev", "wifi", "list", "--rescan", "no"],
                         capture_output=True, text=True, timeout=10, check=True)
    aps = []
    for line in out.stdout.splitlines():
        try:
            bssid, ssid, signal = _fields(line)
            if bssid:
                aps.append((int(signal), ssid, bssid.upper()))
        except ValueError:
            continue
    if not aps:
        raise ValueError("No Wi-Fi access points found")
    return sorted(aps, key=lambda ap: ap[0], reverse=True)

def _select_bssids(aps):
    for i, (signal, ssid, bssid) in enumerate(aps, 1):
        print(f"{i:3}  {signal:3}  {ssid or '(hidden)'}  {bssid}")
    choice = input("Enter indices (comma or space separated), or a for signal >= 50: ").strip()
    if choice.lower() == "a":
        selected = [bssid for signal, _, bssid in aps if signal >= 50]
    else:
        selected = []
        for token in choice.replace(",", " ").split():
            if not token.isdecimal() or not 1 <= int(token) <= len(aps):
                raise ValueError(f"Invalid index: {token}")
            selected.append(aps[int(token) - 1][2])
    if not selected:
        raise ValueError("No access points selected")
    return list(dict.fromkeys(selected))

def _add(path, name, coords):
    try:
        lat, lon = map(float, coords.split(","))
    except ValueError:
        raise ValueError("Expected numeric LAT,LON")
    if not (-90 <= lat <= 90 and -180 <= lon <= 180):
        raise ValueError("Coordinates out of range")
    bssids = _select_bssids(_scan())
    places = _load_places(path)
    entry = {"name": name, "coords": coords, "bssids": bssids}
    # Preserve matching priority when updating a place.
    index = next((i for i, p in enumerate(places) if p.get("name") == name), len(places))
    places = [p for p in places if p.get("name") != name]
    places.insert(index, entry)
    _save_places(path, places)
    print(f"Saved {name} ({coords}, {len(bssids)} BSSIDs) to {path}")

def main():
    path = _known_places_path()
    try:
        if sys.argv[1:] == ["list"]:
            places = _load_places(path)
            if not places:
                print(f"No known places configured at {path}")
            for place in places:
                print(f"{place['name']}  {place['coords']}  {len(place['bssids'])} BSSIDs")
        elif len(sys.argv) == 4 and sys.argv[1] == "add":
            _add(path, sys.argv[2], sys.argv[3])
        else:
            print(f"Usage: {sys.argv[0]} add NAME LAT,LON | list", file=sys.stderr)
            return 2
    except (OSError, ValueError, KeyError, TypeError, EOFError, subprocess.SubprocessError) as e:
        print(f"Error: {e}", file=sys.stderr)
        return 1
    return 0

if __name__ == "__main__":
    sys.exit(main())
