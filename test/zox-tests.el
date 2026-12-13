;;; zox-tests.el --- Tests for zox -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Frestein
;; SPDX-License-Identifier: GPL-3.0-or-later

;; Author: Frestein
;; Version: 1.0.0
;; Package-Requires: ((emacs "27.1"))

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or any
;; later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; ERT tests for the zox core and its integration modules.

;;; Code:

(require 'ert)
(require 'cl-lib)
(require 'zox)
(require 'zox-eshell)

(defvar consult-dir-sources nil)
(provide 'consult-dir)
(require 'zox-consult)
(require 'zox-dired)

(defvar zox-test--call-args nil
  "Command arguments captured by the mocked `call-process'.")

(defmacro zox-test--with-call-process (status stdout stderr &rest body)
  "Run BODY with `call-process' mocked.
STATUS is its return value, STDOUT is inserted into the current buffer and
STDERR is written to the destination file."
  (declare (indent 3))
  `(cl-letf (((symbol-function 'call-process)
              (lambda (_program _infile destination _display &rest args)
                (setq zox-test--call-args args)
                (insert ,stdout)
                (when ,stderr
                  (with-temp-file (nth 1 destination)
                    (insert ,stderr)))
                ,status)))
     ,@body))

(ert-deftest zox-test-run-success ()
  (let ((zox-executable "sh")
        (zox-test--call-args nil))
    (zox-test--with-call-process 0 "one\ntwo\n" nil
      (should (string= (zox-run nil "query" "-l") "one\ntwo"))
      (should (equal zox-test--call-args '("query" "-l"))))))

(ert-deftest zox-test-run-error ()
  (when (get-buffer "*zox*")
    (kill-buffer "*zox*"))
  (let ((zox-executable "sh"))
    (zox-test--with-call-process 1 "" "boom\n"
      (should-error (zox-run nil "query") :type 'zox-error)
      (should (string= (with-current-buffer "*zox*" (buffer-string)) "boom")))))

(ert-deftest zox-test-run-signaled-status ()
  (let ((zox-executable "sh"))
    (cl-letf (((symbol-function 'call-process)
               (lambda (&rest _) "killed\n")))
      (should-error (zox-run nil "query") :type 'zox-error))))

(ert-deftest zox-test-run-missing-executable ()
  (let ((zox-executable nil))
    (should-error (zox-run nil "query") :type 'user-error))
  (let ((zox-executable "/nonexistent/zoxide"))
    (should-error (zox-run nil "query") :type 'user-error)))

(ert-deftest zox-test-run-async-missing-executable ()
  (let ((zox-executable nil)
        (called nil))
    (cl-letf (((symbol-function 'start-process)
               (lambda (&rest _) (setq called t))))
      (should-error (zox-run t "add" "/tmp") :type 'user-error)
      (should-not called))))

(ert-deftest zox-test-query-preserves-trailing-whitespace ()
  (let ((zox-executable "sh"))
    (cl-letf (((symbol-function 'call-process)
               (lambda (&rest _)
                 (insert "  12.3 /tmp/trailing \n")
                 0)))
      (should (equal (zox-query) '(("/tmp/trailing " . "12.3")))))))

(ert-deftest zox-test-query-separates-options-from-keywords ()
  (let ((seen nil))
    (cl-letf (((symbol-function 'zox-run)
               (lambda (&rest args)
                 (setq seen args)
                 "")))
      (zox-query "--all" "-foo"))
    (should (equal seen '(nil "query" "-s" "-l" "--" "--all" "-foo")))))

(ert-deftest zox-test-query-parses-scores ()
  (cl-letf (((symbol-function 'zox-run)
             (lambda (&rest _)
               "  12.3 /foo/bar\n   4.0 /a/b  c\n   1.0 /x\ty\n")))
    (should (equal (zox-query)
                   '(("/foo/bar" . "12.3")
                     ("/a/b  c" . "4.0")
                     ("/x\ty" . "1.0"))))))

(ert-deftest zox-test-query-empty ()
  (cl-letf (((symbol-function 'zox-run) (lambda (&rest _) "")))
    (should (null (zox-query)))))

(ert-deftest zox-test-paths ()
  (let ((seen nil))
    (cl-letf (((symbol-function 'zox--query)
               (lambda (options queries)
                 (setq seen (list options queries))
                 '(("/a" . "1.0") ("/b/" . "2.0")))))
      (should (equal (zox-paths "foo") '("/a/" "/b/"))))
    (should (equal seen '(nil ("foo"))))))

(ert-deftest zox-test-select-shows-scores ()
  (let ((annotation nil)
        (sort-function nil))
    (cl-letf (((symbol-function 'zox-query)
               (lambda (&rest _) '(("/a" . "2.0") ("/b" . "1.0"))))
              ((symbol-function 'completing-read)
               (lambda (_prompt _table &rest _)
                 (setq annotation
                       (plist-get completion-extra-properties
                                  :annotation-function)
                       sort-function
                       (plist-get completion-extra-properties
                                  :display-sort-function))
                 "/a")))
      (should (string= (zox-select) "/a/")))
    (should (functionp annotation))
    (should (string-match-p "2\\.0" (funcall annotation "/a")))
    (should (eq sort-function #'identity))))

(ert-deftest zox-test-select-cancel ()
  (cl-letf (((symbol-function 'zox-query)
             (lambda (&rest _) '(("/a" . "2.0"))))
            ((symbol-function 'completing-read) (lambda (&rest _) "")))
    (should-error (zox-select) :type 'user-error)))

(ert-deftest zox-test-open-with-callback ()
  (let ((result nil)
        (default-directory "/tmp/"))
    (cl-letf (((symbol-function 'zox-select) (lambda (&rest _) "/b/")))
      (zox-open-with nil
                     (lambda (dir)
                       (setq result (list dir default-directory)))
                     t))
    (should (equal result '("/b/" "/tmp/")))))

(ert-deftest zox-test-open-with-interactive-binds-directory ()
  (let ((result nil))
    (cl-letf (((symbol-function 'zox-select) (lambda (&rest _) "/b/"))
              ((symbol-function 'call-interactively)
               (lambda (&rest _) (setq result default-directory))))
      (zox-open-with nil #'find-file nil))
    (should (equal result "/b/"))))

(ert-deftest zox-test-open-with-cancel ()
  (cl-letf (((symbol-function 'zox-select)
             (lambda (&rest _) (user-error "No path selected"))))
    (should-error (zox-open-with nil #'ignore t) :type 'user-error)))

(ert-deftest zox-test-cd-changes-default-directory ()
  (let ((default-directory "/tmp/"))
    (cl-letf (((symbol-function 'zox-select) (lambda (&rest _) "/home/")))
      (zox-cd))
    (should (equal default-directory "/home/"))))

(ert-deftest zox-test-interactive-query-prefix ()
  (let ((current-prefix-arg t)
        (seen nil))
    (cl-letf (((symbol-function 'read-string)
               (lambda (&rest _) "foo"))
              ((symbol-function 'zox-open-with)
               (lambda (query &rest _) (setq seen query))))
      (call-interactively #'zox-find-file)
      (should (equal seen "foo"))
      (call-interactively #'zox-cd)
      (should (equal seen "foo"))))
  (let ((current-prefix-arg t)
        (seen nil))
    (cl-letf (((symbol-function 'read-string)
               (lambda (&rest _) "foo"))
              ((symbol-function 'zox-select)
               (lambda (&rest queries) (setq seen queries) "/tmp/"))
              ((symbol-function 'dired) #'ignore))
      (call-interactively #'zox-dired-jump)
      (should (equal seen '("foo"))))))

(ert-deftest zox-test-eshell-directory-change-adds-new-directory ()
  (let ((added nil))
    (cl-letf (((symbol-function 'zox-add)
               (lambda (path &rest _) (setq added path))))
      (with-temp-buffer
        (eshell-mode)
        (setq default-directory "/tmp/")
        (eshell/cd "/")
        (should (equal default-directory "/"))
        (should (equal added "/"))))))

(ert-deftest zox-test-eshell-z-no-arguments ()
  (let ((target nil)
        (process-environment (copy-sequence process-environment)))
    (setenv "HOME" "/home/test")
    (cl-letf (((symbol-function 'eshell/cd)
               (lambda (dir) (setq target dir))))
      (eshell/z))
    (should (equal target "/home/test"))))

(ert-deftest zox-test-eshell-z-dash ()
  (let ((target nil))
    (cl-letf (((symbol-function 'eshell/cd)
               (lambda (dir) (setq target dir))))
      (eshell/z "-"))
    (should (equal target "-"))))

(ert-deftest zox-test-eshell-z-existing-directory ()
  (let ((target nil))
    (cl-letf (((symbol-function 'eshell/cd)
               (lambda (dir) (setq target dir))))
      (eshell/z "/tmp"))
    (should (equal target "/tmp"))))

(ert-deftest zox-test-eshell-z-query ()
  (let ((target nil)
        (seen nil)
        (default-directory "/tmp/"))
    (cl-letf (((symbol-function 'eshell/cd)
               (lambda (dir) (setq target dir)))
              ((symbol-function 'zox--paths)
               (lambda (options queries)
                 (setq seen (list options queries))
                 '("/best/"))))
      (eshell/z "foo"))
    (should (equal target "/best/"))
    (should (equal seen '(("--exclude" "/tmp") ("foo"))))))

(ert-deftest zox-test-eshell-z-double-dash-directory ()
  (let ((target nil))
    (cl-letf (((symbol-function 'eshell/cd)
               (lambda (dir) (setq target dir))))
      (eshell/z "--" "/tmp"))
    (should (equal target "/tmp"))))

(ert-deftest zox-test-eshell-z-no-match ()
  (cl-letf (((symbol-function 'zox--paths)
             (lambda (_options _queries) nil)))
    (should (string= (eshell/z "foo")
                     "Zoxide: no match found for foo"))))

(ert-deftest zox-test-eshell-zi-uses-select ()
  (let ((target nil)
        (queries nil))
    (cl-letf (((symbol-function 'zox-select)
               (lambda (&rest qs) (setq queries qs) "/chosen/"))
              ((symbol-function 'eshell/cd)
               (lambda (dir) (setq target dir))))
      (eshell/zi "foo"))
    (should (equal queries '("foo")))
    (should (equal target "/chosen/"))))

(ert-deftest zox-test-pcomplete-z-uses-zoxide ()
  (let ((seen nil))
    (cl-letf (((symbol-function 'zox--paths)
               (lambda (options queries)
                 (setq seen (list options queries))
                 '("/zox/one/" "/zox/two/"))))
      (with-temp-buffer
        (eshell-mode)
        (setq default-directory "/tmp/")
        (insert "z foo ")
        (goto-char (point-max))
        (should (equal (pcomplete-completions)
                       '("/zox/one/" "/zox/two/")))
        (should (equal seen '(("--exclude" "/tmp") ("foo"))))))))

(ert-deftest zox-test-consult-source ()
  (should (equal (plist-get zox-consult--source :name) "Zoxide"))
  (should (eq (plist-get zox-consult--source :items) #'zox-paths))
  (should (memq 'zox-consult--source consult-dir-sources)))

(ert-deftest zox-test-dired-add ()
  (let ((called nil))
    (cl-letf (((symbol-function 'zox-add)
               (lambda (path) (setq called path))))
      (let ((default-directory "/tmp/dir/"))
        (zox-dired-add)))
    (should (equal called "/tmp/dir/"))))

(ert-deftest zox-test-dired-remove ()
  (let ((called nil))
    (cl-letf (((symbol-function 'zox-remove)
               (lambda (path) (setq called path))))
      (let ((default-directory "/tmp/dir/"))
        (zox-dired-remove)))
    (should (equal called "/tmp/dir/"))))

(ert-deftest zox-test-dired-jump ()
  (let ((queries-seen nil)
        (dir-seen nil))
    (cl-letf (((symbol-function 'zox-select)
               (lambda (&rest queries) (setq queries-seen queries) "/tmp/dir/"))
              ((symbol-function 'dired)
               (lambda (dir) (setq dir-seen dir))))
      (zox-dired-jump "foo"))
    (should (equal queries-seen '("foo")))
    (should (equal dir-seen "/tmp/dir/"))))

(provide 'zox-tests)

;;; zox-tests.el ends here
