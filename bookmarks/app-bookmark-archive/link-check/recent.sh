#!/usr/bin/env bash
# For every address that is alive, asks the Wayback Machine for its newest snapshot.
# Results go to recent.tsv: snapshot timestamp (or "none"), snapshot status, address.
#
#   bash recent.sh        look up every live address (safe to run again: finished work is skipped)
#   bash recent.sh 200    look up only the next 200
#   bash recent.sh count  only print the summary so far

cd "$(dirname "$0")" || exit 1
export LC_ALL=C
log() { echo "$(date '+%Y-%m-%d %H:%M:%S')  $*" | tee -a run.log; }

# How old is the newest snapshot of each live address?
summary() {
  awk -F'\t' 'NF == 3 { print ($1 == "none") ? "no snapshot" : "newest snapshot from " substr($1, 1, 4) }' recent.tsv |
    sort | uniq -c
}

touch recent.tsv
if [ "$1" = "count" ]; then summary; exit; fi

# Shuffled, so a part-finished run is a fair sample. Each address is followed by today's date in seconds.
now=$(date +%s)
awk -f classify.awk results.tsv | awk -F'\t' '$2 == "alive" { print $1 }' > alive.txt
awk -F'\t' -v now="$now" 'FILENAME == "recent.tsv" { if (NF == 3) done[$3] = 1; next }
                          !($1 in done) { print rand() "\t" $1 "\t" now }' recent.tsv alive.txt |
  sort -n | cut -f2- | head -n "${1:-1000000}" | tr '\t' '\n' > todo-recent.txt
log "recent: $(wc -l < alive.txt) live addresses, looking up $(($(wc -l < todo-recent.txt) / 2))"
xargs -r -d '\n' -n 2 -P 2 ./wayback-one.sh < todo-recent.txt >> recent.tsv 2>/dev/null
log "recent done: $(wc -l < recent.tsv) looked up so far"
summary
