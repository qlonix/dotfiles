#!/usr/bin/env python3
import json
import os
import socket
import subprocess
import sys
import threading
import time
import urllib.request

# Map weather emojis to safe, default-colorful versions that do not need Variation Selector-16 (U+FE0F)
EMOJI_MAPPING = {
    "☀️": "🌞",
    "☁️": "⛅",
    "🌫️": "🌁",
    "🌦️": "☔",
    "🌨️": "⛄",
    "🌧️": "☔",
    "⛈️": "⚡",
    "❄️": "⛄",
    "☀": "🌞",
    "☁": "⛅",
    "🌫": "🌁",
    "🌦": "☔",
    "🌨": "⛄",
    "🌧": "☔",
    "⛈": "⚡",
    "❄": "⛄"
}

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))

def _is_number(s):
    try:
        float(s)
        return True
    except ValueError:
        return False

def _coords_from_helper():
    """macOS: CoreLocation helper built from get_location.swift."""
    helper = os.path.join(SCRIPT_DIR, "get_location.app", "Contents", "MacOS", "get_location")
    if os.path.isfile(helper) and os.access(helper, os.X_OK):
        try:
            out = subprocess.run([helper], capture_output=True, text=True, timeout=20)
            if out.returncode == 0:
                lat, lon = out.stdout.strip().split(",")
                return f"{float(lat):.4f},{float(lon):.4f}"
        except Exception:
            pass
    return None

def _coords_from_geoclue():
    """Linux / FreeBSD: GeoClue2 demo tool, if installed."""
    for cand in ("/usr/lib/geoclue-2.0/demos/where-am-i",
                 "/usr/libexec/geoclue-2.0/demos/where-am-i",
                 "/usr/local/lib/geoclue-2.0/demos/where-am-i",
                 "/usr/local/libexec/geoclue-2.0/demos/where-am-i"):
        if os.path.isfile(cand) and os.access(cand, os.X_OK):
            try:
                out = subprocess.run([cand, "-t", "10"], capture_output=True, text=True, timeout=20)
                lat = lon = None
                for line in out.stdout.splitlines():
                    if ":" not in line:
                        continue
                    key, val = line.split(":", 1)
                    val = val.strip().replace("°", "").split()
                    if not val:
                        continue
                    if key.strip() == "Latitude":
                        lat = val[0]
                    elif key.strip() == "Longitude":
                        lon = val[0]
                if lat and lon:
                    return f"{float(lat):.4f},{float(lon):.4f}"
            except Exception:
                pass
    return None

def get_coords():
    """Best-effort current location as 'lat,lon', or None (IP fallback)."""
    if sys.platform == "darwin":
        return _coords_from_helper()
    if sys.platform.startswith("linux") or "freebsd" in sys.platform:
        return _coords_from_geoclue()
    return None

def resolve_city_name(coords):
    """Reverse-geocode 'lat,lon' to a municipality name, or None.

    Uses OpenStreetMap Nominatim at city zoom level. Called at most once
    per weather fetch (15 min), with an identifying User-Agent, per the
    Nominatim usage policy.
    """
    try:
        lat, lon = coords.split(",")
        req = urllib.request.Request(
            "https://nominatim.openstreetmap.org/reverse?format=jsonv2"
            f"&lat={lat}&lon={lon}&zoom=10",
            headers={"User-Agent": "tmux_daemon_qlo (dotfiles weather widget)",
                     "Accept-Language": "ja"}
        )
        with urllib.request.urlopen(req, timeout=5) as response:
            data = json.loads(response.read().decode('utf-8'))
        addr = data.get("address", {})
        for key in ("city", "town", "village", "county"):
            if addr.get(key):
                return addr[key]
    except Exception:
        pass
    return None

def fetch_weather():
    try:
        # Prefer device location (CoreLocation / GeoClue) over wttr.in's
        # IP-based guess, which can be off by a whole city.
        coords = get_coords()
        url = "https://wttr.in/" + (coords if coords else "") + "?format=%l:+%c+%t"
        # Fetch weather from wttr.in with location name (%l), emoji (%c) and temperature (%t)
        # User-Agent is set to curl to get the simple plain text response
        req = urllib.request.Request(
            url,
            headers={"User-Agent": "curl/7.79.1"}
        )
        with urllib.request.urlopen(req, timeout=5) as response:
            weather_data = response.read().decode('utf-8').strip()
            # Clean up extra whitespace/newlines
            weather_data = " ".join(weather_data.split())
            
            # Extract city name and weather parts
            parts = weather_data.split(":", 1)
            if len(parts) == 2:
                loc = parts[0].strip()
                rest = parts[1].strip()
                # Get the first part before the comma (e.g. "Tsu" from "Tsu, Mie, JP")
                city = loc.split(",")[0].strip()
                if coords:
                    # For coordinate queries %l just echoes the coordinates,
                    # so resolve the municipality name by reverse geocoding.
                    city = resolve_city_name(coords) or ""
                # Use the name only when it looks like a real place name:
                # wttr.in puts raw coordinates in %l when it cannot resolve
                # a name, and split(",") would leave a bare latitude ("34.72")
                # as the "city". In that case show weather + temperature only.
                # The length limit avoids status bar overflow.
                if city and len(city) < 20 and not _is_number(city):
                    weather_data = f"{city} {rest}"
                else:
                    weather_data = rest
            
            # Map emojis
            for old_emoji, new_emoji in EMOJI_MAPPING.items():
                weather_data = weather_data.replace(old_emoji, new_emoji)
            
            # Strip any remaining Variation Selector 16 (U+FE0F)
            weather_data = weather_data.replace("\ufe0f", "")
            
            if weather_data and "html" not in weather_data.lower() and len(weather_data) < 35:
                with open("/tmp/tmux_weather", "w") as f:
                    f.write(weather_data)
    except Exception:
        # Ignore errors to keep daemon running
        pass

def weather_loop():
    while True:
        fetch_weather()
        # Fetch every 15 minutes (900 seconds)
        time.sleep(900)

def notification_loop():
    # Clear any old notification file on startup
    if os.path.exists("/tmp/tmux_notification"):
        try:
            os.remove("/tmp/tmux_notification")
        except Exception:
            pass

    # Start dbus-monitor for notification interface method calls
    try:
        proc = subprocess.Popen(
            ["dbus-monitor", "type='method_call',interface='org.freedesktop.Notifications',member='Notify'"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True
        )
    except Exception as e:
        sys.stderr.write(f"Failed to start dbus-monitor: {e}\n")
        return

    def clean_string(s):
        s = s.strip()
        if s.startswith('"') and s.endswith('"'):
            return s[1:-1]
        return s

    app_name = ""
    summary = ""
    body = ""
    state = 0  # 0: waiting, 1: got app_name, 2: got replaces_id, 3: got app_icon, 4: got summary, 5: got body

    # Read output of dbus-monitor line by line
    for line in proc.stdout:
        line = line.strip()
        if line.startswith("method call"):
            state = 1
            app_name = ""
            summary = ""
            body = ""
            continue
        
        if state == 1:
            if line.startswith("string"):
                app_name = clean_string(line[6:])
                state = 2
        elif state == 2:
            if line.startswith("uint32"):
                state = 3
        elif state == 3:
            if line.startswith("string"):
                state = 4
        elif state == 4:
            if line.startswith("string"):
                summary = clean_string(line[6:])
                state = 5
        elif state == 5:
            if line.startswith("string"):
                body = clean_string(line[6:])
                
                # Format notification text (exclude too long bodies)
                text = f"{app_name}: {summary}"
                if body:
                    text += f" - {body}"
                
                # Clean up whitespace and newlines
                text = " ".join(text.split())
                
                # Truncate text if too long for status bar
                if len(text) > 40:
                    text = text[:37] + "..."
                
                # Write to temp file with timestamp
                try:
                    with open("/tmp/tmux_notification", "w") as f:
                        f.write(f"{text}\n{int(time.time())}\n")
                except Exception:
                    pass
                
                state = 0

_lock_handle = None

def acquire_single_instance_lock():
    """Take the single-instance lock; False if another instance is running.

    Linux keeps the original abstract-namespace socket. macOS has no
    abstract namespace, so bind() fails there -- which used to make the
    daemon exit silently before writing any weather. Other POSIX
    platforms use an flock()ed file in the temp dir instead. The handle
    must stay referenced for the lock to stay held.
    """
    global _lock_handle
    if sys.platform.startswith("linux"):
        try:
            _lock_handle = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
            _lock_handle.bind('\0tmux_daemon_qlo_lock')
            return True
        except socket.error:
            return False
    try:
        import fcntl
        import tempfile
        _lock_handle = open(os.path.join(tempfile.gettempdir(), "tmux_daemon_qlo.lock"), "w")
        try:
            fcntl.flock(_lock_handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
            return True
        except OSError:
            return False
    except ImportError:
        return True  # No locking available (e.g. Windows): run anyway

def main():
    if not acquire_single_instance_lock():
        # Already running, exit silently
        sys.exit(0)

    # Start weather fetch loop in background thread
    t = threading.Thread(target=weather_loop, daemon=True)
    t.start()
    
    # Run notification loop in the main thread
    notification_loop()

    # notification_loop returns immediately where dbus-monitor is
    # unavailable (e.g. macOS). Stay alive so the weather thread
    # (a daemon thread) is not killed when main() returns.
    while True:
        time.sleep(3600)

if __name__ == "__main__":
    main()
