;;; -*- lexical-binding: t; -*-

(message "* Package Lint: ")
(with-current-buffer (window-buffer (package-lint-current-buffer))
  (message "%s" (buffer-string)))

(message "* Checkdoc: ")
(checkdoc-current-buffer t)
(with-current-buffer (get-buffer checkdoc-diagnostic-buffer)
  (message "%s" (buffer-string)))
