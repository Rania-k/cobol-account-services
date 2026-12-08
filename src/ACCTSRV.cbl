       IDENTIFICATION DIVISION.
       PROGRAM-ID. ACCTSRV.
      *================================================================*
      * ACCTSRV - ACCOUNT SERVICE PROGRAM (CALLED SUBPROGRAM)          *
      *                                                                *
      * ALL ACCESS TO THE CUSTOMER INDEXED FILE GOES THROUGH HERE.     *
      * THE CALLER PASSES A COMMAREA (SEE COMMAREA.CPY); THIS PROGRAM  *
      * VALIDATES THE REQUEST, READS OR UPDATES THE FILE, WRITES AN    *
      * AUDIT RECORD FOR EVERY UPDATE REQUEST AND RETURNS A RESPONSE.  *
      * IT IS USED BY THE ONLINE SCREEN (ACCTSCR) AND THE BATCH        *
      * DRIVER (ACCTBAT), SO BOTH FOLLOW EXACTLY THE SAME RULES.       *
      *                                                                *
      * FILES : CUSTKSDS - CUSTOMER ACCOUNTS, INDEXED (VSAM KSDS LIKE) *
      *         AUDITLOG - AUDIT TRAIL (APPENDED)                      *
      * ENV   : BATCH_DATE - DATE WRITTEN ON AUDIT RECORDS (OPTIONAL)  *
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
           SELECT AUDIT-FILE ASSIGN TO AUDITLOG
                             ORGANIZATION IS LINE SEQUENTIAL
                             FILE STATUS  IS WS-FS-AUD.

       DATA DIVISION.
       FILE SECTION.
       FD  CUST-FILE.
           COPY CUSTREC.
       FD  AUDIT-FILE.
           COPY AUDREC.

       WORKING-STORAGE SECTION.
       01  WS-FS-CUST              PIC X(02).
       01  WS-FS-AUD               PIC X(02).
       01  WS-OPEN-SW              PIC X(01) VALUE 'N'.
           88  WS-FILES-OPEN                 VALUE 'Y'.
           88  WS-FILES-CLOSED               VALUE 'N'.
       01  WS-AUDIT-DATE           PIC X(08).
       01  WS-AUDIT-SEQ            PIC 9(06) VALUE ZERO.
       01  WS-MAX-RATE             PIC 9V9999 VALUE 0.2000.

       LINKAGE SECTION.
           COPY COMMAREA.

       PROCEDURE DIVISION USING CA-COMMAREA.
       0000-MAIN.
           MOVE '00'   TO CA-RESP
           MOVE SPACES TO CA-MSG
           IF CA-FUNCTION = 'TERM'
               PERFORM 9000-TERMINATE
               GOBACK
           END-IF
           IF WS-FILES-CLOSED
               PERFORM 1000-OPEN-FILES
               IF NOT CA-OK
                   GOBACK
               END-IF
           END-IF
           EVALUATE CA-FUNCTION
               WHEN 'INQR'  PERFORM 2000-INQUIRE
               WHEN 'ADDA'  PERFORM 3000-ADD
               WHEN 'UPDT'  PERFORM 4000-UPDATE
               WHEN 'CLOS'  PERFORM 5000-CLOSE-ACCOUNT
               WHEN 'BRWS'  PERFORM 6000-BROWSE-START
               WHEN 'BRWN'  PERFORM 6100-BROWSE-NEXT
               WHEN OTHER
                   MOVE '40' TO CA-RESP
                   MOVE 'UNKNOWN FUNCTION' TO CA-MSG
           END-EVALUATE
           IF CA-FUNCTION = 'ADDA' OR 'UPDT' OR 'CLOS'
               PERFORM 8000-WRITE-AUDIT
           END-IF
           GOBACK.

       1000-OPEN-FILES.
           ACCEPT WS-AUDIT-DATE FROM ENVIRONMENT 'BATCH_DATE'
           IF WS-AUDIT-DATE = SPACES
               MOVE FUNCTION CURRENT-DATE(1:8) TO WS-AUDIT-DATE
           END-IF
           OPEN I-O CUST-FILE
           IF WS-FS-CUST NOT = '00'
               MOVE '90' TO CA-RESP
               STRING 'CANNOT OPEN CUSTKSDS, STATUS ' WS-FS-CUST
                   DELIMITED BY SIZE INTO CA-MSG
           ELSE
               OPEN EXTEND AUDIT-FILE
               IF WS-FS-AUD NOT = '00'
                   OPEN OUTPUT AUDIT-FILE
               END-IF
               SET WS-FILES-OPEN TO TRUE
           END-IF.

      *----------------------------------------------------------------*
      * INQUIRE: RANDOM READ BY PRIMARY KEY                            *
      *----------------------------------------------------------------*
       2000-INQUIRE.
           MOVE CA-ACCT-NO TO CUS-ACCT-NO
           READ CUST-FILE KEY IS CUS-ACCT-NO
               INVALID KEY
                   MOVE '13' TO CA-RESP
                   MOVE 'ACCOUNT NOT FOUND' TO CA-MSG
               NOT INVALID KEY
                   MOVE CUS-RECORD TO CA-ACCOUNT
                   MOVE 'ACCOUNT FOUND' TO CA-MSG
           END-READ.

      *----------------------------------------------------------------*
      * ADD: VALIDATE EVERY FIELD, THEN WRITE. DUPLICATE KEY = RESP 22 *
      *----------------------------------------------------------------*
       3000-ADD.
           EVALUATE TRUE
               WHEN CA-ACCT-NO IS NOT NUMERIC
                   MOVE 'ACCOUNT NUMBER MUST BE 10 DIGITS' TO CA-MSG
               WHEN CA-NAME = SPACES
                   MOVE 'CUSTOMER NAME IS REQUIRED' TO CA-MSG
               WHEN NOT CA-TYPE-VALID
                   MOVE 'TYPE MUST BE S (SAVINGS) OR C (CURRENT)'
                     TO CA-MSG
               WHEN NOT CA-CURR-VALID
                   MOVE 'CURRENCY MUST BE EUR, USD OR VND' TO CA-MSG
               WHEN CA-BAL IS NOT NUMERIC
                   MOVE 'OPENING BALANCE NOT NUMERIC' TO CA-MSG
               WHEN CA-BAL < ZERO
                   MOVE 'OPENING BALANCE CANNOT BE NEGATIVE'
                     TO CA-MSG
               WHEN CA-RATE IS NOT NUMERIC
                   MOVE 'INTEREST RATE NOT NUMERIC' TO CA-MSG
               WHEN CA-RATE > WS-MAX-RATE
                   MOVE 'INTEREST RATE ABOVE 20 PERCENT' TO CA-MSG
           END-EVALUATE
           IF CA-MSG NOT = SPACES
               MOVE '40' TO CA-RESP
           ELSE
               MOVE CA-ACCOUNT TO CUS-RECORD
               SET CUS-ACTIVE  TO TRUE
               MOVE ZERO       TO CUS-LAST-INT-DATE CUS-LAST-INT-AMT
               WRITE CUS-RECORD
                   INVALID KEY
                       MOVE '22' TO CA-RESP
                       MOVE 'ACCOUNT ALREADY EXISTS' TO CA-MSG
                   NOT INVALID KEY
                       MOVE CUS-RECORD TO CA-ACCOUNT
                       MOVE 'ACCOUNT ADDED' TO CA-MSG
               END-WRITE
           END-IF.

      *----------------------------------------------------------------*
      * UPDATE: CHANGE NAME AND/OR RATE. A BLANK FIELD IS LEFT AS IS.  *
      *----------------------------------------------------------------*
       4000-UPDATE.
           PERFORM 7000-READ-FOR-UPDATE
           IF CA-OK
               IF CA-RATE IS NUMERIC AND CA-RATE > WS-MAX-RATE
                   MOVE '40' TO CA-RESP
                   MOVE 'INTEREST RATE ABOVE 20 PERCENT' TO CA-MSG
               END-IF
           END-IF
           IF CA-OK
               IF CA-NAME NOT = SPACES
                   MOVE CA-NAME TO CUS-NAME
               END-IF
               IF CA-RATE IS NUMERIC
                   MOVE CA-RATE TO CUS-RATE
               END-IF
               REWRITE CUS-RECORD
                   INVALID KEY
                       MOVE '90' TO CA-RESP
                       MOVE 'REWRITE FAILED' TO CA-MSG
                   NOT INVALID KEY
                       MOVE CUS-RECORD TO CA-ACCOUNT
                       MOVE 'ACCOUNT UPDATED' TO CA-MSG
               END-REWRITE
           END-IF.

      *----------------------------------------------------------------*
      * CLOSE: ONLY AN ACTIVE ACCOUNT WITH A ZERO BALANCE              *
      *----------------------------------------------------------------*
       5000-CLOSE-ACCOUNT.
           PERFORM 7000-READ-FOR-UPDATE
           IF CA-OK AND CUS-BAL NOT = ZERO
               MOVE '43' TO CA-RESP
               MOVE 'BALANCE MUST BE ZERO TO CLOSE' TO CA-MSG
           END-IF
           IF CA-OK
               SET CUS-CLOSED TO TRUE
               REWRITE CUS-RECORD
                   INVALID KEY
                       MOVE '90' TO CA-RESP
                       MOVE 'REWRITE FAILED' TO CA-MSG
                   NOT INVALID KEY
                       MOVE CUS-RECORD TO CA-ACCOUNT
                       MOVE 'ACCOUNT CLOSED' TO CA-MSG
               END-REWRITE
           END-IF.

      *----------------------------------------------------------------*
      * BROWSE BY ALTERNATE KEY (NAME): START, THEN READ NEXT          *
      *----------------------------------------------------------------*
       6000-BROWSE-START.
           MOVE CA-NAME TO CUS-NAME
           START CUST-FILE KEY IS NOT LESS THAN CUS-NAME
               INVALID KEY
                   MOVE '10' TO CA-RESP
                   MOVE 'NO ACCOUNT AT OR AFTER THIS NAME' TO CA-MSG
           END-START
           IF CA-OK
               PERFORM 6100-BROWSE-NEXT
           END-IF.

       6100-BROWSE-NEXT.
           READ CUST-FILE NEXT RECORD
               AT END
                   MOVE '10' TO CA-RESP
                   MOVE 'END OF BROWSE' TO CA-MSG
               NOT AT END
                   MOVE CUS-RECORD TO CA-ACCOUNT
                   MOVE 'NEXT ACCOUNT' TO CA-MSG
           END-READ.

       7000-READ-FOR-UPDATE.
           MOVE CA-ACCT-NO TO CUS-ACCT-NO
           READ CUST-FILE KEY IS CUS-ACCT-NO
               INVALID KEY
                   MOVE '13' TO CA-RESP
                   MOVE 'ACCOUNT NOT FOUND' TO CA-MSG
           END-READ
           IF CA-OK AND CUS-CLOSED
               MOVE '41' TO CA-RESP
               MOVE 'ACCOUNT IS CLOSED' TO CA-MSG
           END-IF.

       8000-WRITE-AUDIT.
      *    FD RECORDS IGNORE VALUE CLAUSES: CLEAR THE FILLERS FIRST
           MOVE SPACES TO AUD-RECORD
           ADD 1 TO WS-AUDIT-SEQ
           MOVE WS-AUDIT-DATE TO AUD-DATE
           MOVE WS-AUDIT-SEQ  TO AUD-SEQ
           MOVE CA-USER       TO AUD-USER
           MOVE CA-FUNCTION   TO AUD-FUNCTION
           MOVE CA-ACCT-NO    TO AUD-ACCT-NO
           MOVE CA-RESP       TO AUD-RESP
           MOVE CA-MSG        TO AUD-MSG
           WRITE AUD-RECORD.

       9000-TERMINATE.
           IF WS-FILES-OPEN
               CLOSE CUST-FILE AUDIT-FILE
               SET WS-FILES-CLOSED TO TRUE
           END-IF
           MOVE 'SESSION ENDED' TO CA-MSG.
