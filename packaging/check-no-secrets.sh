#!/bin/bash
# check-no-secrets.sh: refuses secrets (OpenSpace Mac port, P6 step 9)
# Refuses secrets (P6 kickoff, step 9). Run it on packaging/, on the files staged for a commit
# to packaging/, and on the SSD's to-air/ folder before telling Dave it is ready.
#
# usage: check-no-secrets.sh <dir>...        every file under each folder
#        check-no-secrets.sh --staged        the files staged in this git repository
#
# A hit is a STOP: do not commit it, do not move it, tell Dave. Exits 1 on any hit, 0 if clean.
#
# It finds:
#   - key and certificate files by name: *.p12 *.p8 *.pem *.key *.cer (also inside zips)
#   - files containing a PEM private-key or encrypted-key line (-----BEGIN ... PRIVATE KEY-----)
#   - an app-specific password: four groups of four lower-case letters joined by hyphens
#   - a password option on a command line, given a value
# Allowed (known placeholders, not secrets): a --password whose value is "...", or a value
# in capitals such as APP_SPECIFIC_PASSWORD (the Domebase model in packaging/air-first-run/).
set -u
hits=0
hit() { echo "SECRET? $1: $2"; hits=$((hits + 1)); }

SELF="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
scan_file() {
  local f=$1 base
  cmp -s "$f" "$SELF" && return  # this script names the patterns it seeks
  # any version of this script (copies in transfer folders): it carries this marker line
  head -3 "$f" 2>/dev/null | grep -qx '# check-no-secrets.sh: refuses secrets (OpenSpace Mac port, P6 step 9)' && return
  base=$(basename "$f")
  case "$base" in
    *.p12|*.p8|*.pem|*.key|*.cer) hit "$f" "key or certificate file by name" ;;
  esac
  case "$base" in
    *.zip)
      # names inside the zip, without unpacking it
      if unzip -Z1 "$f" 2>/dev/null | grep -Ei '\.(p12|p8|pem|key|cer)$' >/dev/null; then
        hit "$f" "key or certificate file inside the zip: $(unzip -Z1 "$f" | grep -Ei '\.(p12|p8|pem|key|cer)$' | head -3 | tr '\n' ' ')"
      fi
      return ;;
  esac
  # a private key: the PEM marker. In compiled code (Mach-O) the marker alone is a parser's
  # constant (OpenSSL, Qt, Node and Chromium all carry it), so there it counts only when a
  # line of base64 key data (40+ characters) follows it, as in a real PEM block
  # (the full PEM line: the words alone appear in instructions, such as P6-AIR-NOTARISE.md's grep)
  if LC_ALL=C grep -qE -e '-----BEGIN [A-Z ]*(PRIVATE KEY|ENCRYPTED)[A-Z ]*-----' "$f" 2>/dev/null; then
    if file -b "$f" | grep -q Mach-O; then
      if LC_ALL=C strings -a -n 8 "$f" | grep -A1 -E -e '-----BEGIN [A-Z ]*(PRIVATE KEY|ENCRYPTED)[A-Z ]*-----' |
         grep -qE '^[A-Za-z0-9+/=]{40,}$'; then
        hit "$f" "contains a PEM private-key block"
      fi
    else
      hit "$f" "contains a private-key marker"
    fi
  fi
  if ! LC_ALL=C grep -Iq . "$f" 2>/dev/null; then
    return  # binary or empty: no text patterns
  fi
  local l
  l=$(LC_ALL=C grep -nE '(^|[^a-z0-9-])[a-z]{4}-[a-z]{4}-[a-z]{4}-[a-z]{4}([^a-z0-9-]|$)' "$f" | head -1)
  [ -n "$l" ] && hit "$f" "looks like an app-specific password (line ${l%%:*})"
  l=$(LC_ALL=C grep -nE -- '--password[ =]+[^ ]' "$f" | grep -vE -- '--password[ =]+(\.\.\.|[A-Z_]+([^A-Za-z0-9_]|$)|"\$|\$)' | head -1)
  [ -n "$l" ] && hit "$f" "a password option with a value (line ${l%%:*})"
}

if [ "${1:-}" = --staged ]; then
  while IFS= read -r -d '' f; do
    [ -f "$f" ] && scan_file "$f"
  done < <(git diff --cached --name-only -z --diff-filter=ACMR)
  where="the staged files"
else
  [ $# -ge 1 ] || { echo "usage: $0 <dir>... | --staged" >&2; exit 2; }
  for d in "$@"; do
    [ -e "$d" ] || { echo "no such folder: $d" >&2; exit 2; }
    while IFS= read -r -d '' f; do
      scan_file "$f"
    done < <(find "$d" -type f -not -name .DS_Store -print0)
  done
  where="$*"
fi
if [ $hits -gt 0 ]; then
  echo "check-no-secrets: $hits hit(s) in $where. STOP: do not commit or move these files; tell Dave."
  exit 1
fi
echo "check-no-secrets: clean ($where)"
