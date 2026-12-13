;;; zox-consult.el --- Consult-dir integration for zox -*- lexical-binding: t; -*-

;; Copyright (C) 2026 Frestein
;; SPDX-License-Identifier: GPL-3.0-or-later

;; Author: Frestein
;; Maintainer: Frestein
;; Version: 1.1.0
;; Package-Requires: ((emacs "27.1") (consult-dir "0.2"))
;; Keywords: convenience matching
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

;; A Consult-dir source backed by the zoxide database.  Load this file after
;; `consult-dir' so that the source is added to `consult-dir-sources'.

;;; Code:

(require 'zox)
(require 'consult-dir)

(defvar zox-consult--source
  `(:name "Zoxide"
    :narrow ?z
    :category file
    :face consult-file
    :history file-name-history
    :items ,#'zox-paths)
  "Zoxide directory source for `consult-dir'.")

(add-to-list 'consult-dir-sources 'zox-consult--source)

(provide 'zox-consult)

;;; zox-consult.el ends here
