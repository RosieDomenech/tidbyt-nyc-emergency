# NYC Emergency Alerts Tidbyt
# Author: Rosie Domenech
# Date: April 2026
# Description: Scrolls live NYC emergency notifications from the
#              official NYC Open Data Notify NYC API on Tidbyt 64x32.

load("render.star", "render")
load("http.star", "http")
load("cache.star", "cache")
load("schema.star", "schema")
load("encoding/json.star", "json")

NYC_API = "https://data.cityofnewyork.us/resource/8vv7-7wx3.json"
CACHE_KEY = "nyc_alerts_v1"
CACHE_TTL = 300  # 5 minutes

BLACK  = "#000000"
WHITE  = "#FFFFFF"
RED    = "#FF2222"
ORANGE = "#FF8800"
YELLOW = "#FFD700"
BLUE   = "#0088FF"
GREEN  = "#00CC44"
CYAN   = "#00CCFF"

# Color by notification type
TYPE_COLORS = {
    "Emergency Activity": RED,
    "Public Health":      ORANGE,
    "Transportation":     YELLOW,
    "Planned Events":     CYAN,
    "Weather":            BLUE,
}

def get_alerts(max_items, category):
    cache_key = CACHE_KEY + "_" + category
    cached = cache.get(cache_key)
    if cached != None:
        return cached.split("|||")[:max_items]

    # Build query
    url = NYC_API + "?%24limit=20&%24order=date_and_time%20DESC"
    if category != "all":
        url += "&notificationtype=" + category.replace(" ", "%20")

    resp = http.get(url, ttl_seconds = CACHE_TTL, headers = {
        "User-Agent": "tidbyt-nyc-alerts/1.0",
    })

    if resp.status_code != 200:
        return ["NYC alerts unavailable — check nyc.gov"]

    data    = json.decode(resp.body())
    alerts  = []

    for item in data:
        title = item.get("notification_title", "").strip()
        ntype = item.get("notificationtype", "").strip()
        if title:
            prefix = ""
            if "Emergency" in ntype:  prefix = "🚨 "
            elif "Health" in ntype:   prefix = "🏥 "
            elif "Transport" in ntype: prefix = "🚗 "
            elif "Weather" in ntype:  prefix = "⛈ "
            elif "Planned" in ntype:  prefix = "📢 "
            alerts.append(prefix + title)
        if len(alerts) >= max_items:
            break

    if not alerts:
        return ["No active NYC emergency alerts"]

    cache.set(cache_key, "|||".join(alerts), ttl_seconds = CACHE_TTL)
    return alerts[:max_items]

def get_ticker_color(alerts):
    """Pick color based on most severe alert type."""
    for a in alerts:
        if "🚨" in a: return RED
        if "🏥" in a: return ORANGE
        if "⛈" in a:  return BLUE
    return YELLOW

def main(config):
    max_items = int(config.get("max_items") or "5")
    category  = config.get("category") or "all"
    alerts    = get_alerts(max_items, category)
    clear     = len(alerts) == 1 and "No active" in alerts[0]

    ticker_text  = "   •   ".join(alerts)
    ticker_color = GREEN if clear else get_ticker_color(alerts)
    header_color = "#003300" if clear else "#1A0000"
    divider      = GREEN if clear else RED
    count_text   = "ALL CLEAR" if clear else ("%d ALERT%s" % (len(alerts), "S" if len(alerts) != 1 else ""))
    count_color  = GREEN if clear else RED

    return render.Root(
        delay = 50,
        child = render.Column(
            children = [
                # ── Header ──────────────────────────────────
                render.Box(
                    width  = 64,
                    height = 11,
                    color  = header_color,
                    child  = render.Column(
                        children = [
                            render.Padding(
                                pad   = (2, 2, 0, 0),
                                child = render.Text(
                                    content = "NYC EMERGENCY",
                                    font    = "CG-pixel-3x5-mono",
                                    color   = WHITE,
                                ),
                            ),
                            render.Padding(
                                pad   = (2, 1, 0, 0),
                                child = render.Text(
                                    content = count_text,
                                    font    = "CG-pixel-3x5-mono",
                                    color   = count_color,
                                ),
                            ),
                        ],
                    ),
                ),
                # ── Divider ──────────────────────────────────
                render.Box(width = 64, height = 1, color = divider),
                # ── Scrolling ticker ─────────────────────────
                render.Box(
                    width  = 64,
                    height = 20,
                    color  = BLACK,
                    child  = render.Padding(
                        pad   = (0, 5, 0, 0),
                        child = render.Marquee(
                            width        = 64,
                            offset_start = 64,
                            offset_end   = 64,
                            child        = render.Text(
                                content = ticker_text,
                                font    = "tb-8",
                                color   = ticker_color,
                            ),
                        ),
                    ),
                ),
            ],
        ),
    )

def get_schema():
    return schema.Schema(
        version = "1",
        fields  = [
            schema.Dropdown(
                id      = "category",
                name    = "Alert Category",
                desc    = "Filter by alert type",
                icon    = "triangleExclamation",
                default = "all",
                options = [
                    schema.Option(display = "All Alerts",        value = "all"),
                    schema.Option(display = "Emergency Only",    value = "Emergency Activity"),
                    schema.Option(display = "Public Health",     value = "Public Health"),
                    schema.Option(display = "Transportation",    value = "Transportation"),
                    schema.Option(display = "Planned Events",    value = "Planned Events"),
                ],
            ),
            schema.Dropdown(
                id      = "max_items",
                name    = "Number of Alerts",
                desc    = "How many alerts to scroll",
                icon    = "listUl",
                default = "5",
                options = [
                    schema.Option(display = "3 alerts",  value = "3"),
                    schema.Option(display = "5 alerts",  value = "5"),
                    schema.Option(display = "10 alerts", value = "10"),
                ],
            ),
        ],
    )
