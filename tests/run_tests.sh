#!/usr/bin/env bash
# =====================================================================
# run_tests.sh - regression tests for the account services system.
# Each case runs the real jobs in its own work directory and checks
# return codes, outputs and invariants. Exit 0 = all tests pass.
# =====================================================================
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T="$ROOT/tests"; OUT="$T/work"; EXP="$T/expected"
PASS=0; FAIL=0
rm -rf "$OUT"; mkdir -p "$OUT"
make -s -C "$ROOT" all >/dev/null 2>&1 || { echo "BUILD FAILED"; exit 1; }

ok()    { PASS=$((PASS+1)); echo "  PASS  $1"; }
ko()    { FAIL=$((FAIL+1)); echo "  FAIL  $1"; }
check() { if eval "$2"; then ok "$1"; else ko "$1"; fi; }
job()   { # job <case> <JOB> [VAR=value ...] -> prints RC, log in <case>.log
  local c=$1 j=$2; shift 2
  env WORK="$OUT/$c" "$@" "$ROOT/run_job.sh" "$j" >> "$OUT/$c.log" 2>&1
  echo $?
}
same()  { diff -q <(sed 's/ *$//' "$1") <(sed 's/ *$//' "$2") >/dev/null; }
totals(){ sed -n '/ACCOUNTS READ/,$p' "$1"; }

echo "TC01 initial load of the indexed file"
rc=$(job tc01 LOAD)
check "ACCTLOAD RC=0"                         '[ "$rc" = 0 ]'
rc=$(job tc01 LIST)
check "unload equals the input file"          'same "$ROOT/data/accounts_seq.dat" "$OUT/tc01/customer_list.dat"'

echo "TC02 load rejects duplicate / out-of-sequence keys"
rc=$(job tc02 LOAD SEQIN="$T/data/accounts_bad_sequence.dat")
check "ACCTLOAD RC=4"                         '[ "$rc" = 4 ]'
check "2 records rejected"                    'grep -q "REJECTED : 0000002" "$OUT/tc02.log"'

echo "TC03 maintenance requests through the service program"
job tc03 LOAD >/dev/null
rc=$(job tc03 MAINT)
check "ACCTBAT RC=4 (some requests refused)"  '[ "$rc" = 4 ]'
check "responses match expected"              'same "$EXP/maintenance_responses.txt" "$OUT/tc03/maintenance_responses.txt"'
check "audit trail matches expected"          'same "$EXP/audit_trail.dat" "$OUT/tc03/audit_trail.dat"'
job tc03 LIST >/dev/null
check "file after maintenance matches"        'same "$EXP/customer_list_after_maint.dat" "$OUT/tc03/customer_list.dat"'
for code in 00 10 13 22 40 41 43; do
  check "response code $code is produced" "cut -c17-18 '$OUT/tc03/maintenance_responses.txt' | grep -qx $code"
done
check "inquiries and browses are not audited" '! grep -q -e " INQR " -e " BRWS " "$OUT/tc03/audit_trail.dat"'

echo "TC04 browse and list by alternate key (customer name)"
job tc03 LIST LIST_ORDER=NAME >/dev/null
names=$(cut -c11-40 "$OUT/tc03/customer_list.dat")
check "unload by name is in name order"       '[ "$names" = "$(printf "%s\n" "$names" | LC_ALL=C sort)" ]'
check "browse from P returns PHAM, SOPHIE, TRAN" \
  '[ "$(grep -e "^BRWS" -e "^BRWN" "$OUT/tc03/maintenance_responses.txt" | cut -c61-66 | xargs)" = "PHAM M SOPHIE TRAN T" ]'

echo "TC05 month-end interest, uninterrupted run"
cp -r "$OUT/tc03" "$OUT/tc05"
rc=$(job tc05 INTEREST)
check "INTCALC RC=0"                          '[ "$rc" = 0 ]'
check "interest report matches expected"      'same "$EXP/interest_report.txt" "$OUT/tc05/interest_report.txt"'
job tc05 LIST >/dev/null
check "balances after interest match"         'same "$EXP/customer_list_after_interest.dat" "$OUT/tc05/customer_list.dat"'

echo "TC06 abend half-way, then restart from the checkpoint"
cp -r "$OUT/tc03" "$OUT/tc06"
rc=$(job tc06 INTEREST CKPT_INTERVAL=3 ABEND_AFTER=4)
check "first run stops with RC=12"            '[ "$rc" = 12 ]'
check "checkpoint is older than the abend"    'grep -q "^R20261231100000000[0-9]" "$OUT/tc06/intcalc.ckpt" && ! grep -q "^R202612311000000007" "$OUT/tc06/intcalc.ckpt"'
rc=$(job tc06 INTEREST CKPT_INTERVAL=3 RESTART=Y)
check "restart ends with RC=0"                '[ "$rc" = 0 ]'
job tc06 LIST >/dev/null
check "balances identical to uninterrupted run" 'same "$OUT/tc05/customer_list.dat" "$OUT/tc06/customer_list.dat"'
check "totals identical to uninterrupted run" \
  '[ "$(totals "$OUT/tc05/interest_report.txt")" = "$(totals "$OUT/tc06/interest_report.txt")" ]'
check "account posted after the checkpoint is not posted twice" \
  'grep -q "1000000007  POSTED BEFORE THE FAILURE" "$OUT/tc06/interest_report.txt"'

echo "TC07 re-running a completed month"
rc=$(job tc05 INTEREST RESTART=Y)
check "RESTART=Y after completion gives RC=4" '[ "$rc" = 4 ]'
rc=$(job tc05 INTEREST)
check "normal rerun ends with RC=0"           '[ "$rc" = 0 ]'
check "nothing posted, 7 skipped"             'grep -q "ALREADY POSTED (SKIPPED) *7" "$OUT/tc05/interest_report.txt"'
cp "$OUT/tc05/customer_list.dat" "$OUT/tc05/before_rerun.dat"
job tc05 LIST >/dev/null
check "balances unchanged (no double interest)" 'same "$OUT/tc05/before_rerun.dat" "$OUT/tc05/customer_list.dat"'

echo "TC08 invalid parameter"
rc=$(job tc05 INTEREST BATCH_DATE=20261332)
check "invalid BATCH_DATE gives RC=16"        '[ "$rc" = 16 ]'

echo
echo "RESULT: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
