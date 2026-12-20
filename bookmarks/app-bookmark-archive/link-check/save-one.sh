#!/usr/bin/env bash
# Asks the Wayback Machine to save one page, logged in to an archive.org account ("Save Page Now 2" API).
# Prints a line: new snapshot timestamp (or "failed"), reply, address.
# Prints nothing if the Wayback Machine is busy or does not answer, so the address is tried again on the next run.
# Exits 255 (which stops save.sh) if the keys are missing or the account's daily limit is reached.
#
# Needs the account's API keys in ~/.archive-org-keys, one line:  ACCESSKEY:SECRETKEY
# (get them at https://archive.org/account/s3.php). Keep that file out of git.
url="$1"
keys=$(cat ~/.archive-org-keys 2>/dev/null | tr -d ' \r\n')
if [ -z "$keys" ]; then echo "no keys in ~/.archive-org-keys" >&2; exit 255; fi
auth="Authorization: LOW $keys"
field() { grep -o "\"$1\": *\"[^\"]*\"" | head -1 | sed 's/.*: *"//; s/"$//'; }

# Errors that are about the Wayback Machine or our account, not the page: try again on a later run.
retry_later='error:(too-many-requests|user-session-limit|no-browsers-available|overloaded|celery|proxy-error|capture-location-error|job-failed|bandwidth-limit-exceeded|blocked-client-ip|soft-time-limit-exceeded)'

for try in 1 2 3; do
  reply=$(curl -s -m 60 -A "bookmark-link-check/1.0" -H "Accept: application/json" -H "$auth" \
    --data-urlencode "url=$url" -d "skip_first_archive=1" "https://web.archive.org/save" 2>/dev/null)
  job=$(field job_id <<<"$reply")
  if [ -n "$job" ]; then break; fi
  ext=$(field status_ext <<<"$reply")
  if [ "$ext" = "error:too-many-daily-captures" ]; then echo "daily limit reached" >&2; exit 255; fi
  if [ "$ext" = "error:unauthorized" ]; then echo "keys refused" >&2; exit 255; fi
  if [ -n "$ext" ] && ! grep -Eq "^($retry_later)$" <<<"$ext"; then printf 'failed\t%s\t%s\n' "$ext" "$url"; exit 0; fi
  sleep $((try * 60))   # busy, rate-limited or no answer: wait and try again
done
[ -z "$job" ] && exit 0

# The save runs as a job: check on it every 10 seconds for up to 4 minutes.
for i in $(seq 24); do
  sleep 10
  status=$(curl -s -m 30 -A "bookmark-link-check/1.0" -H "Accept: application/json" -H "$auth" \
    "https://web.archive.org/save/status/$job" 2>/dev/null)
  case "$(field status <<<"$status")" in
    success) printf '%s\t%s\t%s\n' "$(field timestamp <<<"$status")" "200" "$url"; sleep 5; exit 0 ;;
    error)
      ext=$(field status_ext <<<"$status")
      if [ "$ext" = "error:too-many-daily-captures" ]; then echo "daily limit reached" >&2; exit 255; fi
      if grep -Eq "^($retry_later)$" <<<"$ext"; then exit 0; fi
      printf 'failed\t%s\t%s\n' "${ext:-error}" "$url"; sleep 5; exit 0 ;;
  esac
done
exit 0   # still pending after 4 minutes: try again on a later run
