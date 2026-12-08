      *================================================================*
      * CKPTREC - CHECKPOINT RECORD FOR INTCALC RESTART    LRECL = 90  *
      *================================================================*
       01  CK-RECORD.
           05  CK-STATUS           PIC X(01).
               88  CK-RUNNING                VALUE 'R'.
               88  CK-COMPLETE               VALUE 'C'.
           05  CK-BATCH-DATE       PIC 9(08).
           05  CK-LAST-KEY         PIC X(10).
           05  CK-READ             PIC 9(07).
           05  CK-POSTED           PIC 9(07).
           05  CK-SKIPPED          PIC 9(07).
           05  CK-NOT-ELIGIBLE     PIC 9(07).
           05  CK-TOTAL            PIC 9(11)V99 OCCURS 3 TIMES.
