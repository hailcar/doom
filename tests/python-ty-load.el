;;; python-ty-load.el --- Check deferred ty setup -*- lexical-binding: t; -*-
;; Run: LSP_USE_PLISTS=1 emacs --batch -Q -l tests/python-ty-load.el
;; EMACSDIR may override the default Doom installation directory.

(require 'cl-lib)
(let* ((doom-dir (file-name-as-directory
                  (expand-file-name (or (getenv "EMACSDIR") "~/.config/emacs"))))
       (build-dir (expand-file-name
                   (format ".local/straight/build-%s.%s/"
                           emacs-major-version emacs-minor-version)
                   doom-dir)))
  (dolist (dir (directory-files build-dir t "^[^.]") )
    (when (file-directory-p dir)
      (add-to-list 'load-path dir)))
  (load (expand-file-name "lisp/doom-lib.el" doom-dir) nil t))

;; Use Doom's actual macro and expand the configuration before loading lsp-mode.
;; Preloading lsp-mode hides missing generalized-variable setters at expansion.
(cl-assert (not (featurep 'lsp-mode)))
(with-temp-buffer
  (insert-file-contents
   (expand-file-name "../config.el" (file-name-directory load-file-name)))
  (goto-char (point-min))
  (let (form)
    (while (not (and (eq (car-safe (setq form (read (current-buffer)))) 'after!)
                    (eq (cadr form) 'lsp-mode))))
    (eval (macroexpand-all form) t)))
(cl-assert (not (featurep 'lsp-mode)))
(require 'lsp-mode)
(require 'python)
(with-temp-buffer
  (python-mode)
  (setq-local buffer-file-name "/tmp/doom-ty-load-check.py"
              lsp-enabled-clients '(ty-ls ruff))
  (cl-assert (equal (sort (mapcar #'lsp--client-server-id (lsp--find-clients)) #'string<)
                    '(ruff ty-ls))))
(message "PASS: deferred Doom configuration loads and selects ty and Ruff")
