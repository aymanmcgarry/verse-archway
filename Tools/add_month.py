"""Moves the next topic and style from Upcoming/ into the app, for one monthly App Store update. Needs no Mac.

Run: python3 Tools/add_month.py [TOPIC]
Without a name it takes the first one waiting. Then run the tests, look at the new style and send the update.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).parent.parent
WAITING = ROOT / "Upcoming/additions.json"
LIBRARY = ROOT / "ArchwayCore/Sources/ArchwayCore/Resources/verses.json"
MODELS = ROOT / "ArchwayCore/Sources/ArchwayCore/Models.swift"
NAMES = ROOT / "Shared/Names.swift"
LOOK = ROOT / "Shared/Look.swift"


def insert_last(text, start, line):
    """Adds a line after the last `case` of the block that begins with `start`."""
    begin = text.index(start)
    last = [m for m in re.finditer(r"^( *)case .*\n", text[begin:text.index("\n}\n", begin)], re.M)]
    indent = last[-1][1]
    # Cases of the block itself, not of a `switch` further down.
    if line.startswith("case ") and not line.startswith("case ."):
        last = [m for m in last if not m[0].strip().startswith("case .")]
        indent = last[-1][1]
    end = begin + last[-1].end()
    return text[:end] + indent + line + "\n" + text[end:]


waiting = json.loads(WAITING.read_text(encoding="utf-8"))
wanted = sys.argv[1] if len(sys.argv) > 1 else waiting[0]["topic"]
new = next((a for a in waiting if a["topic"] == wanted), None) or sys.exit(f"No topic {wanted} in Upcoming/")
topic, style = new["topic"].lower(), new["style"].lower()

models = MODELS.read_text(encoding="utf-8")
models = insert_last(models, "public enum Topic:", f'case {topic} = "{new["topic"]}"')
models = insert_last(models, "    public var style: ArchStyle {", f"case .{topic}: .{style}")
models = insert_last(models, "public enum ArchStyle:", f'case {style} = "{new["style"]}"')
models = re.sub(r"(let topic: Topic\? = ).*", rf"\1.{topic}", models)
models = re.sub(r"(let style: ArchStyle\? = ).*", rf"\1.{style}", models)
MODELS.write_text(models, encoding="utf-8")

names = NAMES.read_text(encoding="utf-8")
names = insert_last(names, "extension Topic {", f'case .{topic}: String(localized: "{new["topic"]}", comment: "Topic of a group of Bible verses")')
names = insert_last(names, "extension ArchStyle {", f'case .{style}: String(localized: "{new["style"]}", comment: "Name of a color style")')
NAMES.write_text(names, encoding="utf-8")

LOOK.write_text(insert_last(LOOK.read_text(encoding="utf-8"), "struct ArchColors {", f'case .{style}: .init([{", ".join(new["colors"])}])'), encoding="utf-8")

library = json.loads(LIBRARY.read_text(encoding="utf-8"))
known = {v["id"] for v in library["verses"]}
library["verses"] += [v for v in new["verses"] if v["id"] not in known]
library["topics"][new["topic"]] = new["order"]
LIBRARY.write_text(json.dumps(library, ensure_ascii=False, indent=0), encoding="utf-8")

waiting.remove(new)
WAITING.write_text(json.dumps(waiting, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
print(f'{new["topic"]} ({len(new["order"])} verses) and {new["style"]} are in the app. Still waiting: {len(waiting)}.')
print("Now give the style its icon: add its colors to Tools/make_icons.py and run it. A test fails without it.")
if len(waiting) < 2:
    print("Make more before this update goes out: at least 2 months must always be ready.")
