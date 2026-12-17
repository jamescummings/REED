# REED Abbreviation Wordlist

A searchable index of the scribal abbreviations found in the transcriptions of
the [Records of Early English Drama](https://ereed.org) (REED) collections.
Every word in a REED transcription that contains an editorially expanded
abbreviation (TEI `<ex>`) is collected, counted, and linked back to the REED
record it came from.

The live page is at <https://blushingbunny.net/REED/abbr.html>.

Licensed [CC-BY 4.0](https://creativecommons.org/licenses/by/4.0/) by James
Cummings. The transcriptions the wordlist is built from are REED's.

## How it fits together

```
data/*.xml                            REED TEI transcriptions, one file per collection
    │
    │  generateAbbreviationList.xsl   (build step 1)
    ▼
abbreviations-wordlist.xml            TEI dictionary: the main, citable output
    │
    │  generateJSON.xsl               (build step 2)
    ▼
abbr.json                             the same data as plain JSON
    │
    │  loaded by
    ▼
abbr.html                             the searchable table (DataTables)
```

| File | What it is |
| --- | --- |
| `build.sh` | Runs both steps. See [Building](#building). |
| `generateAbbreviationList.xsl` | Step 1. Finds the abbreviated words in the REED files and writes the TEI dictionary. |
| `generateJSON.xsl` | Step 2. Turns the TEI dictionary into `abbr.json`. |
| `abbreviations-wordlist.xml` | Generated. The TEI dictionary, one `<div type="dictionary">` per language. |
| `abbr.json` | Generated. Data for the web page. Format described [below](#abbrjson-format). |
| `abbr.html` | The web page. Hand-written; it loads `abbr.json`. |
| `data/` | The REED TEI files the wordlist is built from, plus `REED.rng`. |
| `REED.rng` | The schema the TEI files point to (via `xml-model`), for validating and editing them. The build does not use it. |
| `generateAbbreviationList-old.xsl`, `wordlist2HTML.xsl` | Earlier versions, kept for reference. Not part of the build. |

`abbreviations-wordlist.xml` and `abbr.json` are generated, so edit the
stylesheets, not these files.

## Building

You need [Saxon-HE](https://www.saxonica.com/download/java.xml) (the
stylesheets are XSLT 3.0; the extraction stylesheet's header says Saxon 9.8 HE
or later, and the build has been tested with SaxonC-HE 13.1) and, if you use
the jar, Java.

```sh
./build.sh          # full build: data/*.xml -> abbreviations-wordlist.xml -> abbr.json
./build.sh json     # quick build: existing abbreviations-wordlist.xml -> abbr.json
./build.sh --help
```

The full build takes under a minute. `build.sh` finds Saxon in this order:

1. `$SAXON`, a complete command: `SAXON="java -jar /opt/saxon-he-12.4.jar" ./build.sh`
2. a `saxon` (or `saxon-he`) command on your `PATH`
3. `$SAXON_JAR`, the path to the Saxon-HE jar: `SAXON_JAR=/opt/saxon-he-12.4.jar ./build.sh`

Other settings:

| Variable | Default | Meaning |
| --- | --- | --- |
| `DATA_DIR` | `data/` | Folder of REED TEI files to read (all `*.xml` in it). |
| `UPDATE_HTML` | `1` | After building, rewrite the "There are N distinct forms from…" sentence and the `Version:` date in `abbr.html` to match the new data. Set to `0` to leave `abbr.html` alone. |

Each output is written to a temporary file and moved into place only when its
step succeeds, so a failed run leaves the previous files intact.

The collection list in `abbr.html` is typed by hand; check it when you add or
remove a collection.

### Running the steps by hand

```sh
saxon -xsl:generateAbbreviationList.xsl -it:main -o:abbreviations-wordlist.xml dir=data/ 'files=*.xml'
saxon -s:abbreviations-wordlist.xml -xsl:generateJSON.xsl -o:abbr.json
```

`generateAbbreviationList.xsl` also takes these parameters (`name=value` after
the options):

| Parameter | Default | Meaning |
| --- | --- | --- |
| `dir` | *(empty)* | Folder holding the REED files, relative to the stylesheet. |
| `files` | `*.xml` | Which files in `dir` to read. |
| `recurse` | `no` | `yes` to also read subfolders. |
| `include-editorial-notes` | `false` | Include `<note>` content. Notes are modern editorial commentary, so they are skipped by default. |
| `min-frequency` | `1` | Leave out forms that occur fewer than this many times. |
| `sort-by` | `alpha` | `alpha`, or `frequency` for most frequent first. |
| `default-lang` | `und` | Language code to use when a word has no `xml:lang` in scope. |
| `debug` | `false` | Print progress messages. |

## What counts as an abbreviation

- Only words inside `<div type="transcription">` are read.
- A word is listed if it contains at least one `<ex>`: letters the editors
  supplied to expand a scribal abbreviation.
- A word is a run of word characters, and a single apostrophe (straight or
  curly) between letters does not split it. Markup inside a word, other than
  `<ex>`, is ignored: it is read as plain text.
- Two entries are different if the letters differ **or** the position of the
  expanded part differs, so `It(e)m` and `It(em)` are separate entries even
  though both expand to "Item". Differences in capital letters also make
  separate entries.
- The `frequency` of an entry is the number of times that exact form occurs.

## `abbr.json` format

`abbr.json` holds data only; the page builds the HTML.

```json
{
  "meta": {
    "date": "2026-09-06",
    "forms": 11735,
    "instances": 51628,
    "languages": 5,
    "collections": 10
  },
  "data": [
    {
      "id": "eng-2599",
      "language": "English",
      "expansion": ["It", ["e"], "m"],
      "frequency": 1358,
      "references": [["hamps-ridp224018304", 2], ["yksnr-ridp267065096", 1]]
    }
  ]
}
```

- `expansion` is the word as a list of segments. A string is letters the scribe
  wrote. A one-element array is letters the editors supplied. So
  `["It", ["e"], "m"]` is *Item*, written *Itm*. Joining every segment gives
  the expanded word; joining only the strings gives the word as written.
- `references` has one `[record id, count]` pair for each REED record the form
  occurs in. The counts add up to `frequency`. The record is at
  `https://ereed.org/records/{record id}/`. The record id starts with the
  collection code (`hamps`, `yksnr`, and so on).
- `meta` is read by `build.sh`; the page does not use it.

## The web page

`abbr.html` uses [DataTables](https://datatables.net) 1.13.6 with its
Responsive extension 2.5.0 and jQuery 3.7.0, all loaded from CDNs.

To try it locally, serve the folder over HTTP, because most browsers will not
let a page opened straight from disk load `abbr.json`:

```sh
python3 -m http.server 8000      # then open http://localhost:8000/abbr.html
```

What the table does:

- **Columns** are Expansion, Frequency, Language, References, ID. The
  Expansion column shows the word as attested, with the editorially supplied
  letters in italics and brackets: `It(e)m`.
- **Searching the Expansion column** matches the expanded word (`item`), the
  word as the scribe wrote it (`itm`) or the bracketed form (`it(e)m`), in any
  case. Separate several fragments with spaces to find them in any order:
  `a p i`. The "Filter" box at the top searches every column.
- **Sorting the Expansion column** ignores parentheses, so `abb(at)e` sorts as
  `abbate`. Forms that do not start with a letter, such as the numbers, come
  last.
- **References** list each record once, with `×2` and so on when the form
  occurs several times in it. After five records the rest are folded into an
  "and N more records" disclosure. The long lists are searchable whether they
  are folded or not.
- **On narrow screens** the Responsive extension hides the less important
  columns; tap the arrow at the start of a row to see them.

To change the column order, change the `<thead>` in `abbr.html`, the `COL_…`
indexes at the top of the script, and the order of the `columns` array. The
`render` functions that build the cells are in the same script.

## Known limitations

- **IDs are not stable.** An entry's ID (`eng-2599`) is its position in the
  sorted list for its language, so it changes whenever the data changes. It
  can also change between builds of identical data: in a test rebuild, all
  11,735 entries, frequencies and record counts were identical, but 3,353 IDs
  were not. Forms that differ only by capitalisation (`adherent(es)` and
  `Adherent(es)`) or by where the brackets fall (`It(e)m` and `It(em)`) tie in
  the sort, and a tie is broken arbitrarily. The order of references within an entry can vary in
  the same way, because it follows the order the operating system lists the
  files. Do not cite IDs; cite the form and the language.
- **Superscripts are flattened.** `q<ex>uar</ex><hi rend="superscript">ters</hi>`
  becomes `q(uar)ters`; which letters were raised is lost.
- **Some entries are not abbreviations.** A few `<ex>` elements hold editorial
  words or whole phrases, such as `((sic.))`, `(blank)` and
  `(Ecce Rex tuus, venit, &c.)`, and a few forms contain digits, such as `2u(m)`.
- **`cert="low"`.** The TEI header says it marks entries whose *only*
  attestations are inside `<supplied>`, but the code marks an entry if *any*
  attestation is. Only one entry carries the flag at present, and the JSON and
  web page do not show it.
- **Language names** are mapped from codes in a table that is repeated in
  `generateAbbreviationList.xsl` and `generateJSON.xsl`. A new code needs
  adding to both; until then the raw code is shown.
