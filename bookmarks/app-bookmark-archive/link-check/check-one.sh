#!/usr/bin/env bash
# Visits one address once and prints a line: status code, curl exit code, final address, original address.
url="$1"
out=$(curl -s -o /dev/null -L --max-redirs 6 -m 25 --connect-timeout 10 \
  -A "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/130.0.0.0 Safari/537.36" \
  -H "Accept: text/html,application/xhtml+xml" -w '%{http_code}\t%{url_effective}' "$url" 2>/dev/null)
code=$?
printf '%s\t%s\t%s\t%s\n' "${out%%$'\t'*}" "$code" "${out#*$'\t'}" "$url"
