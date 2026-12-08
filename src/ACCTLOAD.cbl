       IDENTIFICATION DIVISION.
       PROGRAM-ID. ACCTLOAD.
      *================================================================*
      * ACCTLOAD - INITIAL LOAD OF THE CUSTOMER INDEXED FILE           *
      *                                                                *
      * LIKE AN IDCAMS REPRO INTO AN EMPTY KSDS: READS A SEQUENTIAL    *
      * FILE SORTED BY ACCOUNT NUMBER AND WRITES THE INDEXED FILE.     *
      * INPUT  : SEQIN    - 90-BYTE CUSTREC RECORDS, ASCENDING KEY     *
      * OUTPUT : CUSTKSDS - CUSTOMER INDEXED FILE (CREATED)            *
      * RC     : 0 = ALL LOADED, 4 = RECORDS REJECTED, 16 = FILE ERROR *
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT SEQ-IN     ASSIGN TO SEQIN
                             ORGANIZATION IS LINE SEQUENTIAL
                             FILE STATUS  IS WS-FS-IN.
           SELECT CUST-FILE  ASSIGN TO CUSTKSDS
                             ORGANIZATION IS INDEXED
                             ACCESS MODE  IS SEQUENTIAL
                             RECORD KEY   IS CUS-ACCT-NO
                             ALTERNATE RECORD KEY IS CUS-NAME
                                 WITH DUPLICATES
                             FILE STATUS  IS WS-FS-CUST.
       DATA DIVISION.
       FILE SECTION.
       FD  SEQ-IN.
       01  SEQ-RECORD              PIC X(90).
       FD  CUST-FILE.
           COPY CUSTREC.
       WORKING-STORAGE SECTION.
       01  WS-FS-IN                PIC X(02).
       01  WS-FS-CUST              PIC X(02).
       01  WS-EOF-SW               PIC X(01) VALUE 'N'.
           88  WS-EOF                        VALUE 'Y'.
       01  WS-READ                 PIC 9(07) VALUE ZERO.
       01  WS-LOADED               PIC 9(07) VALUE ZERO.
       01  WS-REJECTED             PIC 9(07) VALUE ZERO.

       PROCEDURE DIVISION.
       0000-MAIN.
           OPEN INPUT SEQ-IN
           OPEN OUTPUT CUST-FILE
           IF WS-FS-IN NOT = '00' OR WS-FS-CUST NOT = '00'
               DISPLAY 'ACCTLOAD  *** ABORT *** OPEN FAILED, STATUS '
                       WS-FS-IN '/' WS-FS-CUST
               MOVE 16 TO RETURN-CODE
               STOP RUN
           END-IF
           PERFORM UNTIL WS-EOF
               READ SEQ-IN
                   AT END
                       SET WS-EOF TO TRUE
                   NOT AT END
                       ADD 1 TO WS-READ
                       PERFORM 1000-LOAD-RECORD
               END-READ
           END-PERFORM
           CLOSE SEQ-IN CUST-FILE
           DISPLAY 'ACCTLOAD  RECORDS READ     : ' WS-READ
           DISPLAY 'ACCTLOAD  RECORDS LOADED   : ' WS-LOADED
           DISPLAY 'ACCTLOAD  RECORDS REJECTED : ' WS-REJECTED
           IF WS-REJECTED > ZERO
               MOVE 4 TO RETURN-CODE
           END-IF
           STOP RUN.

      *    STATUS 21 = KEY OUT OF SEQUENCE, 22 = DUPLICATE KEY
       1000-LOAD-RECORD.
           MOVE SEQ-RECORD TO CUS-RECORD
           WRITE CUS-RECORD
               INVALID KEY
                   ADD 1 TO WS-REJECTED
                   DISPLAY 'ACCTLOAD  REJECTED ' CUS-ACCT-NO
                           ' FILE STATUS ' WS-FS-CUST
               NOT INVALID KEY
                   ADD 1 TO WS-LOADED
           END-WRITE.
