# Waveshaper review — 2026-12-19

## Headline finding: the script is not in GitHub

`scan-waveshaper.sh` does not exist in `gowith133-rgb/Metamatrix_v_2` at HEAD
(85b82c8, 2026-11-11), in any subdir (`code/`, `docs/`, `hardware/`), or in
GitHub code search (`waveshaper user:gowith133-rgb` = 0, `scan-waveshaper`
global = 0). The repo has only 8 commits; the script was never committed.
It lived only in `~/Metamatrix_v_2/` on the Metafe, and that directory is gone.
**The original is lost unless Mark has another copy (Drive / notebook).**
What survives is the decode description: sovereign node security auditor for
WAVESHAPER.V2 RAT indicators, persistence endpoints, malicious packages
(e.g. plain-crypto-js). So this is a rebuild, not a restore — draft v2 in
this folder, written fresh to that spec, read-only by construction.

Related repo item: `security_spec.md` is Firebase/Firestore rules testing —
unrelated to node auditing. Related on-phone item: `~/audit_node.sh`
(Aug 26) is a toolchain/health check (arch, clang, python, sqlite, ports,
wakelock) — safe, still present, complementary, not a security scanner.

## The dead cron, exactly

Metafe crontab (read 2026-12-19):
```
0 0 * * * /data/data/com.termux/files/home/Metamatrix_v_2/scan-waveshaper.sh >> /data/data/com.termux/files/home/audit.log 2>&1
```
Two failures stacked:
1. Target directory `~/Metamatrix_v_2` does not exist.
2. `~/audit.log` does not exist either — shell redirection would have created
   it even on exec failure, and no `crond` process was visible. So the cron
   daemon itself likely isn't running/boot-started; the job may never have
   fired at all. Re-arming means fixing the daemon, not just the path.
   (crond/crontab binaries exist in Termux usr/bin.)

## Is the rebuild safe to run read-only?

Draft `scan-waveshaper-v2.sh` in this folder: yes. It only reads
(crontab -l, ls, sha256sum of boot hooks + authorized_keys *fingerprints
count only*, port listing, find for known-bad package names, recent-exec
listing), writes only its own log/flag/receipt files, makes no network calls,
kills nothing, edits nothing. Exit codes: 0 clean, 1 findings, 2 scan error.
`--dry-run` prints without writing flag/receipt. Syntax-checked with bash -n.
Not deployed; not run on either phone.

## Improvement plan, ranked

1. **Baseline + diff, not just indicators.** First clean run records hashes
   of boot hooks, crontab, authorized_keys count, listening ports, installed
   package list. Later runs flag *changes*. Indicators age out; change
   detection doesn't. (Draft implements baseline file + diff.)
2. **Alert path Pepper can see.** Findings write `~/audit_alert.flag`
   (JSON: time, host, findings) + append `~/audit.log`. Pepper's existing
   watchers/back-door checks can stat the flag; no cloud, no push service.
3. **SRSI receipt per scan.** Hash the scan report, anchor only the hash +
   verdict (clean/findings count) as a NODE_AUDIT block via the existing
   SRSI writer path — public proof the node was audited, zero raw findings
   published. Needs a small writer addition; do after v2 proves out locally.
4. **Both phones.** Same script on Metamoto (Charlie's phone) — but schedule
   it off-peak and read-only; it must never touch :8085 or compete for RAM
   (pure shell, negligible footprint). Metamoto clock is MST — timestamps
   in UTC in the draft to kill skew confusion.
5. **Indicator refresh discipline.** Known-bad npm/pip names list is a
   separate small file Mark/Pepper can update without touching logic;
   seed with plain-crypto-js class names from the original spec. No
   auto-fetching threat feeds (sovereign/offline rule) — updates ride in
   with Pepper's normal visits.
6. **Fix the scheduler properly.** Prefer the existing stack watchdog /
   boot-hook pattern over crond (which apparently never ran): a daily
   check inside watchdog, or termux-services runit entry like Metamoto's.
   One less daemon, survives reboot the same way the stack does.
7. **Fold in audit_node.sh** toolchain checks as a `--health` section so
   one nightly report covers security + node health.

## Exact deploy steps (for Mark's go — none done yet)

1. Pepper scp's `scan-waveshaper-v2.sh` to Metafe `~/` (md5 verified
   on-device), `chmod +x`.
2. Dry-run by hand: `~/scan-waveshaper-v2.sh --dry-run` — review output
   together; tune port allowlist to the real stack.
3. Baseline run: `~/scan-waveshaper-v2.sh --baseline`.
4. Wire scheduler: add daily invocation to stack watchdog (preferred) or
   start crond via boot hook + fix cron path to `~/scan-waveshaper-v2.sh`.
   Remove the dead Metamatrix_v_2 cron line either way.
5. Repeat 1–3 on Metamoto via Metafe hop (read-only, off-peak).
6. After a week of clean receipts: add SRSI NODE_AUDIT anchoring.
7. Commit script to Metamatrix_v_2 repo so it can't be lost again.

## Open question for Mark
Any other copy of the original (Drive, notebook, old phone backup)? If yes,
diff its indicator list into v2 before baseline. If no, v2 stands as rebuild.
