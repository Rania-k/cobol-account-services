# COBOL Account Services: indexed files, online + batch, checkpoint/restart

[![tests](https://github.com/Rania-k/cobol-account-services/actions/workflows/tests.yml/badge.svg)](https://github.com/Rania-k/cobol-account-services/actions/workflows/tests.yml)

A COBOL account-management system built around a **keyed (VSAM KSDS-style)
indexed file**: one service program holds all the business rules and is
called through a **COMMAREA** by both an **online 24×80 screen** and a
**batch driver**, every change is written to an **audit trail**, and a
**month-end interest job can be killed half-way and restarted from its
checkpoint** with the same result as an uninterrupted run.

This is a **learning project** I built with GnuCOBOL on Linux (no mainframe)
to practise the parts of COBOL work my first project
([cobol-bank-batch](https://github.com/Rania-k/cobol-bank-batch), sequential
batch) did not cover.

*Résumé en français [plus bas](#résumé-en-français).*

## Highlights

| Topic | Where |
|---|---|
| Indexed file with primary key and **alternate key with duplicates**; random `READ`, `WRITE`, `REWRITE`, `START`, `READ NEXT` | `src/ACCTSRV.cbl` |
| CICS-style split: presentation program + business-logic program called with a **COMMAREA** | `src/ACCTSCR.cbl`, `src/ACCTBAT.cbl`, `copybooks/COMMAREA.cpy` |
| Online maintenance screen (`SCREEN SECTION`) | `src/ACCTSCR.cbl` |
| Field validation with explicit response codes (00, 10, 13, 22, 40, 41, 43, 90) | `src/ACCTSRV.cbl` |
| Audit trail of every accepted **and refused** update | `copybooks/AUDREC.cpy` |
| **Checkpoint/restart** and idempotent posting (no double interest) | `src/INTCALC.cbl` |
| Illustrative z/OS JCL with IDCAMS `DEFINE CLUSTER` / `AIX` / `BLDINDEX` | `jcl/ACCTJOBS.jcl` |
| Design and implementation document, test plan | [docs/DESIGN.md](docs/DESIGN.md) |
| 32 automated checks, run by GitHub Actions on every push | `tests/run_tests.sh` |

## Run it

Needs GnuCOBOL 3.x built with indexed-file support (the Ubuntu/Debian
`gnucobol` package is).

```bash
make            # compile
make demo       # load the file, apply 22 maintenance requests, post interest
make screen     # online maintenance screen (type QUIT to leave)
make test       # 8 test cases, 32 checks
```

Restart demo:

```bash
./run_job.sh LOAD && ./run_job.sh MAINT
CKPT_INTERVAL=3 ABEND_AFTER=4 ./run_job.sh INTEREST   # stops with RC=12
RESTART=Y CKPT_INTERVAL=3     ./run_job.sh INTEREST   # resumes, RC=0
```

```
INTCALC   *** SIMULATED ABEND AFTER ACCOUNT 1000000007 ***
INTEREST INTCALC  RC=0012
INTCALC   *** RESTART AFTER ACCOUNT 1000000006 ***
INTCALC   INTEREST POSTED : 0000007
INTEREST INTCALC  RC=0000
```

Account 1000000007 was updated after the last checkpoint, just before the
failure. On restart it is recognised as already posted, so it is not posted
twice but its interest is still included in the totals. The tests prove the
final balances and totals are identical to a run that never failed.

### Maintenance responses (extract)

```
ADDA 1000000010 00 ACCOUNT ADDED                            NGO BAO CHAU         S USD        5,000.00  0.0300 A
ADDA 1000000010 22 ACCOUNT ALREADY EXISTS
ADDA 1000000011 40 CURRENCY MUST BE EUR, USD OR VND
UPDT 1000000004 41 ACCOUNT IS CLOSED
CLOS 1000000001 43 BALANCE MUST BE ZERO TO CLOSE
BRWS 1000000006 00 NEXT ACCOUNT                             PHAM MINH DUC        S USD            0.00  0.0350 C
```

Full expected outputs are in [tests/expected/](tests/expected/).

## Repository layout

```
src/         ACCTSRV service, ACCTSCR screen, ACCTBAT driver,
             ACCTLOAD, ACCTLIST, INTCALC
copybooks/   CUSTREC, COMMAREA, AUDREC, CKPTREC
data/        9 sample accounts, 22 maintenance requests
jcl/         illustrative z/OS JCL (not executed)
run_job.sh   JCL-style driver (DD names via DD_<name> variables)
tests/       regression tests and expected outputs
docs/        design and implementation document
```

---

## Résumé en français

**Services de gestion de comptes en COBOL** : projet d'apprentissage réalisé
avec GnuCOBOL, complémentaire de mon premier projet batch séquentiel.

* **Fichier indexé** (équivalent VSAM KSDS) avec clé primaire et **clé
  alternative avec doublons** : lecture directe, écriture, mise à jour,
  positionnement `START` et parcours séquentiel.
* **Programme de service** `ACCTSRV` appelé avec une **COMMAREA**, comme en
  CICS : le même code métier sert à l'**écran de saisie en ligne** (24×80) et
  au **traitement batch**.
* **Piste d'audit** de toutes les demandes de mise à jour, acceptées ou
  refusées, avec des codes retour explicites.
* **Calcul des intérêts de fin de mois avec points de reprise
  (checkpoint/restart)** : le traitement peut être interrompu puis relancé ;
  les tests prouvent que le résultat est identique à une exécution sans
  incident et qu'aucun intérêt n'est comptabilisé deux fois.
* **Document de conception** ([docs/DESIGN.md](docs/DESIGN.md), en anglais),
  exemple de JCL z/OS avec IDCAMS et **32 contrôles automatisés** exécutés par
  GitHub Actions.

## License

MIT, see [LICENSE](LICENSE).
