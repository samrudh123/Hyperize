#!/usr/bin/python3
"""Weather — the bottom bar's weather pill (Open-Meteo, no API key).

    weather.py status       waybar-style JSON from the cache; fetches when the
                            cache is older than 15 min (the bar polls every 60 s)
    weather.py refresh      fetch now (left-click)
    weather.py search Q     Open-Meteo geocoding matches for Q, as JSON — the
                            weather panel's place picker (WeatherPopup.qml)
    weather.py set NAME LAT LON
                            save the place and fetch its forecast (the picker)
    weather.py locate       the old picker without the shell: fuzzel prompt →
                            geocoding → choose among the matches
    weather.py json         everything, structured, for the bar's weather panel
                            (WeatherPopup.qml); fetches like `status`
    weather.py auto on|off  follow where this laptop is (needs location sharing:
                            Settings › Network › Location) / stop following
    weather.py where        look up where this laptop is now, as JSON (testing)

The place lives in ~/.config/hypr/weather-location (JSON: name, lat, lon;
following: auto, source, accuracy, checked, net), kept out of the dotfiles
repo. Picking a place turns following off.

Following (only while ~/.local/state/location/allowed exists — the Settings
toggle): `status` / `json` look again when the network connection changes,
30 min have passed or the precision was changed, and move the place when
it's > 2 km off. Precision (~/.local/state/location/precision, Settings ›
Network › Location; no file = approx):
  approx   IP only → ipinfo.io: city-level (no Wi-Fi scan, nothing about
           the surroundings leaves the laptop); has been hundreds of km off
           on mobile data, where the carrier's hub city is what it sees.
  precise  1. Wi-Fi: the nearby access points (MAC + signal; SSIDs ending
              in _nomap are left out) → BeaconDB (api.beacondb.net, open
              data) — tens of metres where it has coverage;
           2. else the IP, as approx.
The name comes from ipinfo (IP) or OpenStreetMap Nominatim (reverse, Wi-Fi).

Cache: ~/.cache/weather/forecast.json. When a fetch fails the last forecast
stays up, marked stale, until it is 3 h old.
"""

import datetime as dt
import html
import json
import os
import subprocess
import sys
import time
import urllib.parse
import urllib.request

HYPR = os.path.dirname(os.path.abspath(__file__))
LOCATION = os.path.join(HYPR, "weather-location")
CACHE_DIR = os.path.join(os.environ.get("XDG_CACHE_HOME", os.path.expanduser("~/.cache")), "weather")
CACHE = os.path.join(CACHE_DIR, "forecast.json")
MAX_AGE = 15 * 60
STALE_LIMIT = 3 * 3600
STATE_HOME = os.environ.get("XDG_STATE_HOME", os.path.expanduser("~/.local/state"))
LOCATION_ALLOWED = os.path.join(STATE_HOME, "location", "allowed")   # Settings › Network › Location
LOCATION_PRECISION = os.path.join(STATE_HOME, "location", "precision")  # "precise" | "approx" (default)
FOLLOW_EVERY = 30 * 60                    # look again after this long (or a network change)
FOLLOW_MOVE_KM = 2                        # closer than this: keep the place (and its name)
UA = "quickshell-weather/1"

# WMO weather codes → (description, day glyph, night glyph)
SUN, MOON = "\U000F0599", "\U000F0594"
PART_D, PART_N = "\U000F0595", "\U000F0F31"
CLOUD, FOG = "\U000F0590", "\U000F0591"
RAIN, POUR, SLEET = "\U000F0597", "\U000F0596", "\U000F067F"
SNOW, BOLT, BOLT_RAIN = "\U000F0598", "\U000F0593", "\U000F067E"
CODES = {
    0: ("Clear", SUN, MOON), 1: ("Mostly clear", PART_D, PART_N), 2: ("Partly cloudy", PART_D, PART_N),
    3: ("Overcast", CLOUD, CLOUD), 45: ("Fog", FOG, FOG), 48: ("Freezing fog", FOG, FOG),
    51: ("Light drizzle", RAIN, RAIN), 53: ("Drizzle", RAIN, RAIN), 55: ("Heavy drizzle", RAIN, RAIN),
    56: ("Freezing drizzle", SLEET, SLEET), 57: ("Freezing drizzle", SLEET, SLEET),
    61: ("Light rain", RAIN, RAIN), 63: ("Rain", RAIN, RAIN), 65: ("Heavy rain", POUR, POUR),
    66: ("Freezing rain", SLEET, SLEET), 67: ("Freezing rain", SLEET, SLEET),
    71: ("Light snow", SNOW, SNOW), 73: ("Snow", SNOW, SNOW), 75: ("Heavy snow", SNOW, SNOW),
    77: ("Snow grains", SNOW, SNOW), 80: ("Light showers", RAIN, RAIN), 81: ("Showers", POUR, POUR),
    82: ("Violent showers", POUR, POUR), 85: ("Snow showers", SNOW, SNOW), 86: ("Snow showers", SNOW, SNOW),
    95: ("Thunderstorm", BOLT_RAIN, BOLT_RAIN), 96: ("Thunderstorm, hail", BOLT_RAIN, BOLT_RAIN),
    99: ("Thunderstorm, hail", BOLT_RAIN, BOLT_RAIN),
}
WET = {51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82, 95, 96, 99}


def code_info(code, day=True):
    desc, d, n = CODES.get(code, ("Unknown", CLOUD, CLOUD))
    return desc, d if day else n


def get_json(url, timeout=8):
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.load(r)


def ll(loc):
    """The forecast cache's key: where it is, not just what it's called."""
    return f"{float(loc['lat']):.3f},{float(loc['lon']):.3f}"


# ── following the laptop ─────────────────────────────────────────────────────
def location_allowed():
    return os.path.exists(LOCATION_ALLOWED)


def location_precision():
    """"precise" (Wi-Fi → BeaconDB, else IP) only when chosen; else "approx" (IP only)."""
    try:
        with open(LOCATION_PRECISION) as f:
            return "precise" if f.read().strip() == "precise" else "approx"
    except OSError:
        return "approx"


def nmcli(*args):
    try:
        r = subprocess.run(["nmcli", "-t", *args], capture_output=True, text=True, timeout=15)
        return r.stdout if r.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def split_terse(line):
    """nmcli -t fields: ':'-separated, with ':' inside a field escaped as a backslash + ':'."""
    out, cur, esc = [], [], False
    for ch in line:
        if esc:
            cur.append(ch)
            esc = False
        elif ch == "\\":
            esc = True
        elif ch == ":":
            out.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    out.append("".join(cur))
    return out


def network_id():
    """What we're connected through ("" = offline): a change means look again."""
    names = sorted(split_terse(l)[0] for l in nmcli("-f", "NAME,TYPE", "connection", "show", "--active").splitlines()
                   if l and not l.endswith(":loopback") and not l.endswith(":bridge"))
    return "|".join(names)


def wifi_fix():
    aps = []
    for line in nmcli("-f", "SSID,BSSID,SIGNAL", "device", "wifi", "list").splitlines():
        f = split_terse(line)
        if len(f) != 3 or not f[1] or f[0].endswith("_nomap"):
            continue
        try:
            sig = int(f[2])
        except ValueError:
            continue
        aps.append({"macAddress": f[1].lower(), "signalStrength": round(sig / 2 - 100)})
    if len(aps) < 2:                          # BeaconDB wants two or more
        return None
    body = json.dumps({"considerIp": False, "wifiAccessPoints": aps[:40]}).encode()
    req = urllib.request.Request("https://api.beacondb.net/v1/geolocate", data=body,
                                 headers={"User-Agent": UA, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=8) as r:
            res = json.load(r)
        return {"lat": res["location"]["lat"], "lon": res["location"]["lng"],
                "accuracy": round(res.get("accuracy") or 0), "source": "wifi"}
    except Exception:                         # 404 = not in its map; offline; …
        return None


def ip_fix():
    try:
        res = get_json("https://ipinfo.io/json", timeout=6)
        lat, lon = (float(x) for x in res["loc"].split(","))
        return {"lat": lat, "lon": lon, "accuracy": None, "source": "ip", "name": res.get("city") or ""}
    except Exception:
        return None


def place_name(lat, lon):
    try:
        res = get_json("https://nominatim.openstreetmap.org/reverse?" + urllib.parse.urlencode(
            {"format": "jsonv2", "lat": lat, "lon": lon, "zoom": 10, "accept-language": "en"}), timeout=6)
        a = res.get("address") or {}
        for k in ("city", "town", "village", "municipality", "suburb", "county", "state_district", "state"):
            if a.get(k):
                return a[k]
    except Exception:
        pass
    return f"{abs(lat):.2f}°{'N' if lat >= 0 else 'S'} {abs(lon):.2f}°{'E' if lon >= 0 else 'W'}"


def locate_now(mode=None):
    """Where this laptop is: {lat, lon, accuracy, source, name?} or None.
    approx never scans for Wi-Fi nor talks to BeaconDB."""
    if (mode or location_precision()) == "precise":
        return wifi_fix() or ip_fix()
    return ip_fix()


def km(a, b):
    import math
    la1, lo1, la2, lo2 = map(math.radians, (float(a["lat"]), float(a["lon"]), float(b["lat"]), float(b["lon"])))
    h = math.sin((la2 - la1) / 2) ** 2 + math.cos(la1) * math.cos(la2) * math.sin((lo2 - lo1) / 2) ** 2
    return 6371 * 2 * math.asin(math.sqrt(h))


def follow(loc, force=False):
    """Following on and allowed: move the place to where the laptop is, when
    the network changed or it's been FOLLOW_EVERY. Returns the place to use."""
    if not loc or not loc.get("auto") or not location_allowed():
        return loc
    net = network_id()
    if not net:                               # offline: nothing to ask
        return loc
    mode = location_precision()
    if (not force and loc.get("net") == net and loc.get("mode", "precise") == mode
            and time.time() - loc.get("checked", 0) < FOLLOW_EVERY):
        return loc
    import fcntl
    os.makedirs(CACHE_DIR, exist_ok=True)
    with open(os.path.join(CACHE_DIR, "locate.lock"), "w") as lk:
        try:
            fcntl.flock(lk, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:                       # the bar and the panel at once: one asks
            return loc
        fix = locate_now(mode)
        new = dict(loc, checked=time.time(), net=net, mode=mode)
        if fix:
            if "lat" not in loc or km(loc, fix) > FOLLOW_MOVE_KM or loc.get("source") != fix["source"]:
                new.update(lat=round(fix["lat"], 3), lon=round(fix["lon"], 3),
                           name=fix.get("name") or place_name(fix["lat"], fix["lon"]))
            new.update(source=fix["source"], accuracy=fix["accuracy"])
        write_location(new)
        return new


def read_location(raw=False):
    """The place ({name, lat, lon, …}); None when there isn't one. raw: the
    file as it is (following, before the first fix: {auto: true})."""
    try:
        with open(LOCATION) as f:
            loc = json.load(f)
    except (OSError, ValueError):
        return None
    return loc if raw or ("lat" in loc and "lon" in loc) else None


def write_location(loc):
    tmp = LOCATION + ".tmp"
    with open(tmp, "w") as f:
        json.dump(loc, f)
        f.write("\n")
    os.replace(tmp, LOCATION)


def current_place(force=False):
    """read_location, after following has had its look."""
    raw = read_location(raw=True)
    raw = follow(raw, force) if raw else raw
    return raw if raw and "lat" in raw and "lon" in raw else None


def fetch(loc):
    q = urllib.parse.urlencode({
        "latitude": loc["lat"], "longitude": loc["lon"], "timezone": "auto", "forecast_days": 4,
        "current": "temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,is_day,"
                   "wind_speed_10m,precipitation",
        "hourly": "precipitation_probability,weather_code,temperature_2m,is_day",
        "daily": "weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,"
                 "sunrise,sunset,uv_index_max",
    })
    data = get_json("https://api.open-meteo.com/v1/forecast?" + q)
    data["_fetched"] = time.time()
    data["_place"] = loc.get("name", "")
    data["_ll"] = ll(loc)
    os.makedirs(CACHE_DIR, exist_ok=True)
    tmp = CACHE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(data, f)
    os.replace(tmp, CACHE)
    return data


def read_cache():
    try:
        with open(CACHE) as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def rain_soon(d):
    """'Rain likely around 16:00' from the next 6 hours, or ''."""
    h = d.get("hourly", {})
    times, probs, codes = h.get("time", []), h.get("precipitation_probability", []), h.get("weather_code", [])
    now = d["current"]["time"][:13]
    try:
        i = next(k for k, t in enumerate(times) if t[:13] >= now)
    except StopIteration:
        return ""
    for k in range(i, min(i + 7, len(times))):
        if (probs[k] or 0) >= 50 and codes[k] in WET:
            when = "now" if k == i else "around " + times[k][11:16]
            return f"{code_info(codes[k])[0]} likely {when} ({probs[k]}%)"
    return ""


def render(d, stale=False):
    c, day = d["current"], d["daily"]
    is_day = bool(c.get("is_day", 1))
    desc, glyph = code_info(c["weather_code"], is_day)
    temp = round(c["temperature_2m"])
    dim = lambda s: f"<i>{s}</i>"     # no colours: the palette is themed, the script isn't
    lines = [f"<b>{html.escape(d.get('_place') or 'Weather')}</b>  {dim(desc)}",
             f"{temp}°C, feels like {round(c['apparent_temperature'])}°C",
             f"\U000F058E {c['relative_humidity_2m']}%   \U000F059D {round(c['wind_speed_10m'])} km/h"
             + (f"   UV {round(day['uv_index_max'][0])}" if day.get("uv_index_max") and day["uv_index_max"][0] is not None else "")]
    soon = rain_soon(d)
    if soon:
        lines.append("\U000F054A " + soon)
    lines.append(f"\U000F059C {day['sunrise'][0][11:16]}   \U000F059B {day['sunset'][0][11:16]}")
    lines.append("")
    for k, date in enumerate(day["time"]):
        name = "Today" if k == 0 else dt.date.fromisoformat(date).strftime("%a")
        ddesc, dglyph = code_info(day["weather_code"][k])
        rain = day["precipitation_probability_max"][k]
        lines.append(f"{name:<6} {dglyph}  {round(day['temperature_2m_max'][k]):>3}° / {round(day['temperature_2m_min'][k]):>3}°"
                     f"  {dim(ddesc + (f', {rain}%' if rain else ''))}")
    age = int((time.time() - d.get("_fetched", 0)) / 60)
    lines.append("")
    lines.append(dim(("Stale — couldn't update · " if stale else "") + f"updated {age} min ago · Open-Meteo"))
    lines.append(dim("Click: details · Right-click: change place"))
    classes = ["stale"] if stale else []
    classes.append("day" if is_day else "night")
    if c["weather_code"] in WET or soon:
        classes.append("rain")
    elif c["weather_code"] in (0, 1) and is_day:
        classes.append("sunny")
    return {"text": f"{glyph}  {temp}°", "tooltip": "\n".join(lines), "class": classes}


def to_json(d, stale=False):
    c, day, h = d["current"], d["daily"], d.get("hourly", {})
    is_day = bool(c.get("is_day", 1))
    desc, glyph = code_info(c["weather_code"], is_day)
    times = h.get("time", [])
    now = c["time"][:13]
    i = next((k for k, t in enumerate(times) if t[:13] >= now), len(times))
    hours = []
    for k in range(i, min(i + 12, len(times))):
        temps = h.get("temperature_2m") or []
        days_ = h.get("is_day") or []
        hours.append({"time": "Now" if k == i else times[k][11:16],
                      "glyph": code_info(h["weather_code"][k], bool(days_[k]) if k < len(days_) else True)[1],
                      "temp": round(temps[k]) if k < len(temps) and temps[k] is not None else None,
                      "rain": (h.get("precipitation_probability") or [0] * len(times))[k] or 0})
    days = []
    for k, date in enumerate(day["time"]):
        ddesc, dglyph = code_info(day["weather_code"][k])
        days.append({"name": "Today" if k == 0 else dt.date.fromisoformat(date).strftime("%a"),
                     "glyph": dglyph, "desc": ddesc,
                     "max": round(day["temperature_2m_max"][k]), "min": round(day["temperature_2m_min"][k]),
                     "rain": day["precipitation_probability_max"][k] or 0})
    uv = day.get("uv_index_max") or [None]
    return {"ok": True, "place": d.get("_place") or "", "desc": desc, "glyph": glyph, "day": is_day,
            "temp": round(c["temperature_2m"]), "feels": round(c["apparent_temperature"]),
            "humidity": c["relative_humidity_2m"], "wind": round(c["wind_speed_10m"]),
            "uv": round(uv[0]) if uv[0] is not None else None, "soon": rain_soon(d),
            "sunrise": day["sunrise"][0][11:16], "sunset": day["sunset"][0][11:16],
            "hours": hours, "days": days, "wet": c["weather_code"] in WET,
            "age": int((time.time() - d.get("_fetched", 0)) / 60), "stale": stale}


def fresh_for(d, loc):
    return bool(d and d.get("_place") == loc.get("name", "") and d.get("_ll", ll(loc)) == ll(loc)
                and time.time() - d.get("_fetched", 0) < MAX_AGE)


def follow_info(loc):
    """What the panel shows about following: on, allowed, how it was found."""
    raw = loc or read_location(raw=True) or {}
    return {"auto": bool(raw.get("auto")), "allowed": location_allowed(),
            "precision": location_precision(),
            "source": raw.get("source", "") if raw.get("auto") else "",
            "accuracy": raw.get("accuracy") if raw.get("auto") else None}


def cmd_json():
    loc = current_place()
    if loc is None:
        print(json.dumps(dict({"ok": False, "why": "unset"}, **follow_info(None))))
        return
    d = read_cache()
    fresh = fresh_for(d, loc)
    stale = False
    if not fresh:
        try:
            d = fetch(loc)
        except Exception:
            stale = True
            if not d:
                print(json.dumps(dict({"ok": False, "why": "offline"}, **follow_info(loc))))
                return
    print(json.dumps(dict(to_json(d, stale), **follow_info(loc)), ensure_ascii=False))


def cmd_status(force=False):
    loc = current_place(force)
    if loc is None:
        print(json.dumps({"text": "\U000F034E  set place", "class": ["unset"],
                          "tooltip": "No place set for the weather.\nRight-click to choose one."},
                         ensure_ascii=False))
        return
    d = read_cache()
    fresh = fresh_for(d, loc)
    stale = False
    if force or not fresh:
        try:
            d = fetch(loc)
        except Exception:
            stale = True
            if not d or time.time() - d.get("_fetched", 0) > STALE_LIMIT:
                print(json.dumps({"text": "\U000F0590  –", "class": ["error"],
                                  "tooltip": "Weather unavailable (offline?)\nClick to retry."},
                                 ensure_ascii=False))
                return
    print(json.dumps(render(d, stale), ensure_ascii=False))


def fuzzel(prompt, options=None):
    # no options = free text: --prompt-only hides the (empty) list
    args = ["fuzzel", "--dmenu", "--prompt-only" if options is None else "--prompt", prompt]
    r = subprocess.run(args, input="\n".join(options or []), capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""


def geocode(query, count=8):
    res = get_json("https://geocoding-api.open-meteo.com/v1/search?"
                   + urllib.parse.urlencode({"name": query, "count": count, "format": "json"}))
    return res.get("results") or []


def save_location(name, lat, lon):
    """A picked place — following stops."""
    write_location({"name": name, "lat": round(float(lat), 3), "lon": round(float(lon), 3)})


def cmd_auto(on):
    loc = read_location(raw=True) or {}
    if not on:
        write_location({k: loc[k] for k in ("name", "lat", "lon") if k in loc})
        return
    if not location_allowed():
        sys.exit("weather: location sharing is off (Settings › Network › Location)")
    loc["auto"] = True
    loc.pop("checked", None)                  # look now
    write_location(loc)
    cmd_status(force=True)


def cmd_where():
    if not location_allowed():
        sys.exit("weather: location sharing is off (Settings › Network › Location)")
    fix = locate_now()
    if fix and not fix.get("name"):
        fix["name"] = place_name(fix["lat"], fix["lon"])
    print(json.dumps(fix or {"error": "no fix"}, ensure_ascii=False))


def cmd_search(query):
    query = query.strip()
    if len(query) < 2:
        print(json.dumps({"ok": True, "query": query, "hits": []}))
        return
    try:
        hits = geocode(query)
    except Exception as e:
        print(json.dumps({"ok": False, "query": query, "why": str(e)}))
        return
    out = []
    for h in hits:
        out.append({
            "name": h.get("name", ""),
            "region": ", ".join(x for x in (h.get("admin1"), h.get("country")) if x),
            "cc": h.get("country_code", ""),
            "lat": round(h["latitude"], 3),
            "lon": round(h["longitude"], 3),
            "pop": h.get("population") or 0,
        })
    print(json.dumps({"ok": True, "query": query, "hits": out}, ensure_ascii=False))


def cmd_locate():
    query = fuzzel("Weather for: ")
    if not query:
        return
    try:
        hits = geocode(query)
    except Exception as e:
        subprocess.run(["notify-send", "-a", "Weather", "Couldn't look that up", str(e)])
        return
    if not hits:
        subprocess.run(["notify-send", "-a", "Weather", "No place found", query])
        return
    label = lambda h: ", ".join(x for x in (h.get("name"), h.get("admin1"), h.get("country")) if x)
    if len(hits) == 1:
        pick = hits[0]
    else:
        names = [f"{i + 1}. {label(h)}" for i, h in enumerate(hits)]
        choice = fuzzel("Which one? ", names)
        if not choice:
            return
        pick = hits[int(choice.split(".", 1)[0]) - 1]
    save_location(pick["name"], pick["latitude"], pick["longitude"])
    cmd_status(force=True)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "status"
    if cmd == "status":
        cmd_status()
    elif cmd == "refresh":
        cmd_status(force=True)
    elif cmd == "locate":
        cmd_locate()
    elif cmd == "search" and len(sys.argv) > 2:
        cmd_search(" ".join(sys.argv[2:]))
    elif cmd == "set" and len(sys.argv) == 5:
        save_location(sys.argv[2], sys.argv[3], sys.argv[4])
        cmd_status(force=True)
    elif cmd == "json":
        cmd_json()
    elif cmd == "auto" and len(sys.argv) == 3 and sys.argv[2] in ("on", "off"):
        cmd_auto(sys.argv[2] == "on")
    elif cmd == "where":
        cmd_where()
    else:
        sys.exit(__doc__)
