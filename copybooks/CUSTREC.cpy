      *================================================================*
      * CUSTREC - CUSTOMER ACCOUNT RECORD, INDEXED FILE    LRECL = 90  *
      * PRIMARY KEY   : CUS-ACCT-NO                                    *
      * ALTERNATE KEY : CUS-NAME (WITH DUPLICATES)                     *
      *================================================================*
       01  CUS-RECORD.
           05  CUS-ACCT-NO         PIC X(10).
           05  CUS-NAME            PIC X(30).
           05  CUS-TYPE            PIC X(01).
               88  CUS-SAVINGS               VALUE 'S'.
               88  CUS-CURRENT               VALUE 'C'.
           05  CUS-CURR            PIC X(03).
           05  CUS-BAL             PIC S9(11)V99
                                   SIGN IS LEADING SEPARATE.
           05  CUS-RATE            PIC 9V9999.
           05  CUS-STATUS          PIC X(01).
               88  CUS-ACTIVE                VALUE 'A'.
               88  CUS-CLOSED                VALUE 'C'.
           05  CUS-LAST-INT-DATE   PIC 9(08).
           05  CUS-LAST-INT-AMT    PIC 9(09)V99.
           05  FILLER              PIC X(07).
