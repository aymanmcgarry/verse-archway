"""Compares every Arabic verse with the source file from eBible.org, a second download in another format than the one the verses were made from.

python3 Tools/check_arabic.py <folder with arb-vd_vpl.txt>
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).parent.parent
# This file format has other short names for a few books.
BOOKS = {"JOH": "JHN", "PHI": "PHP", "MAR": "MRK", "JAM": "JAS", "SOL": "SNG", "EZE": "EZK", "JOE": "JOL",
         "NAH": "NAM", "1JO": "1JN", "2JO": "2JN", "3JO": "3JN"}


def plain(text):
    """Quotation marks and spaces are the only things allowed to differ."""
    return re.sub(r"[\s«»“”\"]", "", text)


source = {}
for line in next(pathlib.Path(sys.argv[1]).glob("*vpl.txt")).read_text(encoding="utf-8-sig").splitlines():
    if found := re.match(r"(\w+) (\d+:\d+) (.*)", line.strip()):
        source[f"{BOOKS.get(found[1], found[1])} {found[2]}"] = plain(found[3])

different = []
verses = json.loads((ROOT / "Languages/verses-ar.json").read_text(encoding="utf-8"))["verses"]
for verse in verses:
    ours, theirs = plain(verse["classic"]), source.get(verse["id"], "")
    # The source puts the heading of a psalm in front of its first verse.
    heading = verse["id"].startswith("PSA ") and verse["id"].endswith(":1") and theirs.endswith(ours)
    if ours != theirs and not heading:
        different.append(verse["id"])
print(f"{len(verses)} Arabic verses compared, {len(different)} differ {different}")
sys.exit(bool(different))
