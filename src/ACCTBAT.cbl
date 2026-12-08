       IDENTIFICATION DIVISION.
       PROGRAM-ID. ACCTBAT.
      *================================================================*
      * ACCTBAT - BATCH DRIVER FOR THE ACCOUNT SERVICE                 *
      *                                                                *
      * READS MAINTENANCE REQUESTS FROM A FILE, PASSES EACH ONE TO     *
      * ACCTSRV IN THE COMMAREA AND PRINTS THE RESPONSE. IT RUNS THE   *
      * SAME BUSINESS LOGIC AS THE ONLINE SCREEN, SO THE TESTS CAN     *
      * EXERCISE EVERY FUNCTION WITHOUT A TERMINAL.                    *
      *                                                                *
      * INPUT  : CMDIN   - REQUESTS: FUNCTION(4) USER(8) ACCOUNT DATA  *
      *                    (FIRST 63 BYTES OF CUSTREC LAYOUT)          *
      * OUTPUT : RESPOUT - ONE RESPONSE LINE PER REQUEST               *
      * RC     : 0 = ALL OK, 4 = SOME REQUESTS REFUSED, 16 = ERROR     *
      *================================================================*
       ENVIRONMENT DIVISION.
       INPUT-OUTPUT SECTION.
       FILE-CONTROL.
           SELECT CMD-IN    ASSIGN TO CMDIN
                            ORGANIZATION IS LINE SEQUENTIAL
                            FILE STATUS  IS WS-FS-IN.
           SELECT RESP-OUT  ASSIGN TO RESPOUT
                            ORGANIZATION IS LINE SEQUENTIAL.
       DATA DIVISION.
       FILE SECTION.
       FD  CMD-IN.
       01  CMD-RECORD.
           05  CMD-FUNCTION        PIC X(04).
           05  CMD-USER            PIC X(08).
           05  CMD-DATA            PIC X(63).
       FD  RESP-OUT.
       01  RESP-RECORD             PIC X(120).

       WORKING-STORAGE SECTION.
       01  WS-FS-IN                PIC X(02).
       01  WS-EOF-SW               PIC X(01) VALUE 'N'.
           88  WS-EOF                        VALUE 'Y'.
       01  WS-COUNTS.
           05  WS-REQUESTS         PIC 9(05) VALUE ZERO.
           05  WS-REFUSED          PIC 9(05) VALUE ZERO.
           COPY COMMAREA.
       01  RL-LINE.
           05  RL-FUNCTION         PIC X(04).
           05  FILLER              PIC X(01) VALUE SPACE.
           05  RL-ACCT             PIC X(10).
           05  FILLER              PIC X(01) VALUE SPACE.
           05  RL-RESP             PIC X(02).
           05  FILLER              PIC X(01) VALUE SPACE.
           05  RL-MSG              PIC X(40).
           05  RL-DETAIL.
               10  FILLER          PIC X(01) VALUE SPACE.
               10  RL-NAME         PIC X(20).
               10  FILLER          PIC X(01) VALUE SPACE.
               10  RL-TYPE         PIC X(01).
               10  FILLER          PIC X(01) VALUE SPACE.
               10  RL-CURR         PIC X(03).
               10  RL-BAL          PIC Z,ZZZ,ZZZ,ZZ9.99-.
               10  FILLER          PIC X(01) VALUE SPACE.
               10  RL-RATE         PIC 9.9999.
               10  FILLER          PIC X(01) VALUE SPACE.
               10  RL-STATUS       PIC X(01).

       PROCEDURE DIVISION.
       0000-MAIN.
           OPEN INPUT CMD-IN
           IF WS-FS-IN NOT = '00'
               DISPLAY 'ACCTBAT   *** ABORT *** CANNOT OPEN CMDIN'
               MOVE 16 TO RETURN-CODE
               STOP RUN
           END-IF
           OPEN OUTPUT RESP-OUT
           PERFORM UNTIL WS-EOF
               READ CMD-IN
                   AT END SET WS-EOF TO TRUE
                   NOT AT END PERFORM 1000-PROCESS-REQUEST
               END-READ
           END-PERFORM
           MOVE 'TERM' TO CA-FUNCTION
           CALL 'ACCTSRV' USING CA-COMMAREA
           CLOSE CMD-IN RESP-OUT
           DISPLAY 'ACCTBAT   REQUESTS : ' WS-REQUESTS
           DISPLAY 'ACCTBAT   REFUSED  : ' WS-REFUSED
           IF WS-REFUSED > ZERO
               MOVE 4 TO RETURN-CODE
           ELSE
               MOVE 0 TO RETURN-CODE
           END-IF
           STOP RUN.

       1000-PROCESS-REQUEST.
           ADD 1 TO WS-REQUESTS
           INITIALIZE CA-COMMAREA
           MOVE SPACES       TO CA-ACCOUNT
           MOVE CMD-FUNCTION TO CA-FUNCTION
           MOVE CMD-USER     TO CA-USER
           MOVE CMD-DATA     TO CA-ACCOUNT(1:63)
           CALL 'ACCTSRV' USING CA-COMMAREA
           IF CA-RESP = '90'
               DISPLAY 'ACCTBAT   *** ABORT *** ' CA-MSG
               MOVE 16 TO RETURN-CODE
               STOP RUN
           END-IF
           IF NOT CA-OK AND NOT CA-END-BROWSE
               ADD 1 TO WS-REFUSED
           END-IF
           MOVE SPACES       TO RESP-RECORD
           MOVE CA-FUNCTION  TO RL-FUNCTION
           MOVE CA-ACCT-NO   TO RL-ACCT
           MOVE CA-RESP      TO RL-RESP
           MOVE CA-MSG       TO RL-MSG
           IF CA-OK
               MOVE CA-NAME   TO RL-NAME
               MOVE CA-TYPE   TO RL-TYPE
               MOVE CA-CURR   TO RL-CURR
               MOVE CA-BAL    TO RL-BAL
               MOVE CA-RATE   TO RL-RATE
               MOVE CA-STATUS TO RL-STATUS
               WRITE RESP-RECORD FROM RL-LINE
           ELSE
               MOVE SPACES TO RL-DETAIL
               WRITE RESP-RECORD FROM RL-LINE
           END-IF.
