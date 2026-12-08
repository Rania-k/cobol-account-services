# Build with GnuCOBOL 3.x (indexed files need a build with BDB or VBISAM)
COBC     ?= cobc
COBFLAGS ?= -x -Wall -I copybooks
BINS = bin/ACCTLOAD bin/ACCTLIST bin/ACCTBAT bin/ACCTSCR bin/INTCALC

all: $(BINS)

bin/ACCTLOAD bin/ACCTLIST bin/INTCALC: bin/%: src/%.cbl copybooks/*.cpy
	@mkdir -p bin
	$(COBC) $(COBFLAGS) -o $@ $<

# the online screen and the batch driver are linked with the service
bin/ACCTBAT bin/ACCTSCR: bin/%: src/%.cbl src/ACCTSRV.cbl copybooks/*.cpy
	@mkdir -p bin
	$(COBC) $(COBFLAGS) -o $@ $< src/ACCTSRV.cbl

demo: all
	./run_job.sh LOAD && ./run_job.sh MAINT; ./run_job.sh INTEREST

screen: all
	./run_job.sh SCREEN

test: all
	./tests/run_tests.sh

clean:
	rm -rf bin work tests/work

.PHONY: all demo screen test clean
