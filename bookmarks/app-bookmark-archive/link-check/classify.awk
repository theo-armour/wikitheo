# Turns results.tsv (status code, curl exit code, final address, original address)
# into one line per address: address, status. The last result for an address wins.
#
# Statuses:
#   alive       the page answered at its own site
#   page-gone   the site answered "not found" (404 or 410)
#   site-gone   the site's name no longer exists
#   moved-site  the address now lands on a different site (often a sold or parked domain)
#   moved-home  the address now lands on the site's home page
#   blocked     the site refuses automated visits, so its state is unknown
#   error       timeout or connection problem, so its state is unknown

function host(u) {
  sub(/^https?:\/\//, "", u); sub(/[\/?#].*/, "", u); sub(/:[0-9]+$/, "", u); sub(/^www\./, "", u)
  return tolower(u)
}

# The owned part of a host name: example.com, or example.co.uk.
function site(h,    n, parts) {
  n = split(h, parts, ".")
  if (n <= 2) return h
  if (length(parts[n]) == 2 && parts[n - 1] ~ /^(co|com|org|net|ac|gov|edu)$/) return parts[n - 2] "." parts[n - 1] "." parts[n]
  return parts[n - 1] "." parts[n]
}

function path(u) {
  sub(/^https?:\/\/[^\/?#]*/, "", u); sub(/[?#].*/, "", u)
  return u
}

BEGIN { FS = "\t"; OFS = "\t" }

NF == 4 && $4 ~ /^https?:\/\// {
  code = $1; exit_code = $2; final = $3; url = $4
  if (exit_code == 6) status = "site-gone"
  else if (exit_code != 0) status = "error"
  else if (code == 404 || code == 410) status = "page-gone"
  else if (code >= 200 && code < 300) {
    if (site(host(final)) != site(host(url))) status = "moved-site"
    else if (path(final) ~ /^\/?$/ && path(url) !~ /^\/?$/) status = "moved-home"
    else status = "alive"
  }
  else status = "blocked"
  if (!(url in seen)) { order[++count] = url; seen[url] = 1 }
  result[url] = status
}

END { for (i = 1; i <= count; i++) print order[i], result[order[i]] }
