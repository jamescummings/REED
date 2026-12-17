#!/usr/bin/env bash
#
# Rebuilds the REED abbreviation wordlist and the JSON that abbr.html loads.
#
#   ./build.sh          full build:  data/*.xml  ->  abbreviations-wordlist.xml  ->  abbr.json
#   ./build.sh json     quick build: existing abbreviations-wordlist.xml  ->  abbr.json
#   ./build.sh --help   show this text
#
# Saxon (XSLT 3.0, so Saxon-HE 10 or later) is found in this order:
#   1. $SAXON       a full command, e.g.  SAXON="java -jar /opt/saxon/saxon-he-12.4.jar" ./build.sh
#   2. a `saxon` or `saxon-he` command on your PATH (Homebrew, apt and others install one)
#   3. $SAXON_JAR   the path to a Saxon-HE jar, run with `java -jar`
#
# Other settings (environment variables):
#   DATA_DIR        folder of REED TEI files to read           (default: data/)
#   UPDATE_HTML     set to 0 to leave abbr.html alone          (default: 1)
#                   By default the "There are N distinct forms..." sentence and the
#                   "Version:" date in abbr.html are updated to match the new data.
#
# Output files are written to a temporary name first and only moved into place once
# the step succeeds, so a failed run never leaves a half-written file behind.

set -euo pipefail

# Always work in the folder this script lives in, wherever it was run from.
cd "$(dirname "${BASH_SOURCE[0]}")"

WORDLIST=abbreviations-wordlist.xml
JSON=abbr.json
HTML=abbr.html
DATA_DIR=${DATA_DIR:-data/}
UPDATE_HTML=${UPDATE_HTML:-1}

mode=${1:-all}
case "$mode" in
    all|json) ;;
    -h|--help|help) sed -n '3,/^$/p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $mode (try --help)" >&2; exit 2 ;;
esac

# ---------------------------------------------------------------- find Saxon
if [[ -n "${SAXON:-}" ]]; then
    read -r -a saxon <<< "$SAXON"
elif command -v saxon >/dev/null 2>&1; then
    saxon=(saxon)
elif command -v saxon-he >/dev/null 2>&1; then
    saxon=(saxon-he)
elif [[ -n "${SAXON_JAR:-}" ]]; then
    command -v java >/dev/null 2>&1 || { echo "Error: SAXON_JAR is set but java was not found." >&2; exit 1; }
    saxon=(java -jar "$SAXON_JAR")
else
    cat >&2 <<'EOF'
Error: could not find Saxon.
Install Saxon-HE (https://www.saxonica.com/download/java.xml), then either put a
`saxon` command on your PATH, or run one of:
    SAXON_JAR=/path/to/saxon-he-12.4.jar ./build.sh
    SAXON="java -jar /path/to/saxon-he-12.4.jar" ./build.sh
EOF
    exit 1
fi

tmp_files=()
cleanup() { [[ ${#tmp_files[@]} -gt 0 ]] && rm -f "${tmp_files[@]}"; return 0; }
trap cleanup EXIT

# Runs Saxon, writing to a temporary file, then moves it over the real one.
# usage: run_saxon OUTPUT_FILE saxon-arguments...
run_saxon() {
    local out=$1; shift
    local tmp="$out.tmp.$$"
    tmp_files+=("$tmp")
    "${saxon[@]}" "$@" -o:"$tmp"
    [[ -s "$tmp" ]] || { echo "Error: Saxon produced an empty $out" >&2; exit 1; }
    mv "$tmp" "$out"
}

# --------------------------------------------- step 1: TEI wordlist from REED
if [[ $mode == all ]]; then
    shopt -s nullglob
    sources=("$DATA_DIR"*.xml)
    shopt -u nullglob
    if [[ ${#sources[@]} -eq 0 ]]; then
        echo "Error: no .xml files found in $DATA_DIR (set DATA_DIR to the folder holding the REED TEI files)" >&2
        exit 1
    fi
    echo "[1/2] Extracting abbreviations from ${#sources[@]} REED file(s) in $DATA_DIR ..."
    # Quoted so the shell does not expand the * in files=*.xml.
    run_saxon "$WORDLIST" -xsl:generateAbbreviationList.xsl -it:main "dir=$DATA_DIR" 'files=*.xml'
    echo "      wrote $WORDLIST"
else
    [[ -f $WORDLIST ]] || { echo "Error: $WORDLIST not found; run ./build.sh with no arguments to create it." >&2; exit 1; }
fi

# ------------------------------------------------- step 2: JSON for abbr.html
echo "[2/2] Converting $WORDLIST to $JSON ..."
run_saxon "$JSON" -s:"$WORDLIST" -xsl:generateJSON.xsl
echo "      wrote $JSON ($(wc -c < "$JSON" | tr -d ' ') bytes)"

# ------------------------------------ summary, and keep abbr.html's text in sync
# generateJSON.xsl puts a small "meta" block in the JSON; read the figures back out of it.
meta() { grep -o "\"$1\":[\"0-9][^,}]*" "$JSON" | head -1 | cut -d: -f2- | tr -d '"'; }
forms=$(meta forms); instances=$(meta instances); languages=$(meta languages)
collections=$(meta collections); date=$(meta date)

echo
echo "$forms distinct forms from $instances abbreviated word instances"
echo "across $languages languages in $collections collections (data dated $date)"

if [[ $UPDATE_HTML == 1 && -f $HTML ]]; then
    tmp="$HTML.tmp.$$"; tmp_files+=("$tmp")
    sed -E \
        -e "s/There are [0-9]+ distinct forms from [0-9]+ abbreviated word instances across [0-9]+ languages found in [0-9]+ collections/There are $forms distinct forms from $instances abbreviated word instances across $languages languages found in $collections collections/" \
        -e "s#(<strong>Version:</strong> )[0-9-]+#\1$date#" \
        "$HTML" > "$tmp"
    if cmp -s "$tmp" "$HTML"; then
        echo "$HTML already up to date."
    else
        mv "$tmp" "$HTML"
        echo "Updated the figures and version date in $HTML."
    fi
    echo "Reminder: the list of collections in $HTML is typed by hand; check it if the set of collections changed."
fi
