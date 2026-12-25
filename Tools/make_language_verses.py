"""Makes Languages/verses-*.json from the publisher's own files, for every verse in the English app and in Upcoming/.

Run: python3 Tools/make_language_verses.py FOLDER
FOLDER holds the unpacked eBible.org USFX downloads: spaRV1909, spabll, porbrbsl, jpnm and arb-vd.
Name languages after the folder to make only those: ... FOLDER ar

The words are copied, never translated or changed. The short form is a run of whole clauses from the same verse,
picked to sit where the English short form sits. A fluent reader still has to check every one of them.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).parent.parent
ENGLISH = json.loads((ROOT / "ArchwayCore/Sources/ArchwayCore/Resources/verses.json").read_text())["verses"]
ENGLISH += [v for a in json.loads((ROOT / "Upcoming/additions.json").read_text()) for v in a["verses"]]
ENGLISH = list({v["id"]: v for v in ENGLISH}.values())
LANGUAGES = {
    "es-MX": {"classic": "spaRV1909", "modern": "spabll"},
    "pt-BR": {"modern": "porbrbsl"},
    "ja": {"modern": "jpnm"},
    "ar": {"classic": "arb-vd"},
}
CODES = """GEN EXO LEV NUM DEU JOS JDG RUT 1SA 2SA 1KI 2KI 1CH 2CH EZR NEH EST JOB PSA PRO ECC SNG ISA JER LAM EZK DAN HOS
JOL AMO OBA JON MIC NAM HAB ZEP HAG ZEC MAL MAT MRK LUK JHN ACT ROM 1CO 2CO GAL EPH PHP COL 1TH 2TH 1TI 2TI TIT PHM HEB
JAS 1PE 2PE 1JN 2JN 3JN JUD REV""".split()
# The publisher's own lists mix capitals and long and short forms, so these are the usual short names.
NAMES = {
    "es-MX": """Génesis,Éxodo,Levítico,Números,Deuteronomio,Josué,Jueces,Rut,1 Samuel,2 Samuel,1 Reyes,2 Reyes,1 Crónicas,
2 Crónicas,Esdras,Nehemías,Ester,Job,Salmo,Proverbios,Eclesiastés,Cantares,Isaías,Jeremías,Lamentaciones,Ezequiel,Daniel,Oseas,
Joel,Amós,Abdías,Jonás,Miqueas,Nahúm,Habacuc,Sofonías,Hageo,Zacarías,Malaquías,Mateo,Marcos,Lucas,Juan,Hechos,Romanos,
1 Corintios,2 Corintios,Gálatas,Efesios,Filipenses,Colosenses,1 Tesalonicenses,2 Tesalonicenses,1 Timoteo,2 Timoteo,Tito,
Filemón,Hebreos,Santiago,1 Pedro,2 Pedro,1 Juan,2 Juan,3 Juan,Judas,Apocalipsis""",
    "pt-BR": """Gênesis,Êxodo,Levítico,Números,Deuteronômio,Josué,Juízes,Rute,1 Samuel,2 Samuel,1 Reis,2 Reis,1 Crônicas,
2 Crônicas,Esdras,Neemias,Ester,Jó,Salmo,Provérbios,Eclesiastes,Cânticos,Isaías,Jeremias,Lamentações,Ezequiel,Daniel,Oseias,
Joel,Amós,Obadias,Jonas,Miqueias,Naum,Habacuque,Sofonias,Ageu,Zacarias,Malaquias,Mateus,Marcos,Lucas,João,Atos,Romanos,
1 Coríntios,2 Coríntios,Gálatas,Efésios,Filipenses,Colossenses,1 Tessalonicenses,2 Tessalonicenses,1 Timóteo,2 Timóteo,Tito,
Filemom,Hebreus,Tiago,1 Pedro,2 Pedro,1 João,2 João,3 João,Judas,Apocalipse""",
    "ja": """創世記,出エジプト記,レビ記,民数記,申命記,ヨシュア記,士師記,ルツ記,1サムエル記,2サムエル記,1列王記,2列王記,
1歴代誌,2歴代誌,エズラ記,ネヘミヤ記,エステル記,ヨブ記,詩篇,箴言,伝道者の書,雅歌,イザヤ書,エレミヤ書,哀歌,エゼキエル書,ダニエル書,
ホセア書,ヨエル書,アモス書,オバデヤ書,ヨナ書,ミカ書,ナホム書,ハバクク書,ゼパニヤ書,ハガイ書,ゼカリヤ書,マラキ書,マタイ,マルコ,ルカ,
ヨハネ,使徒の働き,ローマ,1コリント,2コリント,ガラテヤ,エペソ,ピリピ,コロサイ,1テサロニケ,2テサロニケ,1テモテ,2テモテ,テトス,
ピレモン,ヘブル,ヤコブ,1ペテロ,2ペテロ,1ヨハネ,2ヨハネ,3ヨハネ,ユダ,黙示録""",
    "ar": """التكوين,الخروج,اللاويين,العدد,التثنية,يشوع,القضاة,راعوث,1 صموئيل,2 صموئيل,1 ملوك,2 ملوك,1 أخبار,2 أخبار,عزرا,
نحميا,أستير,أيوب,مزمور,أمثال,الجامعة,نشيد الأنشاد,إشعياء,إرميا,مراثي,حزقيال,دانيال,هوشع,يوئيل,عاموس,عوبديا,يونان,ميخا,ناحوم,
حبقوق,صفنيا,حجي,زكريا,ملاخي,متى,مرقس,لوقا,يوحنا,أعمال,رومية,1 كورنثوس,2 كورنثوس,غلاطية,أفسس,فيلبي,كولوسي,1 تسالونيكي,
2 تسالونيكي,1 تيموثاوس,2 تيموثاوس,تيطس,فليمون,عبرانيين,يعقوب,1 بطرس,2 بطرس,1 يوحنا,2 يوحنا,3 يوحنا,يهوذا,رؤيا""",
}
# Verses the Reina-Valera 1909 numbers differently from the English Bibles.
MOVED = {"spaRV1909": {"2CO 13:14": "2CO 13:13", "JON 2:7": "JON 2:8", "JON 2:9": "JON 2:10"}}
# Arabic vowel marks. Small widgets leave them out, as most Arabic print does: at 9 to 17 points they run into each other.
VOWELS = re.compile("[\u064B-\u0652\u0670\u0640]")


def plain(arabic):
    return VOWELS.sub("", arabic).replace("ٱ", "ا")


# Short forms picked by hand, because the automatic choice stopped mid-thought or lost a "not".
# Two of them keep vowel marks: without them "to be served" and "to serve" look the same.
PICKED = {"ar": {
    "DEU 33:27": "الإله القديم ملجأ، والأذرع الأبدية من تحت.",
    "1JN 4:18": "لا خوف في المحبة",
    "ROM 8:39": "ولا خليقة أخرى، تقدر أن تفصلنا عن محبة الله التي في المسيح يسوع ربنا.",
    "JAS 1:5": "إن كان أحدكم تعوزه حكمة، فليطلب من الله",
    "1JN 1:7": "إن سلكنا في النور كما هو في النور، فلنا شركة بعضنا مع بعض",
    "1JN 4:16": "الله محبة، ومن يثبت في المحبة، يثبت في الله والله فيه.",
    "PSA 138:8": "الرب يحامي عني.",
    "ISA 30:21": "هذه هي الطريق. اسلكوا فيها",
    "COL 3:17": "فاعملوا الكل باسم الرب يسوع",
    "GEN 8:22": "مدة كل أيام الأرض: زرع وحصاد، وبرد وحر، وصيف وشتاء، ونهار وليل، لا تزال.",
    "TIT 3:7": "حتى إذا تبررنا بنعمته، نصير ورثة حسب رجاء الحياة الأبدية.",
    "ISA 41:13": "لا تخف. أنا أعينك.",
    "LUK 17:4": "وإن أخطأ إليك سبع مرات في اليوم، ورجع إليك سبع مرات في اليوم قائلا: أنا تائب، فاغفر له.",
    "ROM 8:24": "لأننا بالرجاء خلصنا.",
    "PSA 42:3": "صارت لي دموعي خبزا نهارا وليلا",
    "1TI 1:15": "المسيح يسوع جاء إلى العالم ليخلص الخطاة",
    "1JN 4:9": "الله قد أرسل ابنه الوحيد إلى العالم لكي نحيا به.",
    "1JN 4:10": "هو أحبنا، وأرسل ابنه كفارة لخطايانا.",
    "PSA 43:4": "فآتي إلى مذبح الله، إلى الله بهجة فرحي",
    "PRO 4:5": "اقتن الحكمة. اقتن الفهم.",
    "PRO 15:17": "أكلة من البقول حيث تكون المحبة، خير من ثور معلوف ومعه بغضة.",
    "2CO 5:1": "فلنا في السماوات بناء من الله",
    "JER 29:11": "أفكار سلام لا شر، لأعطيكم آخرة ورجاء.",
    "PHP 2:3": "بل بتواضع، حاسبين بعضكم البعض أفضل من أنفسهم.",
    "JHN 1:1": "في البدء كان الكلمة، والكلمة كان عند الله، وكان الكلمة الله.",
    "MRK 10:45": "لأن ابن الإنسان أيضا لم يأت لِيُخْدَمَ بل لِيَخْدِمَ وليبذل نفسه فدية عن كثيرين.",
    "PRO 27:17": "الحديد بالحديد يُحَدَّدُ، والإنسان يُحَدِّدُ وجه صاحبه.",
}}
QUOTES = "“”‘’\"「」『』«»"


def tidy(text, japanese):
    text = " ".join(re.sub(r"<[^>]+>", "", text).split())
    if japanese:
        text = text.replace(" ", "")
    # A verse often holds only one half of a pair of quotation marks.
    for a, b in ("“”", "‘’", "「」", "『』", "«»"):
        if text.count(a) != text.count(b) and not (a == "‘" and "’" in text):
            text = text.replace(a, "").replace(b, "")
    return re.sub(r"\s+([,.;:!?،؛؟])", r"\1", text).strip()


def bible(folder, code):
    xml = (folder / code / f"{code}_usfx.xml").read_text(encoding="utf-8")
    xml = re.sub(r"<(f|x)\b[^>]*>.*?</\1>", "", xml, flags=re.S)
    xml = re.sub(r"<(d|s|h|toc|cl|qs|sp)\b[^>]*>.*?</\1>", "", xml, flags=re.S)
    verses = {}
    for book in re.finditer(r'<book id="(\w+)"[^>]*>(.*?)</book>', xml, re.S):
        for chapter in re.split(r"(?=<c id=)", book[2])[1:]:
            number = re.match(r'<c id="(\d+)', chapter)[1]
            for verse in re.finditer(r'<v id="(\d+)"[^>]*?/?>(.*?)(?=<v id=|<ve\s*/>|$)', chapter, re.S):
                text = verse[2]
                if verse[1] == "1":
                    # The Reina-Valera 1909 file keeps a psalm's heading in its own paragraph at the start of verse 1.
                    head, end, rest = text.partition("</p>")
                    if book[1] == "PSA" and end and tidy(rest, False):
                        text = rest
                    text = tidy(text, code == "jpnm")
                if code == "spaRV1909" and book[1] == "PSA" and number == "119":
                    # Psalm 119 names a Hebrew letter before every eighth verse.
                    text = re.sub(r"^[A-Z]{2,}\.?\s+(?=\W*[A-ZÁÉÍÓÚ])", "", tidy(text, False))
                if verse[1] == "1":
                    # Printed chapters start with a word in capitals.
                    first = re.match(r"(\W*(?:Y )?)([A-ZÁÉÍÓÚÑÜ]{2,})\b", text)
                    if first and code == "spaRV1909":
                        word = first[2].lower() if first[1].endswith("Y ") else first[2].capitalize()
                        text = first[1] + word + text[first.end():]
                verses[f"{book[1]} {number}:{verse[1]}"] = tidy(text, code == "jpnm")
    verses.update({ours: verses[theirs] for ours, theirs in MOVED.get(code, {}).items()})
    return verses


def short(text, verse, japanese):
    limit, enough = (44, 44) if japanese else (90, 56)
    clean = lambda s: tidy(s.strip().strip(",;:、—،؛"), japanese).rstrip(",;:、—،؛").strip()
    if len(text) <= enough:
        return text
    full, part = verse["web"], verse["webShort"].strip(QUOTES).rstrip(".,;:")
    start = max(full.find(part), 0) / len(full)
    end = min(1, start + len(part) / len(full))
    marks = "、。！？" if japanese else ",;:.!?،؛؟"
    cuts = [0] + [m.end() for m in re.finditer(f"[{marks}]+[{QUOTES}]*", text)]
    if cuts[-1] != len(text):
        cuts.append(len(text))
    if not japanese and max(b - a for a, b in zip(cuts, cuts[1:])) > limit:
        # A long verse with hardly any commas can also stop before "and" or "but".
        cuts = sorted(set(cuts) | {m.start() for m in re.finditer(r" (y|e|pero|mas) ", text)})
    best = None
    for i, a in enumerate(cuts):
        for b in cuts[i + 1:]:
            piece = clean(text[a:b])
            if not (8 if japanese else 16) <= len(piece) <= limit:
                continue
            # Starting or stopping inside a sentence reads worse.
            cost = abs(a / len(text) - start) + abs(b / len(text) - end)
            cost += 0 if a == 0 or text[:a].strip().strip(QUOTES)[-1:] in ".!?。！？؟" else 0.12
            cost += 0 if text[:b].strip().strip(QUOTES)[-1:] in ".!?。！？;؟؛" else (0.6 if japanese else 0.05)  # Japanese puts the verb last.
            if best is None or cost < best[0]:
                best = (cost, piece)
    if not best:
        return text
    first = next(i for i, c in enumerate(best[1]) if c.isalpha())
    return best[1][:first] + best[1][first].upper() + best[1][first + 1:]


def main():
    folder = pathlib.Path(sys.argv[1])
    for language, bibles in LANGUAGES.items():
        if sys.argv[2:] and language not in sys.argv[2:]:
            continue
        texts = {name: bible(folder, code) for name, code in bibles.items()}
        books = dict(zip(CODES, NAMES[language].replace("\n", "").split(","), strict=True))
        rows = []
        for verse in ENGLISH:
            code, place = verse["id"].split(" ")
            row = {"id": verse["id"], "ref": f"{books[code]} {place}"}
            for name, found in texts.items():
                if not found.get(verse["id"]):
                    sys.exit(f"{language} {name} has no {verse['id']}")
                row[name] = found[verse["id"]]
                row[name + "Short"] = short(plain(row[name]) if language == "ar" else row[name], verse, language == "ja")
            if picked := PICKED.get(language, {}).get(verse["id"]):
                if plain(picked) not in plain(row["classic"]):
                    sys.exit(f"{verse['id']}: the picked short form is not in the verse")
                row["classicShort"] = picked
            rows.append(row)
        out = ROOT / f"Languages/verses-{language}.json"
        out.write_text(json.dumps({"sources": bibles, "verses": rows}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        print(language, len(rows), "verses")


main()
