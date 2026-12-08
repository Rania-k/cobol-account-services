#!/usr/bin/env bash
# =====================================================================
# run_job.sh - JCL-style driver. Maps DD names to files through
# DD_<name> environment variables and reports each step's RC.
#
#   ./run_job.sh LOAD       ACCTLOAD : build the indexed file from data/
#   ./run_job.sh MAINT      ACCTBAT  : apply maintenance requests
#   ./run_job.sh INTEREST   INTCALC  : month-end interest (RESTART=Y to restart)
#   ./run_job.sh LIST       ACCTLIST : unload the indexed file to text
#   ./run_job.sh SCREEN     ACCTSCR  : online maintenance screen
#
# Overridable: WORK (default ./work), BATCH_DATE (default 20261231),
# SEQIN, CMDIN, CKPT_INTERVAL, RESTART, ABEND_AFTER, LIST_ORDER
# =====================================================================
set -u
ROOT="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$ROOT/work}"
export BATCH_DATE="${BATCH_DATE:-20261231}"
mkdir -p "$WORK"

export DD_CUSTKSDS="$WORK/customer.ksds"
export DD_AUDITLOG="$WORK/audit_trail.dat"
export DD_CKPTFILE="$WORK/intcalc.ckpt"

run() {  # run <step> <program>
  "$ROOT/bin/$2"; local rc=$?
  printf '%-8s %-8s RC=%04d\n' "$1" "$2" "$rc"
  exit "$rc"
}

case "${1:-}" in
  LOAD)     export DD_SEQIN="${SEQIN:-$ROOT/data/accounts_seq.dat}"
            rm -f "$DD_CUSTKSDS" "$DD_CUSTKSDS".* "$DD_AUDITLOG" "$DD_CKPTFILE"
            run LOAD ACCTLOAD ;;
  MAINT)    export DD_CMDIN="${CMDIN:-$ROOT/data/maintenance_requests.dat}"
            export DD_RESPOUT="$WORK/maintenance_responses.txt"
            run MAINT ACCTBAT ;;
  INTEREST) export DD_INTRPT="$WORK/interest_report.txt"
            run INTEREST INTCALC ;;
  LIST)     export DD_LISTOUT="$WORK/customer_list.dat"
            run LIST ACCTLIST ;;
  SCREEN)   "$ROOT/bin/ACCTSCR" ;;
  *)        echo "usage: $0 LOAD|MAINT|INTEREST|LIST|SCREEN"; exit 16 ;;
esac
