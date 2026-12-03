;;; zox.el --- Find files and open directories with zoxide -*- lexical-binding: t; -*-

;; Copyright (C) 2021 Ruoyu Feng
;; Copyright (C) 2026 Frestein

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

(defgroup zox nil
  "Find files and open directories with zoxide."
  :group 'convenience)

(defcustom zox-executable (executable-find "zoxide")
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

(defcustom zox-travel-callback-function #'find-file
  "The callback function for the target path in `zox-travel'.
Unlike `zox-find-file-function', this is always called noninteractively with
the selected path as its first argument."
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
If ASYNC is non-nil, run the command asynchronously.  Otherwise return its
standard output as a string."
  (if async
      (apply #'start-process "zox" "*zox*" zox-executable args)
    (with-temp-buffer
      (if (equal 0 (apply #'call-process zox-executable nil t nil args))
          (buffer-string)
        (append-to-buffer "*zox*" (point-min) (point-max))
        (warn "Zoxide error.  See buffer *zox* for more details.")))))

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

;;;###autoload
(defun zox-query-with (query)
  "Search the zoxide database for QUERY.
When called interactively, show the results in a buffer.  Otherwise return
a list of paths."
  (interactive "squery: ")
  (let ((results (zox-run nil "query" query)))
    (if (called-interactively-p 'any)
        (let ((buf-name "*zox query*"))
          (when (get-buffer buf-name)
            (kill-buffer buf-name))
          (switch-to-buffer-other-window buf-name)
          (with-current-buffer buf-name
            (erase-buffer)
            (insert results)
            (special-mode)))
      (remove "" (split-string results "\n")))))

;;;###autoload
(defun zox-query ()
  "List all paths in the zoxide database.
This is equivalent to `(zox-query-with \"-l\")'."
  (interactive)
  (if (called-interactively-p 'any)
      (funcall-interactively #'zox-query-with "-l")
    (zox-query-with "-l")))

;;;###autoload
(defun zox-open-with (query callback &optional noninteractive-p)
  "Search QUERY and run CALLBACK on the selected path.

If NONINTERACTIVE-P is non-nil, CALLBACK is called directly with the selected
path as its first argument.  This is a helper for commands like
`zox-find-file'.  For noninteractive use of the query results, call
`zox-query', filter the paths and pass them to your function manually."
  (let* ((results (if query
                      (zox-query-with query)
                    (zox-query)))
         (default-directory (completing-read "path: " results nil t)))
    (if (and (not noninteractive-p) (commandp callback))
        (call-interactively callback)
      (funcall callback default-directory))))

;;;###autoload
(defun zox-find-file-with-query ()
  "Open a file in a path from zoxide matching a query."
  (interactive)
  (let ((query (read-string "query: ")))
    (zox-open-with query zox-find-file-function)))

;;;###autoload
(defun zox-find-file ()
  "Open a file in a path from zoxide."
  (interactive)
  (zox-open-with nil zox-find-file-function))

;;;###autoload
(defun zox-cd-with-query ()
  "Change the default directory to a path from zoxide matching a query."
  (interactive)
  (let ((query (read-string "query: ")))
    (zox-open-with query #'cd t)))

;;;###autoload
(defun zox-cd ()
  "Change the default directory to a path from zoxide."
  (interactive)
  (zox-open-with nil #'cd t))

;;;###autoload
(defun zox-travel ()
  "Open a path from zoxide with `zox-travel-callback-function'."
  (interactive)
  (zox-open-with nil zox-travel-callback-function t))

;;;###autoload
(defun zox-travel-with-query ()
  "Like `zox-travel', but match a query first."
  (interactive)
  (let ((query (read-string "query: ")))
    (zox-open-with query zox-travel-callback-function t)))

(provide 'zox)

;;; zox.el ends here
