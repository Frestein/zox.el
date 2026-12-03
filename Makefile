EMACS ?= emacs
BATCH := $(EMACS) $(EFLAGS) -batch -q -no-site-file -L .

all: zox.elc

clean:
	$(RM) *.elc

%.elc: %.el
	$(BATCH) --eval '(byte-compile-file "$<")'

check: check.zox

check.%: %.el
	$(BATCH) "$<" -l ".ci/check.el"

test:
	$(BATCH) -l "test/zox-tests.el" -f ert-run-tests-batch-and-exit

.PHONY: all clean check test
