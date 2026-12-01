"""Visitor numbers for one website, from its nginx access logs (current and rotated).

Usage: summary.py <log-dir> <domain> <cache-file>
Prints one JSON object. Results are cached for 10 minutes.
"""
import datetime as dt
import glob
import gzip
import json
import os
import re
import sys
import time

LOGS, DOMAIN, CACHE = sys.argv[1], sys.argv[2], sys.argv[3]
DAYS = 30

try:
    if time.time() - os.path.getmtime(CACHE) < 600:
        print(open(CACHE).read())
        sys.exit(0)
except OSError:
    pass

LINE = re.compile(r'^(\S+) \S+ \S+ \[([^\]]+)\] "(\S+) (\S+)[^"]*" (\d{3}) (\d+|-) "[^"]*" "([^"]*)"')
BOT = re.compile(r'bot|crawl|spider|slurp|curl|wget|python|go-http|scanner|monitor|headless|preview|fetch', re.I)
ASSET = re.compile(r'\.(?:css|js|mjs|map|png|jpe?g|gif|webp|avif|svg|ico|woff2?|ttf|eot|mp4|webm|mp3|pdf|zip|txt|xml|json)(?:\?|$)', re.I)

today = dt.date.today()
start = today - dt.timedelta(days=DAYS - 1)
visitors = {}  # day -> set of (ip, ua)
views = 0
data = 0
pages = {}

files = sorted(glob.glob(os.path.join(LOGS, f"{glob.escape(DOMAIN)}.access.log*")))
for path in files:
    # Rotated files older than the window are skipped by their date.
    try:
        if os.path.getmtime(path) < time.time() - (DAYS + 1) * 86400:
            continue
        fh = gzip.open(path, "rt", errors="replace") if path.endswith(".gz") else open(path, errors="replace")
    except OSError:
        continue
    with fh:
        for line in fh:
            m = LINE.match(line)
            if not m:
                continue
            ip, when, method, path_, status, size, ua = m.groups()
            try:
                day = dt.datetime.strptime(when.split(":", 1)[0], "%d/%b/%Y").date()
            except ValueError:
                continue
            if day < start or day > today:
                continue
            if size != "-":
                data += int(size)
            code = int(status)
            if code >= 400 or method not in ("GET", "POST") or BOT.search(ua) or ASSET.search(path_):
                continue
            views += 1
            visitors.setdefault(day, set()).add((ip, ua))
            p = path_.split("?", 1)[0][:120]
            pages[p] = pages.get(p, 0) + 1


def unique(since):
    s = set()
    for d, v in visitors.items():
        if d >= since:
            s |= v
    return len(s)


def human(n):
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if n < 1024 or unit == "TB":
            return f"{n:.0f} {unit}" if unit == "B" else f"{n:.1f} {unit}"
        n /= 1024


top = sorted(pages.items(), key=lambda x: -x[1])[:1]
out = {
    "id": DOMAIN,
    "domain": DOMAIN,
    "today": unique(today),
    "week": unique(today - dt.timedelta(days=6)),
    "month": unique(start),
    "views": views,
    "data": human(data),
    "top": f"{top[0][0]} ({top[0][1]})" if top else "-",
}
text = json.dumps(out)
try:
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    with open(CACHE + ".new", "w") as f:
        f.write(text)
    os.replace(CACHE + ".new", CACHE)
except OSError:
    pass
print(text)
