#!/usr/bin/env bash
# Asks the Wayback Machine to save every live address that it has no snapshot of (from recent.tsv).
# Results go to saved.tsv: new snapshot timestamp (or "failed"), reply code, address.
#
#   bash save.sh        save them all, one at a time (safe to run again: finished work is skipped)
#   bash save.sh 20     save only the next 20
#   bash save.sh count  only print the summary so far

cd "$(dirname "$0")" || exit 1
export LC_ALL=C
log() { echo "$(date '+%Y-%m-%d %H:%M:%S')  $*" | tee -a run.log; }
summary() { awk -F'\t' 'NF == 3 { print ($1 == "failed") ? "could not be saved (reply " $2 ")" : "saved" }' saved.tsv | sort | uniq -c; }

touch saved.tsv
if [ "$1" = "count" ]; then summary; exit; fi

awk -F'\t' 'NF == 3 && $1 == "none" { print $3 }' recent.tsv > unsaved.txt
awk -F'\t' 'FILENAME == "saved.tsv" { if (NF == 3) done[$3] = 1; next } !($1 in done)' saved.tsv unsaved.txt |
  head -n "${1:-1000000}" > todo-save.txt
log "save: $(wc -l < unsaved.txt) live addresses without a snapshot, saving $(wc -l < todo-save.txt)"
xargs -r -d '\n' -n 1 -P 1 ./save-one.sh < todo-save.txt >> saved.tsv 2>/dev/null
log "save done: $(wc -l < saved.tsv) handled so far"
summary
