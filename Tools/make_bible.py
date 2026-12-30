"""Writes the two whole Bibles for the reading pages into App/BibleText, one file for each book, from the public-domain source texts.

A line is "chapter:verse text". Run: python3 Tools/make_bible.py [folder that already holds the two source files]
"""
import html
import json
import pathlib
import re
import sys
import urllib.request

SOURCE = "https://raw.githubusercontent.com/seven1m/open-bibles/master/"
ROOT = pathlib.Path(__file__).parent.parent
USFM = """GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SNG ISA JER LAM EZK DAN HOS
JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP COL 1TH 2TH 1TI 2TI TIT PHM HEB
JAS 1PE 2PE 1JN 2JN 3JN JUD REV""".split()
OSIS = """Gen Exod Lev Num Deut Josh Judg Ruth 1Sam 2Sam 1Kgs 2Kgs 1Chr 2Chr Ezra Neh Esth Job Ps Prov Eccl Song Isa Jer Lam
Ezek Dan Hos Joel Amos Obad Jonah Mic Nah Hab Zeph Hag Zech Mal Matt Mark Luke John Acts Rom 1Cor 2Cor Gal Eph Phil Col
1Thess 2Thess 1Tim 2Tim Titus Phlm Heb Jas 1Pet 2Pet 1John 2John 3John Jude Rev""".split()
folder = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else None


def fetch(name):
    if folder:
        return (folder / name).read_text()
    with urllib.request.urlopen(SOURCE + name) as reply:
        return reply.read().decode("utf-8")


def plain(text):
    text = html.unescape(re.sub(r"<[^>]+>", " ", text)).replace("¶", " ").replace("æ", "ae").replace("Æ", "Ae")
    text = re.sub(r"\s+", " ", text).strip()
    text = re.sub(r" ([,.;:?!’”)])", r"\1", text)
    return re.sub(r"([(“‘]) ", r"\1", text)


def king_james():
    xml = re.sub(r"<(note|title)\b[^>]*>.*?</\1>", "", fetch("eng-kjv.osis.xml"), flags=re.S)
    for m in re.finditer(r"<verse osisID=\"(\w+)\.(\d+)\.(\d+)\"[^>]*/>(.*?)<verse eID=", xml, flags=re.S):
        if m[1] in OSIS:
            yield USFM[OSIS.index(m[1])], int(m[2]), int(m[3]), plain(m[4])


def world_english():
    xml = re.sub(r"<(f|x|d)\b[^>]*>.*?</\1>", "", fetch("eng-web.usfx.xml"), flags=re.S)
    # Speaker names in the Song of Songs and letters over the parts of Psalm 119 are headings, not verses.
    xml = re.sub(r'<p sfm="(sp|qa|ms|s|s1|mr|r|cl|mt\d?|qd)"[^>]*>.*?</p>|<qs\b[^>]*>|</qs>|<k\b[^>]*>.*?</k>', " ", xml, flags=re.S)
    book = chapter = None
    for m in re.finditer(r'<book id="(\w+)"|<c id="(\d+)"|<v id="([\d\-]+)"[^>]*>(.*?)<ve\s*/>', xml, flags=re.S):
        if m[1]:
            book = m[1]
        elif m[2]:
            chapter = int(m[2])
        elif book in USFM:
            yield book, chapter, int(m[3].split("-")[0]), plain(m[4])


picked = {v["id"]: v for v in json.loads((ROOT / "ArchwayCore/Sources/ArchwayCore/Resources/verses.json").read_text())["verses"]}
for name, key, source in [("kjv", "kjv", king_james), ("web", "web", world_english)]:
    books, count, different = {b: [] for b in USFM}, 0, 0
    for book, chapter, verse, text in source():
        if not text:
            print(name, "has no words at", book, chapter, verse)
            continue
        books[book].append(f"{chapter}:{verse} {text}")
        count += 1
        mine = picked.get(f"{book} {chapter}:{verse}")
        # On a widget a verse doesn't end in a comma or colon, because nothing follows it there.
        if mine and re.sub(r"[,;:—]$", "", mine[key].rstrip(".")) != re.sub(r"[,;:—]$", "", text.rstrip(".")):
            different += 1
            if different <= 6:
                print("  app:   ", mine[key], "\n  source:", text)
    out = ROOT / "App/BibleText" / name
    out.mkdir(parents=True, exist_ok=True)
    for book, lines in books.items():
        (out / f"{book}.txt").write_text("\n".join(lines) + "\n")
    strange = sorted({c for lines in books.values() for line in lines for c in line if ord(c) > 126})
    if sum(len({l.split(":")[0] for l in b}) for b in books.values()) != 1189:
        sys.exit("A Bible has 1,189 chapters")
    print(name, count, "verses,", sum(len({l.split(':')[0] for l in b}) for b in books.values()), "chapters,", different, "differ from the widget verses. Signs:", "".join(strange))
