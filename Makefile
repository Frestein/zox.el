EMACS ?= emacs
BATCH := $(EMACS) $(EFLAGS) -batch -q -no-site-file -L .

SOURCES := zox.el zox-eshell.el zox-consult.el zox-dired.el

all: $(SOURCES:.el=.elc)

clean:
	$(RM) *.elc

%.elc: %.el
	$(BATCH) -l ".ci/deps.el" --eval '(byte-compile-file "$<")'

check: $(SOURCES:%.el=check.%)

check.%: %.el
	$(BATCH) -l ".ci/deps.el" "$<" -l ".ci/check.el"

test: clean
	$(BATCH) -l "test/zox-tests.el" -f ert-run-tests-batch-and-exit

.PHONY: all clean check test
