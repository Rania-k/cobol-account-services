# Design and implementation document: Account Services

| Item | Value |
|---|---|
| Programs | `ACCTSRV` (service), `ACCTSCR` (online screen), `ACCTBAT` (batch driver), `ACCTLOAD`, `ACCTLIST`, `INTCALC` |
| Copybooks | `CUSTREC`, `COMMAREA`, `AUDREC`, `CKPTREC` |
| Files | customer indexed file (VSAM KSDS style), audit trail, checkpoint, reports |
| Compiler | GnuCOBOL 3.x with an indexed-file handler (BDB) |
| Status | Learning / portfolio project, not production code |

## 1. Purpose

A small bank keeps one record per customer account in an **indexed file**.
The system must let clerks look up and maintain accounts online, apply the
same rules in batch, keep an audit trail of every change, and post interest
at month end in a job that can be **restarted safely after a failure**.

The project complements a first, purely sequential batch project
([cobol-bank-batch](https://github.com/Rania-k/cobol-bank-batch)) with the
other half of typical COBOL work: keyed random access, a service program
shared by online and batch, and restart/recovery.

## 2. Architecture

```
  ACCTSCR (online screen)     ACCTBAT (batch requests)
            │                          │
            └──── CALL 'ACCTSRV' USING CA-COMMAREA ────┐
                                                       ▼
                                        ACCTSRV  (all business rules)
                                          │                 │
                                customer.ksds (I-O)   audit_trail.dat
                                          ▲
  ACCTLOAD (initial load) ────────────────┤
  ACCTLIST (unload / listing) ────────────┤
  INTCALC  (month-end interest) ──────────┘──► intcalc.ckpt, interest_report.txt
```

**Why a service program.** `ACCTSCR` and `ACCTBAT` contain no business
rules: both fill a COMMAREA and call `ACCTSRV`. This is how CICS
applications are usually split (presentation program + business logic
program linked with a COMMAREA), and it means the rules are written and
tested once. The automated tests drive `ACCTSRV` through `ACCTBAT`, so the
online screen gets the same tested behaviour.

## 3. Files and record layouts

### CUSTREC: customer account (indexed, LRECL 90)

| Pos | Len | Field | Picture | Notes |
|---|---|---|---|---|
| 1 | 10 | CUS-ACCT-NO | X(10) | **primary key**, numeric |
| 11 | 30 | CUS-NAME | X(30) | **alternate key, duplicates allowed** |
| 41 | 1 | CUS-TYPE | X | `S` savings, `C` current |
| 42 | 3 | CUS-CURR | X(3) | `EUR`, `USD`, `VND` |
| 45 | 14 | CUS-BAL | S9(11)V99 SIGN LEADING SEPARATE | |
| 59 | 5 | CUS-RATE | 9V9999 | annual rate, max 0.2000 |
| 64 | 1 | CUS-STATUS | X | `A` active, `C` closed |
| 65 | 8 | CUS-LAST-INT-DATE | 9(8) | date of last interest posting |
| 73 | 11 | CUS-LAST-INT-AMT | 9(9)V99 | amount of last interest posting |
| 84 | 7 | filler | | |

The last two fields exist for restartability (section 6).

### COMMAREA: service interface

Function (4), user id (8), response code (2), message (40), then the full
account record. Response codes:

| Code | Meaning |
|---|---|
| 00 | OK |
| 10 | End of browse |
| 13 | Account not found |
| 22 | Account already exists (duplicate key) |
| 40 | Invalid input (message says which field) |
| 41 | Account is closed |
| 43 | Balance must be zero to close |
| 90 | File error (caller stops) |

### AUDREC: audit trail (LRECL 84)

Date, sequence number, user, function, account, response code and message
for **every update request, accepted or refused** (ADDA, UPDT, CLOS).
Inquiries and browses are read-only and are not audited.

### CKPTREC: checkpoint

Status (`R` running / `C` complete), batch date, last key processed,
counters, and interest totals per currency.

## 4. Service functions (ACCTSRV)

| Function | Access | Rules |
|---|---|---|
| `INQR` | random `READ` on primary key | 13 if not found |
| `ADDA` | `WRITE` | account numeric; name required; type S/C; currency EUR/USD/VND; balance numeric and not negative; rate numeric and ≤ 20%; duplicate key → 22 |
| `UPDT` | `READ` + `REWRITE` | change name and/or rate; a blank field is left unchanged; closed account → 41 |
| `CLOS` | `READ` + `REWRITE` | only an active account with a zero balance |
| `BRWS` | `START` on the alternate key (name) + `READ NEXT` | first account at or after the given name |
| `BRWN` | `READ NEXT` | next account in name order; 10 at end |
| `TERM` | `CLOSE` | end of session |

Files are opened on the first call and stay open until `TERM`, like a
long-running online region.

## 5. Online screen (ACCTSCR)

A 24×80 `SCREEN SECTION` map: function field, account fields, current
balance and status, and a response line. The operator types a function
(`INQR`, `ADDA`, `UPDT`, `CLOS`, `BRWS`, `BRWN`) and presses Enter; `QUIT`
ends the session. Start it with `make screen`.

## 6. Month-end interest with checkpoint/restart (INTCALC)

For every **active savings** account with a **positive** balance:

`interest = balance × annual rate / 12`, rounded to the cent, added to the
balance. Other accounts are counted as "not eligible".

### Restart design

A long batch job that updates a file in place must survive a failure
half-way. Three mechanisms work together:

1. **Checkpoint.** Every `CKPT_INTERVAL` records the program writes the last
   key processed and all running totals to the checkpoint file.
2. **Reposition.** With `RESTART=Y` it reloads the checkpoint, checks it is
   for the same batch date and not already complete, and continues with
   `START KEY > last key`.
3. **Idempotent posting.** Each account stores the date and amount of its
   last posting. An account already posted for this batch date is never
   posted again. This matters because accounts updated **after** the last
   checkpoint and **before** the failure are already changed on file (an
   indexed file has no rollback). On restart, such an account's stored
   amount is added back into the totals, so the final report equals an
   uninterrupted run. On a normal rerun of a completed month the accounts
   are only counted as "already posted".

Test hook: `ABEND_AFTER=n` stops the job with RC 12 after `n` postings,
to prove the design.

### Return codes

| RC | Meaning |
|---|---|
| 0 | Completed |
| 4 | `RESTART=Y` but the last run already completed |
| 12 | Simulated abend (test only) |
| 16 | Bad parameter, missing checkpoint, or file error |

## 7. Test plan

`make test` runs 8 cases, 32 checks, each in its own work directory:

| Case | What is proved |
|---|---|
| TC01 | Load builds the indexed file; unloading it gives back the input |
| TC02 | Duplicate and out-of-sequence keys are rejected (status 22/21), RC 4 |
| TC03 | 22 maintenance requests: responses, audit trail and resulting file match expected outputs; every response code is produced; reads are not audited |
| TC04 | Unload by alternate key is in name order; browse from "P" returns the right 3 accounts then end of browse |
| TC05 | Interest report and new balances match expected (hand-checked, e.g. 7,450.75 × 3.25% / 12 = 20.18) |
| TC06 | Abend after 4 postings (RC 12), restart (RC 0): balances **and** totals identical to TC05; the account posted after the checkpoint is not posted twice |
| TC07 | Rerun of a completed month: `RESTART=Y` gives RC 4; a normal rerun posts nothing and leaves balances unchanged |
| TC08 | Invalid batch date gives RC 16 |

The online screen is checked by hand (it needs a terminal).

## 8. Implementation notes

* **FD records ignore `VALUE`.** The audit record has `FILLER VALUE SPACE`
  separators, but in the FILE SECTION `VALUE` clauses are not applied, so
  the record is cleared with `MOVE SPACES` before the fields are filled. I
  learned this the hard way in the first project, where uninitialised
  filler bytes broke a later step on a newer compiler.
* **Indexed files are binary**, so tests never compare them directly: they
  unload with `ACCTLIST` and compare text.
* **Money is never added across currencies**: totals are kept per currency.

## 9. Limitations and next steps

* No record locking between concurrent online users (single-user demo).
* No real CICS/BMS or VSAM: `SCREEN SECTION` and BDB-backed indexed files
  stand in for them; the JCL with IDCAMS is illustrative.
* Next steps: embedded SQL (DB2-style) version of the service, deposits and
  withdrawals through the service with an overdraft rule.
