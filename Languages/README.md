# Languages waiting for a later update

Spanish (Mexico), Portuguese (Brazil), Japanese and Arabic. **Nothing in this folder is in the app.** `project.yml` doesn't name it, so the released app is English only.

Spanish and Portuguese are planned for the first update after 4 weeks of English downloads. Japanese is finished but held back: it is in no planned update, because few people there use an app like this. No other languages are planned.

- `Localizable.xcstrings`: every text in the app, the Plus page included. All marked "needs review".
- `InfoPlist.xcstrings`: the one permission text, for saving a verse picture.
- `verses-*.json`: the app's 790 verses, copied from eBible.org on December 24, 2026 with `Tools/make_language_verses.py`.
- `python3 Tools/check_languages.py` finds missing or left-over texts, wrong blanks and missing verses.

| Language | Bibles | Rights |
|---|---|---|
| es-MX | Reina-Valera 1909 (`classic`), Santa Biblia libre Latinoamericano (`modern`) | Public domain |
| pt-BR | Bíblia Portuguesa Mundial (`modern`) | Public domain |
| ja | フリーダム・バイブル (`modern`) | Public domain |
| ar | Van Dyck (`classic`) | Public domain |

The three modern texts are still called drafts by their publisher. Copy them again before release.

Arabic is for readers in the United States, Canada and Australia. The app is never sold in the 16 stores of Arab countries.
In Arabic, a tap on the verse shows the English of the World English Bible instead of a second Arabic Bible.
Small widgets leave out the vowel marks. The letters are the same. Try it with `python3 Tools/switch_on.py ar`, or with the language box of the "Build and test" action.

## Before a language is switched on

1. A fluent reader checks every payment text and every verse, the short forms most of all. Swap the verses the check calls too long.
2. Add `Bible` cases for the new texts, and let `VerseLibrary` read the file for the phone's language. Show only that language's Bibles in the picker.
3. Add the catalog and the verse files to both targets in `project.yml`, and remove the last check in `Tools/check_languages.py`.
4. Run the screen tests in that language, at the largest text size too. Japanese uses the iPhone's own font, because Newsreader and Figtree have no Japanese letters.
5. The terms, privacy and help pages must be readable in that language.
