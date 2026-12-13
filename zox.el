;;; zox.el --- Find files and open directories with zoxide -*- lexical-binding: t; -*-

;; Copyright (C) 2021 Ruoyu Feng
;; Copyright (C) 2026 Frestein
;; SPDX-License-Identifier: GPL-3.0-or-later

;; Author: Frestein
;; Maintainer: Frestein
;; Original author: Ruoyu Feng <emacs@vonfry.name>
;; Created: 23 Jun 2021
;; Version: 1.0.0
;; Package-Requires: ((emacs "27.1"))
;; Keywords: convenience matching files
;; URL: https://codeberg.org/Frestein/zox.el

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

;; Find files and open directories with zoxide.
;;
;; See README.org in the same repository for documentation.

;;; Code:

(require 'subr-x)
(require 'cl-lib)

(define-error 'zox-error "Zoxide error")

(defgroup zox nil
  "Find files and open directories with zoxide."
  :group 'convenience)

(defcustom zox-executable (or (executable-find "zoxide") "zoxide")
  "The zoxide executable."
  :type 'string
  :group 'zox)

(defcustom zox-find-file-function #'find-file
  "The callback function for the target path in `zox-find-file'.
If the function is interactive, it is called by `call-interactively' in
`default-directory' with the target path.  Otherwise the target path is
passed as an argument.

For example, set this to `counsel-fzf' to search for files with fzf through
counsel, or to `dired' to open a directory instead of a file."
  :type 'function
  :group 'zox)

(defcustom zox-get-path-function
  (lambda (&rest _) default-directory)
  "A function that returns the current path.

The function takes one argument, the context, and returns a path string.
The context is either `add' or `remove'.  The default returns
`default-directory' for both contexts."
  :type 'function
  :group 'zox)

;;;###autoload
(defun zox-run (async &rest args)
  "Run zoxide with ARGS.

If ASYNC is non-nil, start the process in the background and return it.
Otherwise return the standard output without trailing newlines.  On a
nonzero exit status signal `zox-error' with the standard error output and
also append it to the buffer `*zox*'.  If the executable cannot be found,
signal `user-error'."
  (unless zox-executable
    (user-error "zoxide executable is not set; set `zox-executable`"))
  (unless (executable-find zox-executable)
    (user-error "zoxide executable not found: %s" zox-executable))
  (if async
      (apply #'start-process "zox" "*zox*" zox-executable args)
    (let ((stderr-file (make-temp-file "zox-stderr-")))
      (unwind-protect
          (with-temp-buffer
            (let ((status (apply #'call-process zox-executable nil
                                 (list t stderr-file) nil args)))
              (if (and (integerp status) (zerop status))
                  (string-trim-right (buffer-string) "\n+")
                (let ((error-message
                       (string-trim
                        (with-temp-buffer
                          (insert-file-contents stderr-file)
                          (buffer-string)))))
                  (with-current-buffer (get-buffer-create "*zox*")
                    (goto-char (point-max))
                    (unless (bobp)
                      (insert "\n"))
                    (insert error-message))
                  (signal 'zox-error
                          (list (if (string-empty-p error-message)
                                    (format "zoxide exited with status %s"
                                            (if (stringp status)
                                                (string-trim status)
                                              status))
                                  error-message)))))))
        (delete-file stderr-file)))))

;;;###autoload
(defun zox-add (&optional path &rest _)
  "Add PATH to the zoxide database.
This function runs asynchronously.

If PATH is nil, it is obtained from `zox-get-path-function'.  Paths are
expanded with `expand-file-name'; wrap `zox-run' manually if that is not
desired."
  (interactive "Dpath: ")
  (unless path
    (setq path (funcall zox-get-path-function 'add)))
  (zox-run t "add" (expand-file-name path)))

;;;###autoload
(defun zox-remove (&optional path)
  "Remove PATH from the zoxide database.

If PATH is nil, it is obtained from `zox-get-path-function'.  Paths are
expanded with `expand-file-name'; wrap `zox-run' manually if that is not
desired."
  (interactive "Dpath: ")
  (unless path
    (setq path (funcall zox-get-path-function 'remove)))
  (zox-run t "remove" (expand-file-name path)))

(defun zox--query (options queries)
  "Return an alist of (PATH . SCORE) for keyword QUERIES.
OPTIONS is a list of zoxide query options placed before the `--'
separator."
  (let ((results (apply #'zox-run nil "query" "-s" "-l"
                        (append options (list "--") queries))))
    (when results
      (mapcar
       (lambda (line)
         (let ((match (string-match "\\`[[:space:]]*[0-9]+\\.[0-9]+ " line)))
           (if match
               (cons (substring line (match-end 0))
                     (string-trim (substring line 0 (1- (match-end 0)))))
             (cons line nil))))
       (split-string results "\n" t)))))

;;;###autoload
(defun zox-query (&rest queries)
  "Return an alist of (PATH . SCORE) matching QUERIES.
The entries are sorted by score, like the output of `zoxide query -s -l'."
  (zox--query nil queries))

(defun zox--paths (options queries)
  "Return directory paths for OPTIONS and keyword QUERIES."
  (mapcar (lambda (entry)
            (file-name-as-directory (car entry)))
          (zox--query options queries)))

;;;###autoload
(defun zox-paths (&rest queries)
  "Return the paths matching QUERIES, each as a directory."
  (zox--paths nil queries))

;;;###autoload
(defun zox-select (&rest queries)
  "Select a path matching QUERIES, showing zoxide scores.
The completion order follows the score order from `zox-query'."
  (let* ((entries (apply #'zox-query queries))
         (paths (mapcar #'car entries))
         (col (+ 2 (or (cl-loop for path in paths
                                maximize (string-width path))
                       0)))
         (completion-extra-properties
          `(:annotation-function
            ,(lambda (candidate)
               (concat
                (propertize " " 'display `(space :align-to (+ left ,col)))
                (or (cdr (assoc candidate entries)) "")))
            :display-sort-function ,#'identity))
         (choice (completing-read "Zoxide: " paths nil t)))
    (if (string-empty-p choice)
        (user-error "No path selected")
      (file-name-as-directory choice))))

;;;###autoload
(defun zox-open-with (query callback &optional noninteractive-p)
  "Search QUERY and run CALLBACK on the selected path.

If QUERY is nil, search the whole database.  With NONINTERACTIVE-P,
CALLBACK is called directly with the selected path as its first argument.
Otherwise interactive commands are called via `call-interactively' with
`default-directory' bound to the selected path."
  (let ((selected (apply #'zox-select (if query (list query) nil))))
    (if (and (not noninteractive-p) (commandp callback))
        (let ((default-directory selected))
          (call-interactively callback))
      (funcall callback selected))))

;;;###autoload
(defun zox-find-file (&optional query)
  "Open a file in a path from zoxide, optionally filtered by QUERY.
With a prefix argument, prompt for QUERY."
  (interactive
   (list (when current-prefix-arg
           (read-string "Zoxide query: "))))
  (zox-open-with query zox-find-file-function))

;;;###autoload
(defun zox-cd (&optional query)
  "Change `default-directory' to a path from zoxide, optionally filtered by QUERY.
With a prefix argument, prompt for QUERY."
  (interactive
   (list (when current-prefix-arg
           (read-string "Zoxide query: "))))
  (zox-open-with query #'cd t))

;;;###autoload
(defun zox-list ()
  "Show all zoxide paths and their scores in a buffer."
  (interactive)
  (let ((buffer (get-buffer-create "*zox list*"))
        (entries (zox-query)))
    (with-current-buffer buffer
      (special-mode)
      (let ((buffer-read-only nil))
        (erase-buffer)
        (insert (mapconcat
                 (lambda (entry)
                   (format "%s  %s" (or (cdr entry) "-") (car entry)))
                 entries "\n")))
      (goto-char (point-min)))
    (switch-to-buffer-other-window buffer)))

(provide 'zox)

;;; zox.el ends here
