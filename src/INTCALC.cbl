       IDENTIFICATION DIVISION.
       PROGRAM-ID. INTCALC.
      *================================================================*
      * INTCALC - MONTH-END INTEREST POSTING WITH CHECKPOINT/RESTART   *
      *                                                                *
      * READS THE CUSTOMER INDEXED FILE IN KEY ORDER. FOR EVERY ACTIVE *
      * SAVINGS ACCOUNT WITH A POSITIVE BALANCE IT POSTS ONE MONTH OF  *
      * INTEREST:  INTEREST = BALANCE * ANNUAL RATE / 12  (ROUNDED).   *
      *                                                                *
      * RESTARTABILITY                                                 *
      * - EVERY CKPT_INTERVAL RECORDS THE LAST KEY AND RUNNING TOTALS  *
      *   ARE SAVED TO THE CHECKPOINT FILE.                            *
      * - RESTART=Y READS THE CHECKPOINT, RESTORES THE TOTALS AND      *
      *   REPOSITIONS WITH START KEY > LAST KEY.                       *
      * - EACH ACCOUNT KEEPS THE DATE AND AMOUNT OF ITS LAST POSTING,  *
      *   SO AN ACCOUNT ALREADY POSTED FOR THIS DATE IS NEVER POSTED   *
      *   TWICE. ON RESTART ITS AMOUNT IS ADDED BACK INTO THE TOTALS   *
      *   (IT WAS POSTED AFTER THE LAST CHECKPOINT, BEFORE THE ABEND). *
      *                                                                *
      * ENV    : BATCH_DATE (YYYYMMDD, REQUIRED), RESTART (Y/N),       *
      *          CKPT_INTERVAL (DEFAULT 3),                            *
      *          ABEND_AFTER (TEST ONLY: STOP AFTER N POSTINGS)        *
      * FILES  : CUSTKSDS (I-O), CKPTFILE, INTRPT (REPORT)             *
      * RC     : 0 = OK, 4 = NOTHING TO RESTART, 12 = SIMULATED ABEND, *
      *          16 = PARAMETER OR FILE ERROR                          *
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CUST-FILE  ASSIGN TO CUSTKSDS
                             ORGANIZATION IS INDEXED
                             ACCESS MODE  IS DYNAMIC
                             RECORD KEY   IS CUS-ACCT-NO
                             ALTERNATE RECORD KEY IS CUS-NAME
                                 WITH DUPLICATES
                             FILE STATUS  IS WS-FS-CUST.
           SELECT CKPT-FILE  ASSIGN TO CKPTFILE
                             ORGANIZATION IS LINE SEQUENTIAL
                             FILE STATUS  IS WS-FS-CKPT.
           SELECT RPT-FILE   ASSIGN TO INTRPT
                             ORGANIZATION IS LINE SEQUENTIAL
                             FILE STATUS  IS WS-FS-RPT.
       DATA DIVISION.
       FILE SECTION.
       FD  CUST-FILE.
           COPY CUSTREC.
       FD  CKPT-FILE.
           COPY CKPTREC.
       FD  RPT-FILE.
       01  RPT-LINE                PIC X(80).

       WORKING-STORAGE SECTION.
       01  WS-FS-CUST              PIC X(02).
       01  WS-FS-CKPT              PIC X(02).
       01  WS-FS-RPT               PIC X(02).
       01  WS-EOF-SW               PIC X(01) VALUE 'N'.
           88  WS-EOF                        VALUE 'Y'.
       01  WS-PARMS.
           05  WS-BATCH-DATE-X     PIC X(08).
           05  WS-BATCH-DATE       REDEFINES WS-BATCH-DATE-X
                                   PIC 9(08).
           05  WS-RESTART          PIC X(01).
               88  WS-IS-RESTART             VALUE 'Y'.
           05  WS-ENV-NUM          PIC X(05).
           05  WS-CKPT-INTERVAL    PIC 9(05) VALUE 3.
           05  WS-ABEND-AFTER      PIC 9(05) VALUE ZERO.
       01  WS-RUN-POSTED           PIC 9(07) VALUE ZERO.
       01  WS-SINCE-CKPT           PIC 9(05) VALUE ZERO.
       01  WS-INTEREST             PIC 9(09)V99.
       01  WS-CX                   PIC 9(01).
       01  WS-CURR-CODES           PIC X(09) VALUE 'EURUSDVND'.
       01  WS-CURR-TAB             REDEFINES WS-CURR-CODES.
           05  WS-CURR-CODE        PIC X(03) OCCURS 3 TIMES.
      *    RUNNING TOTALS ARE KEPT IN THE CHECKPOINT LAYOUT ITSELF
           COPY CKPTREC REPLACING LEADING ==CK-== BY ==WT-==.

       01  DTL-LINE.
           05  FILLER              PIC X(02) VALUE SPACES.
           05  DTL-ACCT            PIC X(10).
           05  FILLER              PIC X(02) VALUE SPACES.
           05  DTL-CURR            PIC X(03).
           05  DTL-OLD-BAL         PIC ZZ,ZZZ,ZZZ,ZZ9.99.
           05  FILLER              PIC X(02) VALUE SPACES.
           05  DTL-RATE            PIC 9.9999.
           05  DTL-INTEREST        PIC Z,ZZZ,ZZZ,ZZ9.99.
           05  DTL-NEW-BAL         PIC ZZ,ZZZ,ZZZ,ZZ9.99.
       01  TOT-LINE.
           05  FILLER              PIC X(02) VALUE SPACES.
           05  TOT-LABEL           PIC X(34).
           05  TOT-VALUE           PIC ZZ,ZZZ,ZZZ,ZZ9.99.
       01  CNT-LINE.
           05  FILLER              PIC X(02) VALUE SPACES.
           05  CNT-LABEL           PIC X(34).
           05  CNT-VALUE           PIC Z,ZZZ,ZZ9.
       01  MSG-LINE                PIC X(80).

       PROCEDURE DIVISION.
       0000-MAIN.
           PERFORM 1000-INITIALISE
           PERFORM 2000-PROCESS UNTIL WS-EOF
           PERFORM 9000-TERMINATE
           STOP RUN.

       1000-INITIALISE.
           ACCEPT WS-BATCH-DATE-X FROM ENVIRONMENT 'BATCH_DATE'
           IF WS-BATCH-DATE-X IS NOT NUMERIC
              OR FUNCTION TEST-DATE-YYYYMMDD(WS-BATCH-DATE) NOT = 0
               MOVE 'BATCH_DATE MISSING OR INVALID' TO MSG-LINE
               PERFORM 9900-ABORT
           END-IF
           ACCEPT WS-RESTART FROM ENVIRONMENT 'RESTART'
           MOVE SPACES TO WS-ENV-NUM
           ACCEPT WS-ENV-NUM FROM ENVIRONMENT 'CKPT_INTERVAL'
           IF WS-ENV-NUM NOT = SPACES
               COMPUTE WS-CKPT-INTERVAL = FUNCTION NUMVAL(WS-ENV-NUM)
           END-IF
           IF WS-CKPT-INTERVAL = ZERO
               MOVE 1 TO WS-CKPT-INTERVAL
           END-IF
           MOVE SPACES TO WS-ENV-NUM
           ACCEPT WS-ENV-NUM FROM ENVIRONMENT 'ABEND_AFTER'
           IF WS-ENV-NUM NOT = SPACES
               COMPUTE WS-ABEND-AFTER = FUNCTION NUMVAL(WS-ENV-NUM)
           END-IF

           INITIALIZE WT-RECORD
           MOVE LOW-VALUES TO WT-LAST-KEY
           IF WS-IS-RESTART
               PERFORM 1100-LOAD-CHECKPOINT
           END-IF

           OPEN I-O CUST-FILE
           IF WS-FS-CUST NOT = '00'
               STRING 'CANNOT OPEN CUSTKSDS, STATUS ' WS-FS-CUST
                   DELIMITED BY SIZE INTO MSG-LINE
               PERFORM 9900-ABORT
           END-IF
           IF WS-IS-RESTART
               OPEN EXTEND RPT-FILE
               STRING '*** RESTART AFTER ACCOUNT ' WT-LAST-KEY
                      ' ***' DELIMITED BY SIZE INTO MSG-LINE
               WRITE RPT-LINE FROM MSG-LINE
               DISPLAY 'INTCALC   ' FUNCTION TRIM(MSG-LINE)
               MOVE WT-LAST-KEY TO CUS-ACCT-NO
               START CUST-FILE KEY IS GREATER THAN CUS-ACCT-NO
                   INVALID KEY SET WS-EOF TO TRUE
               END-START
           ELSE
               OPEN OUTPUT RPT-FILE
               PERFORM 1200-REPORT-HEADER
               MOVE LOW-VALUES TO CUS-ACCT-NO
               START CUST-FILE KEY IS NOT LESS THAN CUS-ACCT-NO
                   INVALID KEY SET WS-EOF TO TRUE
               END-START
           END-IF
           MOVE WS-BATCH-DATE TO WT-BATCH-DATE
           SET WT-RUNNING TO TRUE.

       1100-LOAD-CHECKPOINT.
           OPEN INPUT CKPT-FILE
           IF WS-FS-CKPT NOT = '00'
               MOVE 'RESTART=Y BUT NO CHECKPOINT FILE' TO MSG-LINE
               PERFORM 9900-ABORT
           END-IF
           READ CKPT-FILE
               AT END
                   MOVE 'CHECKPOINT FILE IS EMPTY' TO MSG-LINE
                   PERFORM 9900-ABORT
           END-READ
           CLOSE CKPT-FILE
           IF CK-BATCH-DATE NOT = WS-BATCH-DATE
               MOVE 'CHECKPOINT IS FOR ANOTHER BATCH DATE' TO MSG-LINE
               PERFORM 9900-ABORT
           END-IF
           IF CK-COMPLETE
               DISPLAY 'INTCALC   LAST RUN COMPLETED - NOTHING TO DO'
               MOVE 4 TO RETURN-CODE
               STOP RUN
           END-IF
           MOVE CK-RECORD TO WT-RECORD.

       1200-REPORT-HEADER.
           STRING 'MONTH-END INTEREST POSTING          BATCH DATE: '
                  WS-BATCH-DATE-X DELIMITED BY SIZE INTO MSG-LINE
           WRITE RPT-LINE FROM MSG-LINE
           MOVE '  ACCOUNT     CUR       OLD BALANCE    RATE'
             TO MSG-LINE
           MOVE '      INTEREST       NEW BALANCE' TO MSG-LINE(45:)
           WRITE RPT-LINE FROM MSG-LINE
           MOVE ALL '-' TO MSG-LINE
           WRITE RPT-LINE FROM MSG-LINE.

       2000-PROCESS.
           READ CUST-FILE NEXT RECORD
               AT END
                   SET WS-EOF TO TRUE
               NOT AT END
                   ADD 1 TO WT-READ
                   PERFORM 2100-EVALUATE-ACCOUNT
                   MOVE CUS-ACCT-NO TO WT-LAST-KEY
                   ADD 1 TO WS-SINCE-CKPT
                   IF WS-SINCE-CKPT >= WS-CKPT-INTERVAL
                       PERFORM 3000-WRITE-CHECKPOINT
                   END-IF
           END-READ.

       2100-EVALUATE-ACCOUNT.
           PERFORM 2400-FIND-CURRENCY
           EVALUATE TRUE
               WHEN CUS-CLOSED OR NOT CUS-SAVINGS OR CUS-BAL <= ZERO
                   ADD 1 TO WT-NOT-ELIGIBLE
               WHEN CUS-LAST-INT-DATE = WS-BATCH-DATE
                   PERFORM 2300-ALREADY-POSTED
               WHEN OTHER
                   PERFORM 2200-POST-INTEREST
           END-EVALUATE.

       2200-POST-INTEREST.
           MOVE CUS-BAL TO DTL-OLD-BAL
           COMPUTE WS-INTEREST ROUNDED = CUS-BAL * CUS-RATE / 12
           ADD WS-INTEREST TO CUS-BAL
           MOVE WS-BATCH-DATE TO CUS-LAST-INT-DATE
           MOVE WS-INTEREST   TO CUS-LAST-INT-AMT
           REWRITE CUS-RECORD
               INVALID KEY
                   STRING 'REWRITE FAILED FOR ' CUS-ACCT-NO
                       DELIMITED BY SIZE INTO MSG-LINE
                   PERFORM 9900-ABORT
           END-REWRITE
           ADD 1 TO WT-POSTED WS-RUN-POSTED
           ADD WS-INTEREST TO WT-TOTAL(WS-CX)
           MOVE CUS-ACCT-NO TO DTL-ACCT
           MOVE CUS-CURR    TO DTL-CURR
           MOVE CUS-RATE    TO DTL-RATE
           MOVE WS-INTEREST TO DTL-INTEREST
           MOVE CUS-BAL     TO DTL-NEW-BAL
           WRITE RPT-LINE FROM DTL-LINE
           IF WS-ABEND-AFTER > ZERO
              AND WS-RUN-POSTED = WS-ABEND-AFTER
               PERFORM 9800-SIMULATED-ABEND
           END-IF.

      *----------------------------------------------------------------*
      * ALREADY POSTED FOR THIS DATE. ON A RESTART THIS IS AN ACCOUNT  *
      * POSTED AFTER THE LAST CHECKPOINT: ITS AMOUNT IS ADDED BACK SO  *
      * THE TOTALS MATCH AN UNINTERRUPTED RUN. ON A NORMAL RERUN IT IS *
      * ONLY COUNTED AS SKIPPED (NO DOUBLE POSTING).                   *
      *----------------------------------------------------------------*
       2300-ALREADY-POSTED.
           IF WS-IS-RESTART
               ADD 1 TO WT-POSTED
               ADD CUS-LAST-INT-AMT TO WT-TOTAL(WS-CX)
               STRING '  ' CUS-ACCT-NO '  POSTED BEFORE THE FAILURE,'
                      ' INCLUDED IN TOTALS' DELIMITED BY SIZE
                      INTO MSG-LINE
               WRITE RPT-LINE FROM MSG-LINE
           ELSE
               ADD 1 TO WT-SKIPPED
           END-IF.

       2400-FIND-CURRENCY.
           PERFORM VARYING WS-CX FROM 1 BY 1
                   UNTIL WS-CX > 3
                      OR WS-CURR-CODE(WS-CX) = CUS-CURR
               CONTINUE
           END-PERFORM
           IF WS-CX > 3
               STRING 'UNKNOWN CURRENCY ON ACCOUNT ' CUS-ACCT-NO
                   DELIMITED BY SIZE INTO MSG-LINE
               PERFORM 9900-ABORT
           END-IF.

       3000-WRITE-CHECKPOINT.
           OPEN OUTPUT CKPT-FILE
           WRITE CK-RECORD FROM WT-RECORD
           CLOSE CKPT-FILE
           IF WS-FS-CKPT NOT = '00'
               MOVE 'CHECKPOINT WRITE FAILED' TO MSG-LINE
               PERFORM 9900-ABORT
           END-IF
           MOVE ZERO TO WS-SINCE-CKPT.

       9000-TERMINATE.
           SET WT-COMPLETE TO TRUE
           PERFORM 3000-WRITE-CHECKPOINT
           MOVE ALL '-' TO MSG-LINE
           WRITE RPT-LINE FROM MSG-LINE
           MOVE 'ACCOUNTS READ'           TO CNT-LABEL
           MOVE WT-READ                   TO CNT-VALUE
           WRITE RPT-LINE FROM CNT-LINE
           MOVE 'INTEREST POSTED'         TO CNT-LABEL
           MOVE WT-POSTED                 TO CNT-VALUE
           WRITE RPT-LINE FROM CNT-LINE
           MOVE 'ALREADY POSTED (SKIPPED)' TO CNT-LABEL
           MOVE WT-SKIPPED                TO CNT-VALUE
           WRITE RPT-LINE FROM CNT-LINE
           MOVE 'NOT ELIGIBLE'            TO CNT-LABEL
           MOVE WT-NOT-ELIGIBLE           TO CNT-VALUE
           WRITE RPT-LINE FROM CNT-LINE
           PERFORM VARYING WS-CX FROM 1 BY 1 UNTIL WS-CX > 3
               MOVE SPACES TO TOT-LABEL
               STRING 'TOTAL INTEREST ' WS-CURR-CODE(WS-CX)
                   DELIMITED BY SIZE INTO TOT-LABEL
               MOVE WT-TOTAL(WS-CX) TO TOT-VALUE
               WRITE RPT-LINE FROM TOT-LINE
           END-PERFORM
           CLOSE CUST-FILE RPT-FILE
           DISPLAY 'INTCALC   ACCOUNTS READ   : ' WT-READ
           DISPLAY 'INTCALC   INTEREST POSTED : ' WT-POSTED
           DISPLAY 'INTCALC   SKIPPED         : ' WT-SKIPPED
           MOVE 0 TO RETURN-CODE.

      *----------------------------------------------------------------*
      * TEST HOOK: STOP AS IF THE JOB HAD FAILED. FILES ARE CLOSED SO  *
      * THE INDEXED FILE STAYS USABLE; THE CHECKPOINT IS NOT UPDATED,  *
      * SO THE LAST POSTINGS ARE NEWER THAN THE LAST CHECKPOINT.       *
      *----------------------------------------------------------------*
       9800-SIMULATED-ABEND.
           CLOSE CUST-FILE RPT-FILE
           DISPLAY 'INTCALC   *** SIMULATED ABEND AFTER ACCOUNT '
                   CUS-ACCT-NO ' ***'
           MOVE 12 TO RETURN-CODE
           STOP RUN.

       9900-ABORT.
           DISPLAY 'INTCALC   *** ABORT *** ' FUNCTION TRIM(MSG-LINE)
           MOVE 16 TO RETURN-CODE
           STOP RUN.
