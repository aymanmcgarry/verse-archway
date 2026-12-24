# Topics and styles waiting for a monthly update

**Nothing in this folder is in the app.** `additions.json` holds each topic's verses, their order and the colors of its style. `goodFor` says when it fits best.

For each monthly update:

1. `python3 Tools/add_month.py` moves the first one into the app, or `python3 Tools/add_month.py Easter` a chosen one. The app marks it "New".
2. Run the core tests, `Tools/check_verses.py` and the full screen tests, and look at the new style on every widget size.
3. Install the update over the live version and check that saved choices are still there.
4. Raise the version, and write what is new in the store's "What's New" text.

Keep at least 2 months waiting here for as long as anyone pays for Plus.
