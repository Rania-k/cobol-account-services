       IDENTIFICATION DIVISION.
       PROGRAM-ID. ACCTSCR.
      *================================================================*
      * ACCTSCR - ONLINE ACCOUNT MAINTENANCE SCREEN                    *
      *                                                                *
      * A 24X80 TERMINAL SCREEN IN THE STYLE OF A CICS/BMS MAP. THE    *
      * OPERATOR TYPES A FUNCTION AND THE ACCOUNT FIELDS; THE PROGRAM  *
      * CALLS ACCTSRV WITH THE COMMAREA AND SHOWS THE RESPONSE.        *
      * IT HOLDS NO BUSINESS RULES ITSELF: ALL RULES ARE IN ACCTSRV.   *
      * FUNCTIONS: INQR ADDA UPDT CLOS BRWS BRWN, QUIT TO EXIT.        *
      *================================================================*
       DATA DIVISION.
       WORKING-STORAGE SECTION.
           COPY COMMAREA.
       01  WS-SCREEN-FIELDS.
           05  SF-FUNCTION         PIC X(04).
           05  SF-USER             PIC X(08) VALUE 'TERMINAL'.
           05  SF-ACCT-NO          PIC X(10).
           05  SF-NAME             PIC X(30).
           05  SF-TYPE             PIC X(01).
           05  SF-CURR             PIC X(03).
           05  SF-BAL              PIC X(14).
           05  SF-RATE             PIC X(05).
           05  SF-STATUS           PIC X(01).
           05  SF-BAL-OUT          PIC Z,ZZZ,ZZZ,ZZ9.99-.
           05  SF-RESP             PIC X(02).
           05  SF-MSG              PIC X(40).

       SCREEN SECTION.
       01  MAINT-SCREEN.
           05  BLANK SCREEN.
           05  LINE 1  COLUMN 2  VALUE 'ACCTSCR'.
           05  LINE 1  COLUMN 25 VALUE 'CUSTOMER ACCOUNT MAINTENANCE'.
           05  LINE 3  COLUMN 2  VALUE 'FUNCTION (INQR ADDA UPDT CLOS'.
           05  LINE 3  COLUMN 32 VALUE 'BRWS BRWN QUIT):'.
           05  LINE 3  COLUMN 49 PIC X(04) USING SF-FUNCTION
                                 HIGHLIGHT.
           05  LINE 5  COLUMN 2  VALUE 'ACCOUNT NUMBER  :'.
           05  LINE 5  COLUMN 20 PIC X(10) USING SF-ACCT-NO.
           05  LINE 6  COLUMN 2  VALUE 'CUSTOMER NAME   :'.
           05  LINE 6  COLUMN 20 PIC X(30) USING SF-NAME.
           05  LINE 7  COLUMN 2  VALUE 'TYPE (S/C)      :'.
           05  LINE 7  COLUMN 20 PIC X(01) USING SF-TYPE.
           05  LINE 8  COLUMN 2  VALUE 'CURRENCY        :'.
           05  LINE 8  COLUMN 20 PIC X(03) USING SF-CURR.
           05  LINE 9  COLUMN 2  VALUE 'OPENING BALANCE :'.
           05  LINE 9  COLUMN 20 PIC X(14) USING SF-BAL.
           05  LINE 9  COLUMN 36 VALUE '(+00000001234500 = 12,345.00)'.
           05  LINE 10 COLUMN 2  VALUE 'ANNUAL RATE     :'.
           05  LINE 10 COLUMN 20 PIC X(05) USING SF-RATE.
           05  LINE 10 COLUMN 36 VALUE '(03500 = 3.5%)'.
           05  LINE 12 COLUMN 2  VALUE 'CURRENT BALANCE :'.
           05  LINE 12 COLUMN 20 PIC Z,ZZZ,ZZZ,ZZ9.99- FROM SF-BAL-OUT.
           05  LINE 13 COLUMN 2  VALUE 'STATUS (A/C)    :'.
           05  LINE 13 COLUMN 20 PIC X(01) FROM SF-STATUS.
           05  LINE 22 COLUMN 2  VALUE 'RESP'.
           05  LINE 22 COLUMN 7  PIC X(02) FROM SF-RESP.
           05  LINE 22 COLUMN 11 PIC X(40) FROM SF-MSG REVERSE-VIDEO.

       PROCEDURE DIVISION.
       0000-MAIN.
           INITIALIZE WS-SCREEN-FIELDS
           MOVE 'TERMINAL' TO SF-USER
           MOVE ZERO TO SF-BAL-OUT
           PERFORM UNTIL SF-FUNCTION = 'QUIT' OR 'quit'
               DISPLAY MAINT-SCREEN
               ACCEPT MAINT-SCREEN
               MOVE FUNCTION UPPER-CASE(SF-FUNCTION) TO SF-FUNCTION
               IF SF-FUNCTION NOT = 'QUIT'
                   PERFORM 1000-CALL-SERVICE
               END-IF
           END-PERFORM
           MOVE 'TERM' TO CA-FUNCTION
           CALL 'ACCTSRV' USING CA-COMMAREA
           STOP RUN.

       1000-CALL-SERVICE.
           INITIALIZE CA-COMMAREA
           MOVE SPACES      TO CA-ACCOUNT
           MOVE SF-FUNCTION TO CA-FUNCTION
           MOVE SF-USER     TO CA-USER
           MOVE SF-ACCT-NO  TO CA-ACCT-NO
           MOVE SF-NAME     TO CA-NAME
           MOVE SF-TYPE     TO CA-TYPE
           MOVE SF-CURR     TO CA-CURR
           MOVE SF-BAL      TO CA-ACCOUNT(45:14)
           MOVE SF-RATE     TO CA-ACCOUNT(59:5)
           CALL 'ACCTSRV' USING CA-COMMAREA
           MOVE CA-RESP     TO SF-RESP
           MOVE CA-MSG      TO SF-MSG
           IF CA-OK
               MOVE CA-ACCT-NO TO SF-ACCT-NO
               MOVE CA-NAME    TO SF-NAME
               MOVE CA-TYPE    TO SF-TYPE
               MOVE CA-CURR    TO SF-CURR
               MOVE CA-BAL     TO SF-BAL-OUT
               MOVE CA-STATUS  TO SF-STATUS
               MOVE SPACES     TO SF-BAL SF-RATE
           END-IF.
