;;; zox-dired.el --- Dired commands for zox -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Frestein
;; SPDX-License-Identifier: GPL-3.0-or-later

;; Author: Frestein
;; Maintainer: Frestein
;; Version: 1.0.0
;; Package-Requires: ((emacs "27.1"))
;; Keywords: convenience files dired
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

;; Jump to zoxide directories from Dired and maintain the database from it.

;;; Code:

(require 'zox)
(require 'dired)

;;;###autoload
(defun zox-dired-jump (&optional query)
  "Open Dired in a directory from zoxide, optionally filtered by QUERY.
With a prefix argument, prompt for QUERY."
  (interactive
   (list (when current-prefix-arg
           (read-string "Zoxide query: "))))
  (dired (apply #'zox-select (if query (list query) nil))))

;;;###autoload
(defun zox-dired-add ()
  "Add the current Dired directory to the zoxide database."
  (interactive)
  (zox-add default-directory))

;;;###autoload
(defun zox-dired-remove ()
  "Remove the current Dired directory from the zoxide database."
  (interactive)
  (zox-remove default-directory))

(provide 'zox-dired)

;;; zox-dired.el ends here
