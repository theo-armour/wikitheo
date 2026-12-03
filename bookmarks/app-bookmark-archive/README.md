# Bookmark Archive

A rough single-file viewer for the bookmark archive. Open [bookmark-archive.html](bookmark-archive.html) by double-clicking it.

It reads the export files in `../bookmark-data-files/` directly: there is no conversion step, and the exports are never changed.

## Sources

- `favorites_12_1_26.html`: the Edge favorites export, shown under the "Edge favorites" folder
- `raindrop-io.html`: the Raindrop export, shown under the "Raindrop" folder. It also supplies the cover images
- `raindrop-io.csv`: the same Raindrop bookmarks as CSV, used for their excerpts, notes and highlights
- `pinboard_export.2026.12.02_04.39.json`: the Pinboard export, used for its tags. Its 512 bookmarks that appear in neither other source are shown under the "Pinboard only" folder

- `link-status.json`: written by the link check, below. Optional: without it every bookmark shows as "not checked yet"

To add or swap a source, edit the `SOURCES` list at the top of the script.

## What it does

- Search across titles, addresses, folder names and tags
- Filter by folder, tag, year or site; filters stack
- Several tags can be selected at once: a bookmark must carry all of them. The Tags tab lists only the tags found in the current results
- Tags come from Raindrop's own tags and from the Pinboard export, matched to bookmarks by address. The Pinboard tags reflect the 2017 folder structure
- Duplicates are shown once, with every folder they are filed in, the earliest save date and all their tags. Two bookmarks are duplicates when their addresses match, ignoring http/https and a final slash. The export files are not changed
- Raindrop bookmarks show their excerpt, note, highlights and cover image, and search covers the excerpts, notes and highlights
- "Random 10" picks ten bookmarks from the current view
- Each bookmark links to the live page and to an archived copy on the Wayback Machine
- The address bar records the current view, so a view can be bookmarked or shared

## Link check

The scripts in [link-check/](link-check/) find out what became of each address on the live web. Run `bash run.sh` in that folder (Git Bash). It takes a few hours and can be stopped and run again: finished work is skipped.

1. It visits each address once and records whether the page is alive, gone, moved, or could not be checked.
2. It asks the Wayback Machine for a snapshot of each gone or moved address.
3. It writes `../bookmark-data-files/link-status.json`, which the viewer reads.

Addresses that look private (Google Docs, mail, social and banking sites, login pages, addresses carrying a key) are never visited or sent anywhere.

In the viewer, each row shows its link state, the Links tab filters by it, and "archived copy" points at the snapshot that was found.

`bash recent.sh` asks the Wayback Machine for the newest snapshot of every live address and writes `recent.tsv`: it shows which live pages have no recent archived copy. It also takes hours and can be stopped and run again.

`bash save.sh` asks the Wayback Machine to save every live address that has no snapshot, one at a time, and writes `saved.tsv`. It takes most of a day and can be stopped and run again.

The check is a snapshot in time. Run it again every year or so, since more links will have gone.

## Known limits

- Bookmarks imported in bulk on 2017-12-30/31 show as "saved before 2018": their real save date is unknown
- Bookmarklets and local-file links are hidden
- Folder counts in the Folders tab still include duplicates
- Cover images are loaded from their original sites, so they need a connection and some no longer exist
- Folder links in the address bar are numbered by position in the exports, so they break if a data file changes

## Changelog

### 2026-12-02

- `link-check/save.sh` added: asks the Wayback Machine to save the live pages it has no copy of
- `link-check/recent.sh` added: finds the newest Wayback snapshot of each live address

### 2026-12-01

- Link check added: scripts in `link-check/`, link states and a Links tab in the viewer
- Several tags can be selected at once
- Favicon added
- Raindrop excerpts, notes, highlights and cover images shown
- Pinboard-only bookmarks added
- Duplicates merged in the view
- Raindrop export added as a second source
- Tags tab, from the Pinboard export
- First rough version
