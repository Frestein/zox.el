;;; -*- lexical-binding: t; -*-
;; SPDX-License-Identifier: GPL-3.0-or-later

(require 'xdg)
(setq ci-dir (or (getenv "CI_PROJECT_DIR") default-directory)
      build-dir (expand-file-name ".build" ci-dir)
      cache-dir (xdg-cache-home))

(message (concat "ci dir: " ci-dir))
(message (concat "build dir: " build-dir))
(message (concat "cache dir: " cache-dir))

(setq-default package-user-dir (expand-file-name "emacs/packages" cache-dir))

(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(package-initialize)
(unless (and (package-installed-p 'package-lint)
             (package-installed-p 'consult-dir))
  (package-refresh-contents)
  (unless (package-installed-p 'package-lint)
    (package-install 'package-lint))
  (unless (package-installed-p 'consult-dir)
    (package-install 'consult-dir)))
