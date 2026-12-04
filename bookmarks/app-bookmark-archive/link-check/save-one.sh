#!/usr/bin/env bash
# Asks the Wayback Machine to save one page ("Save Page Now").
# Prints a line: new snapshot timestamp (or "failed"), reply code, address.
# Prints nothing if the Wayback Machine is busy, refuses (520) or does not answer, so the address is tried again on the next run.
url="$1"
for try in 1 2 3; do
  reply=$(curl -s -m 150 -A "bookmark-link-check/1.0" -o /dev/null -w '%{http_code}\t%{redirect_url}' \
    "https://web.archive.org/save/$url" 2>/dev/null)
  code="${reply%%$'\t'*}"
  # A saved page answers with a redirect to its new snapshot: /web/<14-digit timestamp>/<address>
  snap=$(grep -o '/web/[0-9]\{14\}' <<<"$reply" | grep -o '[0-9]\{14\}' | head -1)
  if [ -n "$snap" ]; then printf '%s\t%s\t%s\n' "$snap" "$code" "$url"; sleep 8; exit 0; fi
  # 429 = asked too fast, 520 = the Wayback Machine turning us away, 000 = no answer: wait and try again.
  # Any other reply means the page could not be saved.
  if [ "$code" != "429" ] && [ "$code" != "520" ] && [ "$code" != "000" ]; then printf 'failed\t%s\t%s\n' "$code" "$url"; sleep 8; exit 0; fi
  sleep $((try * 90))
done
