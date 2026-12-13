# SPDX-License-Identifier: GPL-3.0-or-later
EMACS ?= emacs
PYTHON ?= python3
BATCH := $(EMACS) $(EFLAGS) -batch -q -no-site-file -L .

SOURCES := zox.el zox-eshell.el zox-consult.el zox-dired.el

all: $(SOURCES:.el=.elc)

clean:
	$(RM) *.elc

%.elc: %.el
	$(BATCH) -l ".ci/deps.el" --eval '(let ((byte-compile-error-on-warn t)) (byte-compile-file "$<"))'

check: all check-scripts $(SOURCES:%.el=check.%)

check-scripts:
	$(PYTHON) -m unittest discover -s scripts/tests -p 'test_*.py'

check.%: %.el
	$(BATCH) -l ".ci/deps.el" "$<" -l ".ci/check.el"

test: clean
	$(BATCH) -l "test/zox-tests.el" -f ert-run-tests-batch-and-exit

.PHONY: all clean check check-scripts test
