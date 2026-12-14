"""Download free-licensed Indian market reference photos from Wikimedia Commons.

Run from the repo root:   python tools/get_market_refs.py
Saves images to docs/refs/markets/ and writes docs/refs/markets/CREDITS.md.
Only keeps files whose license is CC0, Public Domain, CC BY or CC BY-SA.
Standard library only (no pip install needed).
"""
import html, json, os, re, sys, time, urllib.parse, urllib.request

OUT = os.path.join("docs", "refs", "markets")
WIDTH = 1600  # download size (px); refs don't need full resolution
UA = "MarketRefFetcher/1.0 (hackathon game reference images; contact: your-email@example.com)"

# (save_name, Commons file title, what to use it for)
FILES = [
    ("blr_krmarket_heritage_entrance", "KR Market Entrance.jpg", "heritage market gate: arches, stone bands"),
    ("blr_krmarket_flower_sellers", "KR Market Underground 2.jpg", "flower sellers, ground-level stalls"),
    ("blr_krmarket_garland_makers", "KR Market Pit 1.jpg", "garland makers at work, flower piles"),
    ("blr_krmarket_open_air_seller", "KR Market Tomato.jpg", "open-air vegetable seller, baskets"),
    ("blr_krmarket_workers", "KR Market Workers.jpg", "porters and workers, loads"),
    ("kol_flower_market_howrah", "KolkataFlowerMarket.JPG", "flower market under a bridge, colour accents"),
    ("del_chandni_chowk_road", "Chandni Chowk Road, Delhi (43802533965).jpg", "crowded street, signage, wires"),
    ("del_chandni_chowk_2008", "Chandni Chowk, 2008 (20).JPG", "street density, shopfronts"),
    ("del_old_delhi_market", "Old Delhi market, Jama Masjid.jpg", "street market clutter"),
    ("mum_crawford_market", "Crawford Market Mumbai (165101679).jpeg", "colonial market building, clock tower"),
    ("mum_byculla_fruit_lane", "Byculla Fruiet Market lane opposite 'Byculla Police Station'.JPG", "fruit market lane, stalls"),
]

OK = re.compile(r"(cc0|public domain|pd|cc by(-sa)? ?\d)", re.I)

def api(title):
    q = urllib.parse.urlencode({
        "action": "query", "format": "json", "prop": "imageinfo",
        "titles": "File:" + title, "iiprop": "url|extmetadata", "iiurlwidth": WIDTH,
    })
    req = urllib.request.Request("https://commons.wikimedia.org/w/api.php?" + q, headers={"User-Agent": UA})
    with urllib.request.urlopen(req, timeout=30) as r:
        return json.load(r)

def clean(s):
    return html.unescape(re.sub(r"<[^>]+>", "", s or "")).strip()

def parse(data):
    page = next(iter(data["query"]["pages"].values()))
    if "imageinfo" not in page:
        return None
    ii = page["imageinfo"][0]
    md = ii.get("extmetadata", {})
    g = lambda k: clean(md.get(k, {}).get("value", ""))
    return {
        "url": ii.get("thumburl") or ii["url"],
        "page": ii.get("descriptionurl", ""),
        "license": g("LicenseShortName"),
        "license_url": g("LicenseUrl"),
        "artist": g("Artist") or "Unknown",
    }

def main():
    os.makedirs(OUT, exist_ok=True)
    credits, skipped = [], []
    for name, title, use in FILES:
        try:
            info = parse(api(title))
        except Exception as e:
            skipped.append(f"{title}: request failed ({e})"); continue
        if not info:
            skipped.append(f"{title}: not found on Commons"); continue
        if not OK.search(info["license"]):
            skipped.append(f"{title}: license '{info['license']}' not allowed"); continue
        ext = os.path.splitext(urllib.parse.urlparse(info["url"]).path)[1].lower() or ".jpg"
        path = os.path.join(OUT, name + ext)
        req = urllib.request.Request(info["url"], headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=60) as r, open(path, "wb") as f:
            f.write(r.read())
        credits.append(f"| {os.path.basename(path)} | {use} | {info['artist']} | "
                       f"[{info['license']}]({info['license_url']}) | [source]({info['page']}) |")
        print("saved", path, "-", info["license"])
        time.sleep(1)  # be polite to Wikimedia
    with open(os.path.join(OUT, "CREDITS.md"), "w", encoding="utf-8") as f:
        f.write("# Market reference credits (Wikimedia Commons)\n\n")
        f.write("Internal reference only. If any image is shown publicly (slides, trailer), credit as below.\n\n")
        f.write("| File | Use for | Author | License | Source |\n|---|---|---|---|---|\n")
        f.write("\n".join(credits) + "\n")
        if skipped:
            f.write("\n## Skipped\n" + "\n".join("- " + s for s in skipped) + "\n")
    print(f"\n{len(credits)} saved, {len(skipped)} skipped. See {OUT}/CREDITS.md")
    for s in skipped:
        print("  skipped:", s)

if __name__ == "__main__":
    sys.exit(main())
