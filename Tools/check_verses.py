"""Compares every verse in the app and in Upcoming/, letter by letter, with the public-domain source texts.

Run: python3 Tools/check_verses.py
"""
import json
import pathlib
import re
import unicodedata
import urllib.request

SOURCE = "https://raw.githubusercontent.com/seven1m/open-bibles/master/"
ROOT = pathlib.Path(__file__).parent.parent
APP = ROOT / "ArchwayCore/Sources/ArchwayCore/Resources/verses.json"
UPCOMING = ROOT / "Upcoming/additions.json"
# The app's book codes (USFM) and the King James file's codes (OSIS), in the same order.
USFM = """GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SNG ISA JER LAM EZK DAN HOS
JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP COL 1TH 2TH 1TI 2TI TIT PHM HEB
JAS 1PE 2PE 1JN 2JN 3JN JUD REV""".split()
OSIS = """Gen Exod Lev Num Deut Josh Judg Ruth 1Sam 2Sam 1Kgs 2Kgs 1Chr 2Chr Ezra Neh Esth Job Ps Prov Eccl Song Isa Jer Lam
Ezek Dan Hos Joel Amos Obad Jonah Mic Nah Hab Zeph Hag Zech Mal Matt Mark Luke John Acts Rom 1Cor 2Cor Gal Eph Phil Col
1Thess 2Thess 1Tim 2Tim Titus Phlm Heb Jas 1Pet 2Pet 1John 2John 3John Jude Rev""".split()


def fetch(name):
    with urllib.request.urlopen(SOURCE + name) as reply:
        return reply.read().decode("utf-8")


def letters(text):
    text = unicodedata.normalize("NFKD", text.replace("æ", "ae").replace("Æ", "Ae"))
    return re.sub(r"[^a-z]", "", text.lower())


def verses(xml, start, end, notes):
    xml = re.sub(notes, "", xml, flags=re.S)
    return {m[1]: letters(re.sub(r"<[^>]+>", "", m[2])) for m in re.finditer(start + r"(.*?)" + end, xml, flags=re.S)}


def number_verses(xml):
    """The World English Bible file gives book, chapter and verse in separate tags. Joins them into one."""
    place = {"book": "", "c": ""}

    def join(m):
        if m[1] == "v":
            return f'<v bcv="{place["book"]}.{place["c"]}.{m[2]}"/>'
        place[m[1]] = m[2]
        return ""

    return re.sub(r'<(book|c|v) id="([^"]+)"[^>]*>', join, xml)


web = verses(number_verses(fetch("eng-web.usfx.xml")), r'<v bcv="([^"]+)"/>', r"<ve\s*/>", r"<(f|x)\b[^>]*>.*?</\1>")
kjv = verses(fetch("eng-kjv.osis.xml"), r"<verse [^>]*?sID=['\"]([^'\"]+)['\"][^>]*/>", r"<verse [^>]*eID=", r"<(note|title)\b[^>]*>.*?</\1>")
wrong = []
library = json.loads(APP.read_text())["verses"] + [v for a in json.loads(UPCOMING.read_text()) for v in a["verses"]]
for verse in library:
    book, place = verse["id"].split(" ")
    chapter, number = place.split(":")
    sources = {"web": web.get(f"{book}.{chapter}.{number}", ""),
               "kjv": kjv.get(f"{OSIS[USFM.index(book)]}.{chapter}.{number}", "")}
    for bible, source in sources.items():
        full, short = letters(verse[bible]), letters(verse[bible + "Short"])
        if full != source:
            wrong.append((verse["id"], bible, verse[bible], source))
        if not short or short not in full:
            wrong.append((verse["id"], bible, "short part", verse[bible + "Short"]))
print(f"{len(library)} verses checked in 2 Bibles, {len(wrong)} differ")
for item in wrong:
    print(*item, sep=" | ")
raise SystemExit(bool(wrong))
