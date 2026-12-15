"""Game Center: the pictures of the achievements and their entries in App
Store Connect.

    python3 tool/store/game_center.py            # draws store/ios/game-center/
    python3 tool/store/game_center.py --upload   # and brings App Store Connect
                                                 # up to these lists

The game mirrors its badges and three standings to Game Center
(lib/src/app/game_center.dart). The ids here and there must match: an
achievement is `de.regetskcob.wargame.badge.<code>` with the code of
`Achievement.all` (lib/src/game/progress.dart), whose titles and texts are
copied below; test/app/game_center_test.dart checks that every badge has a
picture here.

Every picture shows the badge's symbol from Horizont (the font
MaterialSymbolsSharp of the package) on a medal over the olive ground of the
app icon. Game Center cuts it to a circle, so everything stays inside one.

--upload needs ASC_KEY_ID and ASC_ISSUER_ID and the key file
~/.appstoreconnect/private_keys/AuthKey_<ASC_KEY_ID>.p8, as for the uploads.
It creates what is missing and changes what differs, and never deletes. New
achievements and boards can be tried in TestFlight at once (sandbox); for
the App Store they go live with the next version that has them added.
Needs Pillow; run `flutter pub get` first, for the font.
"""

import hashlib
import os
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

import app_icon
import horizont_fonts

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "store" / "ios" / "game-center"
APP_ID = "6820376173"
PREFIX = "de.regetskcob.wargame"

# code, symbol (Material Symbols code point, as HorizontSymbols), points
# (Apple takes 0 to 100 each, 1000 in all),
# then title and description in German and English as in progress.dart.
ACHIEVEMENTS = [
    ("first_kill", 0xE719, 5, "Erster Abschuss", "Einen Panzer zerstört",
     "First kill", "Destroyed a tank"),
    ("first_win", 0xF0C6, 10, "Erstmals gewonnen", "Ein Gefecht gewonnen",
     "First win", "Won a battle"),
    ("triple", 0xEF55, 25, "Dreifachschlag", "Drei Abschüsse in einer Runde",
     "Triple strike", "Three kills in one round"),
    ("sharpshooter", 0xE55C, 50, "Scharfschütze",
     "Mindestens 70 % Treffer bei zehn Schüssen oder mehr", "Sharpshooter",
     "At least 70 % hits with ten shots or more"),
    ("close_call", 0xEAA2, 50, "Haarscharf",
     "Mit höchstens 15 Panzerung gewonnen", "Close call",
     "Won with 15 armour or less"),
    ("untouched", 0xE9E0, 75, "Unantastbar",
     "Gewonnen, ohne Schaden zu nehmen", "Untouchable",
     "Won without taking damage"),
    ("infantry", 0xF233, 25, "Infanterieschreck",
     "Acht Soldaten in einer Runde überrollt", "Terror of the infantry",
     "Ran over eight soldiers in one round"),
    ("night_owl", 0xF03D, 25, "Nachteule", "Ein Gefecht bei Nacht gewonnen",
     "Night owl", "Won a battle at night"),
    ("veteran", 0xE7AF, 100, "Veteran", "Fünfzig Gefechte bestritten",
     "Veteran", "Fought fifty battles"),
    ("all_rounder", 0xF011, 100, "Alleskönner", "Mit jedem Fahrzeug gewonnen",
     "All-rounder", "Won with every vehicle"),
]

# id after the prefix, how a new score counts, then name and unit (plural,
# singular) in German and English.
LEADERBOARDS = [
    # The rating goes down as well as up: the board shows the current one.
    ("rating", "MOST_RECENT_SCORE", "Wertung", "", "", "Rating", "", ""),
    ("xp", "BEST_SCORE", "Erfahrung", "EP", "EP", "Experience", "XP",
     "XP"),
    ("waves", "BEST_SCORE", "Verteidigung: Wellen gehalten", "Wellen",
     "Welle", "Defense: waves held", "waves", "wave"),
]

SIZE = 1024
CREAM = (0xF4, 0xEC, 0xC8)


def picture(code, symbol):
    seed = int(hashlib.sha1(code.encode()).hexdigest()[:6], 16)
    img = app_icon.terrain(seed).convert("RGB")
    ss = 2
    layer = Image.new("RGBA", (SIZE * ss, SIZE * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    c = SIZE * ss / 2
    # Medal: dark rim, hull green face, a thin inner line.
    for r, fill in ((330, app_icon.OUTLINE), (306, app_icon.BARREL),
                    (290, app_icon.HULL)):
        d.ellipse([c - r * ss, c - r * ss, c + r * ss, c + r * ss], fill=fill)
    r = 262
    d.ellipse([c - r * ss, c - r * ss, c + r * ss, c + r * ss],
              outline=app_icon.TURRET, width=6 * ss)
    font = ImageFont.truetype(
        str(horizont_fonts.fonts_dir() / "MaterialSymbolsSharp-300.ttf"),
        330 * ss)
    glyph = chr(symbol)
    box = d.textbbox((0, 0), glyph, font=font, stroke_width=7 * ss)
    x = c - (box[0] + box[2]) / 2
    y = c - (box[1] + box[3]) / 2
    d.text((x + 6 * ss, y + 10 * ss), glyph, font=font,
           fill=app_icon.OUTLINE + (150,), stroke_width=7 * ss,
           stroke_fill=app_icon.OUTLINE + (150,))
    d.text((x, y), glyph, font=font, fill=CREAM, stroke_width=7 * ss,
           stroke_fill=CREAM)
    layer = layer.resize((SIZE, SIZE), Image.LANCZOS)
    img.paste(layer, (0, 0), layer)
    return img


def draw():
    OUT.mkdir(parents=True, exist_ok=True)
    for code, symbol, *_ in ACHIEVEMENTS:
        picture(code, symbol).save(OUT / f"{code}.png", optimize=True)
    print(f"{len(ACHIEVEMENTS)} pictures in {OUT.relative_to(ROOT)}")


# App Store Connect.

def connect():
    sys.path.insert(0, str(ROOT / "tool" / "werkbank" / "lib"))
    import asc
    key_id = os.environ["ASC_KEY_ID"]
    key = os.environ.get("ASC_KEY_PATH") or os.path.expanduser(
        f"~/.appstoreconnect/private_keys/AuthKey_{key_id}.p8")
    return asc.Asc(asc.token(key_id, os.environ["ASC_ISSUER_ID"], key), False)


def rel(kind, id):
    return {"data": {"type": kind, "id": id}}


def ensure(api, kind, existing, attrs, create_attrs, relationships, label):
    """Creates the object, or changes the attributes of [existing] that
    differ from [attrs]. Returns its id."""
    if existing is None:
        body = {"data": {"type": kind, "attributes": {**create_attrs, **attrs},
                         "relationships": relationships}}
        print(f"  create {label}")
        return api.call("POST", f"/{kind}", body)["data"]["id"]
    changed = {k: v for k, v in attrs.items()
               if existing["attributes"].get(k) != v}
    if changed:
        print(f"  update {label}: {', '.join(changed)}")
        api.call("PATCH", f"/{kind}/{existing['id']}", {"data": {
            "type": kind, "id": existing["id"], "attributes": changed}})
    return existing["id"]


def upload_image(api, localization, path):
    current = api.call(
        "GET", f"/gameCenterAchievementLocalizations/{localization}"
        "/gameCenterAchievementImage").get("data")
    data = path.read_bytes()
    if current:
        if current["attributes"].get("fileSize") == len(data):
            return
        api.call("DELETE", f"/gameCenterAchievementImages/{current['id']}")
    print(f"  picture {path.name}")
    image = api.call("POST", "/gameCenterAchievementImages", {"data": {
        "type": "gameCenterAchievementImages",
        "attributes": {"fileName": path.name, "fileSize": len(data)},
        "relationships": {"gameCenterAchievementLocalization": rel(
            "gameCenterAchievementLocalizations", localization)}}})["data"]
    import urllib.request
    for op in image["attributes"]["uploadOperations"]:
        chunk = data[op["offset"]:op["offset"] + op["length"]]
        request = urllib.request.Request(op["url"], data=chunk,
                                         method=op["method"])
        for header in op.get("requestHeaders", []):
            request.add_header(header["name"], header["value"])
        urllib.request.urlopen(request, timeout=120).read()
    api.call("PATCH", f"/gameCenterAchievementImages/{image['id']}", {"data": {
        "type": "gameCenterAchievementImages", "id": image["id"],
        "attributes": {"uploaded": True}}})


def upload():
    api = connect()
    detail = api.call("GET", f"/apps/{APP_ID}/gameCenterDetail").get("data")
    if detail is None:
        print("  create Game Center for the app")
        detail = api.call("POST", "/gameCenterDetails", {"data": {
            "type": "gameCenterDetails",
            "relationships": {"app": rel("apps", APP_ID)}}})["data"]
    detail_id = detail["id"]

    have = {a["attributes"]["vendorIdentifier"]: a for a in api.get(
        f"/gameCenterDetails/{detail_id}/gameCenterAchievements", limit=200)}
    for code, _, points, de_name, de_text, en_name, en_text in ACHIEVEMENTS:
        vendor = f"{PREFIX}.badge.{code}"
        achievement = ensure(
            api, "gameCenterAchievements", have.get(vendor),
            {"referenceName": en_name, "points": points,
             "showBeforeEarned": True, "repeatable": False},
            {"vendorIdentifier": vendor},
            {"gameCenterDetail": rel("gameCenterDetails", detail_id)}, vendor)
        locs = {l["attributes"]["locale"]: l for l in api.get(
            f"/gameCenterAchievements/{achievement}/localizations")}
        for locale, name, text in (("de-DE", de_name, de_text),
                                   ("en-US", en_name, en_text)):
            loc = ensure(
                api, "gameCenterAchievementLocalizations", locs.get(locale),
                {"name": name, "beforeEarnedDescription": text,
                 "afterEarnedDescription": text},
                {"locale": locale},
                {"gameCenterAchievement": rel("gameCenterAchievements",
                                              achievement)},
                f"{code} {locale}")
            upload_image(api, loc, OUT / f"{code}.png")

    have = {b["attributes"]["vendorIdentifier"]: b for b in api.get(
        f"/gameCenterDetails/{detail_id}/gameCenterLeaderboards", limit=200)}
    for (board, submission, de_name, de_unit, de_one, en_name, en_unit,
         en_one) in LEADERBOARDS:
        vendor = f"{PREFIX}.{board}"
        leaderboard = ensure(
            api, "gameCenterLeaderboards", have.get(vendor),
            {"referenceName": en_name, "submissionType": submission},
            {"vendorIdentifier": vendor, "defaultFormatter": "INTEGER",
             "scoreSortType": "DESC"},
            {"gameCenterDetail": rel("gameCenterDetails", detail_id)}, vendor)
        locs = {l["attributes"]["locale"]: l for l in api.get(
            f"/gameCenterLeaderboards/{leaderboard}/localizations")}
        for locale, name, unit, one in (("de-DE", de_name, de_unit, de_one),
                                        ("en-US", en_name, en_unit, en_one)):
            ensure(api, "gameCenterLeaderboardLocalizations",
                   locs.get(locale),
                   {"name": name, "formatterSuffix": unit or None,
                    "formatterSuffixSingular": one or None},
                   {"locale": locale},
                   {"gameCenterLeaderboard": rel("gameCenterLeaderboards",
                                                 leaderboard)},
                   f"{board} {locale}")
    print("App Store Connect is up to date")


if __name__ == "__main__":
    draw()
    if "--upload" in sys.argv[1:]:
        upload()
