"""Puts one waiting language into this copy of the project, so it can be tested. Changes project.yml, so never commit the result.

Run before XcodeGen: python3 Tools/switch_on.py ar
"""
import json
import pathlib
import shutil
import sys

ROOT = pathlib.Path(__file__).parent.parent
OUT = ROOT / "Languages/Build"
# What the iPhone itself says, for the tests that leave the app, and words the tests look for in a verse.
IPHONE = {"ar": {
    "Edit": "تعديل", "Add Widget": "إضافة أداة", "Allow": "السماح", "Don’t Allow": "عدم السماح",
    "Luke 2:10": "لوقا", "good tidings": "أُبَشِّرُكُمْ",
}}
FONTS = {"ar": ["Amiri-Regular.ttf", "Amiri-Bold.ttf"]}


def main():
    language = sys.argv[1]
    shutil.rmtree(OUT, ignore_errors=True)
    (OUT / f"{language}.lproj").mkdir(parents=True)
    (OUT / f"{language}.lproj/Region.strings").write_text('"language" = "%s";\n' % language, encoding="utf-8")
    for name in ("Localizable", "InfoPlist"):
        catalog = json.loads((ROOT / f"Languages/{name}.xcstrings").read_text(encoding="utf-8"))
        for entry in catalog["strings"].values():
            entry["localizations"] = {k: v for k, v in entry["localizations"].items() if k == language}
        (OUT / f"{name}.xcstrings").write_text(json.dumps(catalog, ensure_ascii=False), encoding="utf-8")
        if name == "Localizable":
            texts = {k: v["localizations"][language]["stringUnit"]["value"] for k, v in catalog["strings"].items()}
            (ROOT / "UITests/texts.json").write_text(json.dumps(texts | IPHONE.get(language, {}), ensure_ascii=False), encoding="utf-8")
    shutil.copy(ROOT / f"Languages/verses-{language}.json", OUT)
    for font in FONTS.get(language, []):
        shutil.copy(ROOT / "Languages/Fonts" / font, OUT)
    project = (ROOT / "project.yml").read_text()
    for old, new in [
        ("sources: [App, Shared]", "sources: [App, Shared, Languages/Build]"),
        ("sources: [Widgets, Shared]", "sources: [Widgets, Shared, Languages/Build]"),
        ("          - Newsreader-Medium.ttf\n", "".join(f"          - {f}\n" for f in FONTS.get(language, [])) + "          - Newsreader-Medium.ttf\n"),
        ("        CFBundleDisplayName: Verse Archway\n", f"        CFBundleDisplayName: Verse Archway\n        CFBundleLocalizations: [en, {language}]\n"),
    ]:
        if old not in project:
            sys.exit(f"project.yml has changed: {old.strip()}")
        project = project.replace(old, new)
    (ROOT / "project.yml").write_text(project)
    print(f"{language} is in this copy of the project")


main()
