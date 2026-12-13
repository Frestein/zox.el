;;; -*- lexical-binding: t; -*-
;; SPDX-License-Identifier: GPL-3.0-or-later

(require 'cl-lib)
(require 'subr-x)
(require 'checkdoc)
(require 'package-lint)

(defun zox-check--ignored-package-lint-warning-p (warning)
  "Return non-nil for standard Eshell/pcomplete false positives.

Older package-lint versions do not treat these entry points as valid
package-prefixed symbols."
  (let ((message (nth 3 warning)))
    (and (string-match-p "\\(?:eshell\\|pcomplete\\)/" message)
         (or (string-match-p "doesn't start with package's prefix" message)
             (string-match-p "contains a non-standard separator" message)))))

(defun zox-check--package-lint-warnings ()
  "Return package-lint diagnostics for the current buffer."
  (cl-remove-if #'zox-check--ignored-package-lint-warning-p
                (package-lint-buffer)))

(defun zox-check--checkdoc-warnings ()
  "Return checkdoc diagnostics for the current buffer, or nil."
  (let ((buffer (generate-new-buffer " *zox-checkdoc*"))
        (checkdoc-error nil))
    (unwind-protect
        (let ((checkdoc-diagnostic-buffer (buffer-name buffer)))
          (condition-case err
              (checkdoc-current-buffer t)
            (user-error (setq checkdoc-error (error-message-string err))))
          (with-current-buffer buffer
            (let ((content (buffer-string)))
              (when (or checkdoc-error
                        (re-search-forward
                         "^[^[:space:]\n*][^\n]*:[0-9]+:" nil t))
                (if (string-empty-p (string-trim content))
                    checkdoc-error
                  content)))))
      (kill-buffer buffer))))

(let ((file (or buffer-file-name (buffer-name)))
      (lint-warnings (zox-check--package-lint-warnings))
      (checkdoc-warnings (zox-check--checkdoc-warnings))
      (failed nil))
  (when lint-warnings
    (setq failed t)
    (dolist (warning lint-warnings)
      (cl-destructuring-bind (line column type message) warning
        (message "%s:%d:%d: %s: %s" file line column type message))))
  (when checkdoc-warnings
    (setq failed t)
    (message "%s" checkdoc-warnings))
  (if failed
      (error "Checks failed for %s" file)
    (message "%s: OK" file)))
