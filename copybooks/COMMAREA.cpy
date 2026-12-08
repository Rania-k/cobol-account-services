      *================================================================*
      * COMMAREA - INTERFACE OF THE ACCTSRV SERVICE PROGRAM            *
      * SAME IDEA AS A CICS COMMAREA: THE CALLER FILLS THE REQUEST,    *
      * ACCTSRV RETURNS A RESPONSE CODE, A MESSAGE AND THE RECORD.     *
      *                                                                *
      * CA-FUNCTION : INQR INQUIRE        ADDA ADD ACCOUNT             *
      *               UPDT UPDATE NAME/RATE  CLOS CLOSE ACCOUNT        *
      *               BRWS START BROWSE BY NAME  BRWN BROWSE NEXT      *
      *               TERM CLOSE FILES (END OF SESSION)                *
      * CA-RESP     : 00 OK   10 END OF BROWSE   13 NOT FOUND          *
      *               22 DUPLICATE KEY   40 INVALID INPUT              *
      *               41 ACCOUNT CLOSED  43 BALANCE NOT ZERO           *
      *               90 FILE ERROR                                    *
      *================================================================*
       01  CA-COMMAREA.
           05  CA-FUNCTION         PIC X(04).
           05  CA-USER             PIC X(08).
           05  CA-RESP             PIC X(02).
               88  CA-OK                     VALUE '00'.
               88  CA-END-BROWSE             VALUE '10'.
           05  CA-MSG              PIC X(40).
           05  CA-ACCOUNT.
               10  CA-ACCT-NO      PIC X(10).
               10  CA-NAME         PIC X(30).
               10  CA-TYPE         PIC X(01).
                   88  CA-TYPE-VALID         VALUE 'S' 'C'.
               10  CA-CURR         PIC X(03).
                   88  CA-CURR-VALID         VALUE 'EUR' 'USD' 'VND'.
               10  CA-BAL          PIC S9(11)V99
                                   SIGN IS LEADING SEPARATE.
               10  CA-RATE         PIC 9V9999.
               10  CA-STATUS       PIC X(01).
               10  CA-LAST-INT-DATE
                                   PIC 9(08).
               10  CA-LAST-INT-AMT PIC 9(09)V99.
               10  FILLER          PIC X(07).
