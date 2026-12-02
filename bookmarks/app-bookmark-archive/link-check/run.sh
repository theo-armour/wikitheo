#!/usr/bin/env bash
# Checks every bookmark address and writes ../../bookmark-data-files/link-status.json for the viewer.
#
#   bash run.sh          run everything (safe to run again: finished work is skipped)
#   bash run.sh build    only rebuild link-status.json from the results so far
#
# Step 1 visits each address once. Step 2 asks the Wayback Machine about the ones that are gone or moved.
# Working files (all.tsv, results.tsv, wayback.tsv, run.log) stay in this folder.

cd "$(dirname "$0")" || exit 1
export LC_ALL=C
data=../../bookmark-data-files
out=$data/link-status.json
log() { echo "$(date '+%Y-%m-%d %H:%M:%S')  $*" | tee -a run.log; }

# Addresses that look private are never visited or sent anywhere.
private='://[^/]*@|://(docs|mail|drive|accounts|calendar|photos|contacts|myaccount|keep|admin|script|sites|groups|voice|hangouts|meet|chat|classroom|payments|pay|takeout|analytics|ads|adwords|console)\.google\.|localhost|://127\.|://192\.168\.|://10\.|://172\.(1[6-9]|2[0-9]|3[01])\.|dropbox\.com|onedrive|sharepoint|icloud\.com|facebook\.com|linkedin\.com|live\.com|outlook\.|office\.com|office365|slack\.com|trello\.com|evernote\.com|notion\.so|://([^/]*\.)?box\.com|zoom\.us|bank|paypal|chase\.com|wellsfargo|schwab|fidelity|vanguard|venmo|irs\.gov|ssa\.gov|healthcare|mychart|kaiser|your-account|[?&](token|access_token|key|api_key|apikey|auth|session|sid|sig|signature|password|pwd|secret|code|invite|share|usp)=|/(login|signin|sign-in|account|settings|admin|dashboard|checkout|cart|orders?|billing|inbox|messages)([/?#]|$)'

# ---------- The list of addresses: address, earliest save date (seconds) ----------
make_list() {
  {
    for file in "$data"/favorites_12_1_26.html "$data"/raindrop-io.html; do
      grep -o '<DT><A HREF="https\?://[^"]*" ADD_DATE="[0-9]*"' "$file" |
        sed -E 's/<DT><A HREF="//; s/" ADD_DATE="/\t/; s/"$//'
    done |
      sed -e "s/&#39;/'/g" -e 's/&quot;/"/g' -e 's/&lt;/</g' -e 's/&gt;/>/g' -e 's/&amp;/\&/g'
    # Pinboard: an "href" line, then a "time" line a few lines later.
    awk '/^    "href": "/ { url = $0; sub(/^    "href": "/, "", url); sub(/",$/, "", url); gsub(/\\\//, "/", url) }
         /^    "time": "/ { t = $0; sub(/^    "time": "/, "", t); gsub(/[-T:Z",]/, " ", t)
                            if (url ~ /^https?:\/\//) print url "\t" mktime(t) }' "$data"/pinboard_export.2026.12.02_04.39.json
  } | sort -t$'\t' -k1,1 -k2,2n | awk -F'\t' '!seen[$1]++' > all.tsv
  grep -iE "$private" all.tsv > private.tsv
  grep -viE "$private" all.tsv > public.tsv
  log "addresses: $(wc -l < all.tsv) in all, $(wc -l < private.tsv) private-looking and skipped, $(wc -l < public.tsv) to check"
}

# ---------- Step 1: visit each address ----------
visit() {
  touch results.tsv
  # Shuffled, so that no single site gets a burst of visits.
  awk -F'\t' 'FILENAME == "results.tsv" { if (NF == 4) done[$4] = 1; next } !($1 in done) { print rand() "\t" $1 }' results.tsv public.tsv |
    sort -n | cut -f2- > todo.txt
  log "step 1: $(wc -l < todo.txt) addresses to visit"
  xargs -r -d '\n' -n 1 -P 20 ./check-one.sh < todo.txt >> results.tsv 2>/dev/null

  # Second, gentler try for anything that failed to connect: a busy moment should not mark a site as gone.
  awk -F'\t' 'NF == 4 { last[$4] = $2 } END { for (url in last) if (last[url] != 0) print url }' results.tsv > retry.txt
  log "step 1: second try for $(wc -l < retry.txt) addresses that did not connect"
  xargs -r -d '\n' -n 1 -P 6 ./check-one.sh < retry.txt >> results.tsv 2>/dev/null
  log "step 1 done: $(awk -f classify.awk results.tsv | cut -f2 | sort | uniq -c | tr -s ' \n' ' ')"
}

# ---------- Step 2: look up the gone and moved ones in the Wayback Machine ----------
wayback() {
  touch wayback.tsv
  awk -f classify.awk results.tsv | awk -F'\t' '$2 ~ /^(page-gone|site-gone|moved-site|moved-home)$/ { print $1 }' > lost.txt
  awk -F'\t' 'FILENAME == "wayback.tsv" { if (NF == 3) done[$3] = 1; next }
              FILENAME == "all.tsv" { added[$1] = $2; next }
              !($1 in done) { print $1; print added[$1] }' wayback.tsv all.tsv lost.txt > todo-wayback.txt
  log "step 2: $(wc -l < lost.txt) gone or moved, $(($(wc -l < todo-wayback.txt) / 2)) still to look up"
  xargs -r -d '\n' -n 2 -P 2 ./wayback-one.sh < todo-wayback.txt >> wayback.tsv 2>/dev/null
  log "step 2 done: $(awk -F'\t' 'NF == 3 { print ($1 == "none") ? "not-archived" : "archived" }' wayback.tsv | sort | uniq -c | tr -s ' \n' ' ')"
}

# ---------- Step 3: write link-status.json ----------
# {"checked": "YYYY-MM-DD", "links": {"address": ["status", "snapshot"], ...}}
# snapshot is a Wayback timestamp, "none" when the Wayback Machine has no copy, or "" when it was not asked.
build() {
  {
    awk -f classify.awk results.tsv
    awk -F'\t' '{ print $1 "\tskipped" }' private.tsv
  } | awk -F'\t' -v today="$(date '+%Y-%m-%d')" '
    function json(text) { gsub(/\\/, "\\\\", text); gsub(/"/, "\\\"", text); gsub(/[\001-\037]/, "", text); return text }
    FILENAME == "wayback.tsv" { if (NF == 3) snapshot[$3] = $1; next }
    FNR == 1 { printf "{\"checked\": \"%s\", \"links\": {\n", today }
    { printf "%s\"%s\": [\"%s\", \"%s\"]", (FNR > 1 ? ",\n" : ""), json($1), $2, snapshot[$1] }
    END { print "\n}}" }' wayback.tsv - > "$out"
  log "wrote $out: $(grep -c '^"' "$out") addresses"
}

if [ "$1" = "build" ]; then build; exit; fi
log "run started"
make_list
visit
wayback
build
log "run finished"
