#!/data/data/com.termux/files/usr/bin/bash
# scan-waveshaper-v2.sh — sovereign node security auditor (rebuild, 2026-12-19)
# READ-ONLY: reads system state, writes only its own log/flag/receipt/baseline.
# No network calls. Kills nothing. Edits nothing.
# Exit: 0 clean, 1 findings, 2 scan error.
# Usage: scan-waveshaper-v2.sh [--dry-run] [--baseline]
set -u
MODE="scan"; [ "${1:-}" = "--dry-run" ] && MODE="dry"
[ "${1:-}" = "--baseline" ] && MODE="baseline"
HOME_DIR="${HOME:-/data/data/com.termux/files/home}"
BASE="$HOME_DIR/.waveshaper_baseline"
LOG="$HOME_DIR/audit.log"
FLAG="$HOME_DIR/audit_alert.flag"
TS="$(date -u +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date)"
HOST="$(hostname 2>/dev/null || echo unknown)"
FINDINGS=""; add(){ FINDINGS="${FINDINGS}$1
"; }

# 1. Known-bad package names (seed list; extend in ~/.waveshaper_badnames)
BAD="plain-crypto-js"
[ -f "$HOME_DIR/.waveshaper_badnames" ] && BAD="$BAD $(cat "$HOME_DIR/.waveshaper_badnames")"
for name in $BAD; do
  hit="$(find "$HOME_DIR" -maxdepth 6 -type d -name "$name" 2>/dev/null | head -3)"
  [ -n "$hit" ] && add "BAD_PACKAGE $name at: $hit"
done

# 2. Persistence surface snapshot (hashes only, no contents)
snap() {
  { crontab -l 2>/dev/null | sha256sum
    ls "$HOME_DIR/.termux/boot/" 2>/dev/null
    sha256sum "$HOME_DIR"/.termux/boot/* 2>/dev/null | awk '{print $1}'
    grep -c . "$HOME_DIR/.ssh/authorized_keys" 2>/dev/null || echo 0
    (ss -tln 2>/dev/null || netstat -tln 2>/dev/null) | awk 'NR>1{print $4}' | sort -u
  } 2>/dev/null
}
SNAP="$(snap)"
if [ "$MODE" = "baseline" ]; then
  printf '%s\n' "$SNAP" > "$BASE"; echo "baseline written: $BASE"; exit 0
fi
if [ -f "$BASE" ]; then
  if ! printf '%s\n' "$SNAP" | diff -q - "$BASE" >/dev/null 2>&1; then
    add "PERSISTENCE_CHANGE boot/cron/keys/ports differ from baseline"
  fi
else
  add "NO_BASELINE run with --baseline after a known-clean check"
fi

# 3. Recently modified executables in home (7d, top level dirs)
RECENT="$(find "$HOME_DIR" -maxdepth 2 -type f -perm -u+x -mtime -7 2>/dev/null | head -20)"
[ -n "$RECENT" ] && add "RECENT_EXEC (review): $RECENT"

# 4. .ssh permissions sanity
for f in "$HOME_DIR/.ssh" "$HOME_DIR/.ssh/authorized_keys"; do
  [ -e "$f" ] || continue
  perm="$(stat -c %a "$f" 2>/dev/null || echo '?')"
  case "$perm" in 700|600|400) ;; *) add "SSH_PERMS $f is $perm";; esac
done

# Verdict + receipt
if [ -n "$FINDINGS" ]; then VERDICT="FINDINGS"; RC=1; else VERDICT="CLEAN"; RC=0; fi
REPORT="[$TS] host=$HOST verdict=$VERDICT
$FINDINGS"
HASH="$(printf '%s' "$REPORT" | sha256sum | awk '{print $1}')"
echo "$REPORT"
echo "receipt_sha256=$HASH"
if [ "$MODE" != "dry" ]; then
  printf '%s receipt=%s\n' "$REPORT" "$HASH" >> "$LOG"
  if [ "$RC" = 1 ]; then
    printf '{"ts":"%s","host":"%s","verdict":"FINDINGS","receipt":"%s"}\n' \
      "$TS" "$HOST" "$HASH" > "$FLAG"
  else
    rm -f "$FLAG"
  fi
fi
exit $RC
