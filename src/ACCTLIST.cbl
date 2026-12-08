       IDENTIFICATION DIVISION.
       PROGRAM-ID. ACCTLIST.
      *================================================================*
      * ACCTLIST - UNLOAD THE CUSTOMER INDEXED FILE TO A TEXT FILE     *
      *                                                                *
      * USED TO INSPECT THE FILE AND BY THE TESTS (AN INDEXED FILE IS  *
      * BINARY, SO IT IS COMPARED THROUGH THIS UNLOAD).                *
      * ENV    : LIST_ORDER = KEY (DEFAULT) OR NAME (ALTERNATE KEY)    *
      * INPUT  : CUSTKSDS   OUTPUT : LISTOUT (90-BYTE RECORDS)         *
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
           SELECT LIST-OUT   ASSIGN TO LISTOUT
                             ORGANIZATION IS LINE SEQUENTIAL.
       DATA DIVISION.
       FILE SECTION.
       FD  CUST-FILE.
           COPY CUSTREC.
       FD  LIST-OUT.
       01  LIST-RECORD             PIC X(90).
       WORKING-STORAGE SECTION.
       01  WS-FS-CUST              PIC X(02).
       01  WS-ORDER                PIC X(04).
       01  WS-EOF-SW               PIC X(01) VALUE 'N'.
           88  WS-EOF                        VALUE 'Y'.
       01  WS-COUNT                PIC 9(07) VALUE ZERO.

       PROCEDURE DIVISION.
       0000-MAIN.
           ACCEPT WS-ORDER FROM ENVIRONMENT 'LIST_ORDER'
           OPEN INPUT CUST-FILE
           IF WS-FS-CUST NOT = '00'
               DISPLAY 'ACCTLIST  *** ABORT *** OPEN STATUS '
                       WS-FS-CUST
               MOVE 16 TO RETURN-CODE
               STOP RUN
           END-IF
           OPEN OUTPUT LIST-OUT
           IF WS-ORDER = 'NAME'
               MOVE LOW-VALUES TO CUS-NAME
               START CUST-FILE KEY IS NOT LESS THAN CUS-NAME
                   INVALID KEY SET WS-EOF TO TRUE
               END-START
           ELSE
               MOVE LOW-VALUES TO CUS-ACCT-NO
               START CUST-FILE KEY IS NOT LESS THAN CUS-ACCT-NO
                   INVALID KEY SET WS-EOF TO TRUE
               END-START
           END-IF
           PERFORM UNTIL WS-EOF
               READ CUST-FILE NEXT RECORD
                   AT END SET WS-EOF TO TRUE
                   NOT AT END
                       WRITE LIST-RECORD FROM CUS-RECORD
                       ADD 1 TO WS-COUNT
               END-READ
           END-PERFORM
           CLOSE CUST-FILE LIST-OUT
           DISPLAY 'ACCTLIST  RECORDS LISTED   : ' WS-COUNT
           STOP RUN.
