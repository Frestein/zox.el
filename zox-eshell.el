;;; zox-eshell.el --- Eshell integration for zox -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Frestein

;; Author: Frestein
;; Maintainer: Frestein
;; Version: 1.0.0
;; Package-Requires: ((emacs "27.1"))
;; Keywords: convenience eshell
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

;; Eshell commands and directory tracking for zox.

;;; Code:

(require 'zox)
(require 'em-dirs)
(require 'pcomplete)
(require 'cl-lib)

(defun zox-eshell--add-to-database (path)
  "Add PATH to the zoxide database."
  (zox-add path))

(advice-add 'eshell-add-to-dir-ring :after #'zox-eshell--add-to-database)

;;;###autoload
(defun eshell/zi (&rest targets)
  "Change directory with interactive zoxide selection, sorted by score.
The whole database is used when TARGETS is nil."
  (condition-case err
      (let ((entries (apply #'zox-query targets)))
        (if (null entries)
            (user-error "Zoxide: no match found")
          (let* ((col (+ 10 (cl-loop for (path . _) in entries
                                     maximize (string-width path))))
                 (completion-extra-properties
                  `(:annotation-function
                    ,(lambda (candidate)
                       (concat
                        (propertize " " 'display `(space :align-to (+ left ,col)))
                        (or (cdr (assoc candidate entries)) "")))))
                 (choice (completing-read "Zoxide: "
                                          (mapcar #'car entries)
                                          nil t)))
            (if (string-empty-p choice)
                (user-error "No directory selected")
              (eshell/cd choice)))))
    (zox-error (error-message-string err))
    (user-error (error-message-string err))))

;;;###autoload
(defun eshell/z (&rest targets)
  "Change directory using zoxide, with fallbacks like the `z' command.
TARGETS are the keywords passed to zoxide.  With no TARGETS, go to $HOME.
With a single existing directory TARGET, change directly to it.  Otherwise
query zoxide and use the best match."
  (condition-case err
      (let ((home (or (getenv "HOME") "~")))
        (cond
         ((null targets)
          (eshell/cd home))
         ((equal (car targets) "-")
          (eshell/cd "-"))
         ((and (null (cdr targets))
               (equal (car targets) "--"))
          (user-error "Zoxide: missing directory"))
         ((and (null (cdr targets))
               (file-directory-p (expand-file-name (car targets))))
          (eshell/cd (expand-file-name (car targets))))
         (t
          (let* ((args (if (equal (car targets) "--")
                           (cdr targets)
                         targets))
                 (candidates (apply #'zox-paths "--exclude"
                                    (directory-file-name default-directory)
                                    args)))
            (if candidates
                (eshell/cd (car candidates))
              (user-error "Zoxide: no match found for %s"
                          (string-join args " ")))))))
    (zox-error (error-message-string err))
    (user-error (error-message-string err))))

;;;###autoload
(defun pcomplete/z ()
  "Completion for `eshell/z'."
  (let* ((args (cdr pcomplete-args))
         (matches (and (cdr args)
                       (zerop (length pcomplete-stub))
                       (condition-case nil
                           (apply #'zox-paths "--exclude"
                                  (directory-file-name default-directory)
                                  (butlast args))
                         (error nil)))))
    (cond
     (matches
      (pcomplete-here matches))
     ((null (cdr args))
      (pcomplete-here (pcomplete-dirs))))))

(provide 'zox-eshell)

;;; zox-eshell.el ends here
