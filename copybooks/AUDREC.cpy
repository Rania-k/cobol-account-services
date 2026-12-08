      *================================================================*
      * AUDREC  - AUDIT TRAIL OF EVERY UPDATE REQUEST      LRECL = 84  *
      *================================================================*
       01  AUD-RECORD.
           05  AUD-DATE            PIC X(08).
           05  FILLER              PIC X(01) VALUE SPACE.
           05  AUD-SEQ             PIC 9(06).
           05  FILLER              PIC X(01) VALUE SPACE.
           05  AUD-USER            PIC X(08).
           05  FILLER              PIC X(01) VALUE SPACE.
           05  AUD-FUNCTION        PIC X(04).
           05  FILLER              PIC X(01) VALUE SPACE.
           05  AUD-ACCT-NO         PIC X(10).
           05  FILLER              PIC X(01) VALUE SPACE.
           05  AUD-RESP            PIC X(02).
           05  FILLER              PIC X(01) VALUE SPACE.
           05  AUD-MSG             PIC X(40).
