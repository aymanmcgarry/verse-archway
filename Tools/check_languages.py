"""Checks the languages waiting in Languages/. Needs no Mac.

Run: python3 Tools/check_languages.py
1. Every text in the app has a translation in every language, with the same blanks (%@, %lld) in the same order.
2. No translation is left over from a text that is neither in the app nor in Upcoming/.
3. Every verse in the English app and in Upcoming/ is there, in every Bible, and each short form is part of its verse.
4. None of it is in the app yet, because project.yml doesn't name the Languages folder.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).parent.parent
LANGUAGES = ["es-MX", "pt-BR", "ja", "ar"]
PLURALS = ["zero", "one", "two", "few", "many", "other"]
problems, notes = [], []

STRING = r'"((?:[^"\\]|\\\((?:[^()]|\((?:[^()]|\([^()]*\))*\))*\)|\\.)*)"'
NOT_READ = re.compile(r'(comment|verbatim): "[^"]*"')
WHOLE_NUMBERS = ("topics", "styles", "VerseLibrary.shared.count")
FILES = sorted((ROOT / "App").glob("*.swift")) + sorted((ROOT / "Shared").glob("*.swift")) + sorted((ROOT / "Widgets").glob("*.swift"))


def key(text):
    blank = lambda m: "%lld" if m[1].startswith(WHOLE_NUMBERS) else "%@"
    text = re.sub(r"\\\(((?:[^()]|\((?:[^()]|\([^()]*\))*\))*)\)", blank, text)
    return re.sub(r"\\u\{(\w+)\}", lambda m: chr(int(m[1], 16)), text)


in_code = set()
for path in FILES:
    if path.name == "Debug.swift":
        continue
    for line in path.read_text(encoding="utf-8").splitlines():
        line = NOT_READ.sub("", re.sub(r"^\s*//.*", "", line))
        in_code |= {key(m[1]) for m in re.finditer(STRING, line)}

catalog = json.loads((ROOT / "Languages/Localizable.xcstrings").read_text(encoding="utf-8"))["strings"]
# Texts that are not for reading: symbols, file names, saved keys, fonts, web links and lone blanks.
CODE = re.compile(r"^(|CFBundle\w+|mailto:.*|Verse Archway %@|[a-z0-9.%@_-]+|https?:.*|[\w.-]+\.(png|ttf)|Figtree-\w+|Newsreader-\w+|Amiri-\w+|iPad|remindersEverOn|lastRead|en-US|BackButton|BibleText|Icon%@|GOD|LORD|God|Lord|group\.\S+|app\.\S+|[\s%@()\\n]+|%lld|day%@|Verse\.png|\W*)$")
upcoming = json.loads((ROOT / "Upcoming/additions.json").read_text(encoding="utf-8"))
in_code |= {a[k] for a in upcoming for k in ("topic", "style")}
for text in sorted(in_code):
    if text not in catalog and not (CODE.match(text) and text not in ("a month", "a year")):
        problems.append(f"no translation: {text}")
for text, entry in catalog.items():
    if text not in in_code:
        problems.append(f"not in the app any more: {text}")
    for language in LANGUAGES:
        found = entry["localizations"].get(language, {})
        value = found.get("stringUnit", {}).get("value", "")
        # Counted words: each has a form for zero, one, two, few, many and other.
        for name, part in found.get("substitutions", {}).items():
            forms = part["variations"]["plural"]
            if sorted(forms) != sorted(PLURALS) or not all(f["stringUnit"]["value"] for f in forms.values()):
                problems.append(f"{language}: a plural form is missing: {text}")
            value = value.replace(f"%#@{name}@", "%" + part["formatSpecifier"])
        if not value.strip():
            problems.append(f"{language}: empty: {text}")
        if re.findall(r"%\w*[@d]", value) != re.findall(r"%\w*[@d]", text):
            problems.append(f"{language}: different blanks: {text}")

english = {v["id"] for v in json.loads((ROOT / "ArchwayCore/Sources/ArchwayCore/Resources/verses.json").read_text())["verses"]}
english |= {v["id"] for a in upcoming for v in a["verses"]}
letters = lambda text: re.sub(r"\W", "", text.replace("ٱ", "ا")).lower()
for language in LANGUAGES:
    file = json.loads((ROOT / f"Languages/verses-{language}.json").read_text(encoding="utf-8"))
    if {v["id"] for v in file["verses"]} != english:
        problems.append(f"{language}: not the same verses as the English app")
    for verse in file["verses"]:
        for bible in file["sources"]:
            full, short = verse[bible], verse[bible + "Short"]
            if not short or letters(short) not in letters(full):
                problems.append(f"{language}: {verse['id']} {bible}: the short form is not part of the verse")
            if len(short) > (46 if language == "ja" else 92):
                notes.append(f"{language}: {verse['id']} {bible}: too long for the small widget, use another verse")

if "Languages" in (ROOT / "project.yml").read_text():
    problems.append("project.yml names Languages, so the languages would be released")

print("\n".join(problems + notes))
print(f"{len(catalog)} texts and {len(english)} verses in {len(LANGUAGES)} languages: {len(problems)} problems, {len(notes)} notes")
sys.exit(bool(problems))
