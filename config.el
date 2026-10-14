;;; $DOOMDIR/config.el -*- lexical-binding: t; -*-

;; Place your private configuration here! Remember, you do not need to run 'doom
;; sync' after modifying this file!


;; Some functionality uses this to identify you, e.g. GPG configuration, email
;; clients, file templates and snippets. It is optional.
;; (setq user-full-name "John Doe"
;;       user-mail-address "john@doe.com")

;; Doom exposes five (optional) variables for controlling fonts in Doom:
;;
;; - `doom-font' -- the primary font to use
;; - `doom-variable-pitch-font' -- a non-monospace font (where applicable)
;; - `doom-big-font' -- used for `doom-big-font-mode'; use this for
;;   presentations or streaming.
;; - `doom-symbol-font' -- for symbols
;; - `doom-serif-font' -- for the `fixed-pitch-serif' face
;;
;; See 'C-h v doom-font' for documentation and more examples of what they
;; accept. For example:
;;
;;(setq doom-font (font-spec :family "Fira Code" :size 12 :weight 'semi-light)
;;      doom-variable-pitch-font (font-spec :family "Fira Sans" :size 13))
;;
;; If you or Emacs can't find your font, use 'M-x describe-font' to look them
;; up, `M-x eval-region' to execute elisp code, and 'M-x doom/reload-font' to
;; refresh your font settings. If Emacs still can't find your font, it likely
;; wasn't installed correctly. Font issues are rarely Doom issues!

;; There are two ways to load a theme. Both assume the theme is installed and
;; available. You can either set `doom-theme' or manually load a theme with the
;; `load-theme' function. This is the default:
(setq doom-theme 'doom-one)

;; This determines the style of line numbers in effect. If set to `nil', line
;; numbers are disabled. For relative line numbers, set this to `relative'.
(setq display-line-numbers-type t)

;; If you use `org' and don't want your org files in the default location below,
;; change `org-directory'. It must be set before org loads!
(setq org-directory "~/org/")


;; Whenever you reconfigure a package, make sure to wrap your config in an
;; `after!' block, otherwise Doom's defaults may override your settings. E.g.
;;
;;   (after! PACKAGE
;;     (setq x y))
;;
;; The exceptions to this rule:
;;
;;   - Setting file/directory variables (like `org-directory')
;;   - Setting variables which explicitly tell you to set them before their
;;     package is loaded (see 'C-h v VARIABLE' to look up their documentation).
;;   - Setting doom variables (which start with 'doom-' or '+').
;;
;; Here are some additional functions/macros that will help you configure Doom.
;;
;; - `load!' for loading external *.el files relative to this one
;; - `use-package!' for configuring packages
;; - `after!' for running code after a package has loaded
;; - `add-load-path!' for adding directories to the `load-path', relative to
;;   this file. Emacs searches the `load-path' when you load packages with
;;   `require' or `use-package'.
;; - `map!' for binding new keys
;;
;; To get information about any of these functions/macros, move the cursor over
;; the highlighted symbol at press 'K' (non-evil users must press 'C-c c k').
;; This will open documentation for it, including demos of how they are used.
;; Alternatively, use `C-h o' to look up a symbol (functions, variables, faces,
;; etc).
;;
;; You can also try 'gd' (or 'C-c c d') to jump to their definition and see how
;; they are implemented.




(setq lsp-pyright-langserver-command "basedpyright")

(after! lsp-mode
  (setq lsp-enable-snippet nil
        lsp-completion-enable-additional-text-edit t))

(after! lsp-pyright
  (setq lsp-pyright-auto-import-completions t
        lsp-pyright-type-checking-mode "basic"
        lsp-pyright-auto-search-paths t)

  ;; basedpyright 1.28+ no longer accepts python.analysis.* settings.
  ;; lsp-pyright still sends that legacy namespace for several options.
  (lsp-register-custom-settings
   '(("basedpyright.analysis.autoImportCompletions"
      lsp-pyright-auto-import-completions t)
     ("basedpyright.analysis.autoSearchPaths"
      lsp-pyright-auto-search-paths t))))

;; Open-source Pyright/BasedPyright does not index every symbol exported by
;; third-party packages.  Supply Pydantic's public exports through Emacs's
;; standard completion-at-point API and insert the selected import with isort.
(defvar my/python-pydantic-symbol-cache (make-hash-table :test #'equal))

(defun my/python-pydantic-symbols ()
  "Return Pydantic's public symbols for the current Python environment."
  (when-let ((python
              (or (when-let ((root (locate-dominating-file
                                    default-directory ".venv/bin/python")))
                    (let ((venv-python
                           (expand-file-name ".venv/bin/python" root)))
                      (and (file-executable-p venv-python) venv-python)))
                  (+python-executable-find "python"))))
    (or (gethash python my/python-pydantic-symbol-cache)
        (with-temp-buffer
          (when (zerop
                 (call-process
                  python nil t nil "-c"
                  (concat "import pydantic\n"
                          "print('\\n'.join(sorted(pydantic.__all__)))")))
            (let ((symbols (split-string (buffer-string) "\n" t)))
              (puthash python symbols my/python-pydantic-symbol-cache)
              symbols))))))

(defun my/python-add-import-with-isort (module symbol)
  "Add `from MODULE import SYMBOL' to the current buffer using isort."
  (when-let ((isort (executable-find "isort")))
    (let ((source (current-buffer))
          (output (generate-new-buffer " *python-isort*"))
          (statement (format "from %s import %s" module symbol)))
      (unwind-protect
          (let ((status
                 (call-process-region
                  (point-min) (point-max) isort nil (list output t) nil
                  "-" "--add-import" statement)))
            (if (zerop status)
                (with-current-buffer source
                  (replace-buffer-contents output))
              (message "isort could not add `%s' (exit %s)" statement status)))
        (kill-buffer output)))))

(defun my/python-pydantic-completion-at-point ()
  "Complete Pydantic exports and automatically add the selected import."
  (when (and (derived-mode-p 'python-base-mode)
             (not (nth 8 (syntax-ppss))))
    (when-let ((bounds (bounds-of-thing-at-point 'symbol)))
      (list (car bounds)
            (cdr bounds)
            (my/python-pydantic-symbols)
            :annotation-function
            (lambda (_candidate) "  [pydantic auto-import]")
            :exclusive 'no
            :exit-function
            (lambda (candidate status)
              (when (eq status 'finished)
                (my/python-add-import-with-isort "pydantic" candidate)))))))

(defun my/python-prioritize-pydantic-completion ()
  "Keep Pydantic completion ahead of LSP completion in Python buffers."
  (when (derived-mode-p 'python-base-mode)
    ;; lsp-completion-mode prepends its CAPF after the major-mode hooks run.
    ;; Reinsert ours at the front; `:exclusive no' preserves the LSP fallback.
    (remove-hook 'completion-at-point-functions
                 #'my/python-pydantic-completion-at-point t)
    (add-hook 'completion-at-point-functions
              #'my/python-pydantic-completion-at-point nil t)))

(defun my/python-enable-company-completion ()
  "Enable Company and Pydantic completion for the current Python buffer."
  (require 'company)
  (my/python-prioritize-pydantic-completion)
  (company-mode 1))

(add-hook 'python-mode-hook #'my/python-enable-company-completion)
(add-hook 'python-ts-mode-hook #'my/python-enable-company-completion)
(add-hook 'lsp-completion-mode-hook
          #'my/python-prioritize-pydantic-completion)

;; 使用 key-chord 或者 evil 自带的设置
(setq evil-escape-key-sequence "fd")
(setq evil-escape-delay 0.23) ; 设置连按的时间间隔


(after! lsp-java
  ;; 开启 Gradle 项目自动导入
  (setq lsp-java-import-gradle-enabled t)
  ;; 如果你的 Gradle 很大，可以增加内存限制
  (setq lsp-java-vmargs
        '("-Xmx2G" "-XX:+UseG1GC" "-XX:+UseStringDeduplication"))
  ;; 自动构建项目
  (setq lsp-java-autobuild-enabled t))

(with-eval-after-load 'lsp-java
  ;; 定义一个清理函数
  (defun my/lsp-java-remove-release-suffix (orig-fun &rest args)
    "在执行原函数后，对结果进行后处理（如果原函数返回的是版本字符串或包含版本信息的列表）"
    (let ((result (apply orig-fun args)))
      (if (stringp result)
          (replace-regexp-in-string "\\.RELEASE" "" result)
        result)))

  ;; 如果 .RELEASE 是在参数里传入的，用 filter-args
  ;; 如果是拦截函数生成的 URL，用这个 around 增强
  (advice-add 'lsp-java-spring-initializr :around #'my/lsp-java-remove-release-suffix))

;;(after! tramp
;;  ;; 强行将远程服务器上 SDKMAN 的默认 Java 路径加入 TRAMP
;;  ;; 注意：请将下面的 "你的远程用户名" 替换为实际的用户名（如 root 或 ubuntu）
;;  (add-to-list 'tramp-remote-path "/root/.sdkman/candidates/java/current/bin")
;;
;;  ;; 如果你还用 SDKMAN 管理了 Maven 或 Gradle，也可以顺便加进来
;;  (add-to-list 'tramp-remote-path "/root/.sdkman/candidates/maven/current/bin")
;;  (add-to-list 'tramp-remote-path "/root/.sdkman/candidates/gradle/current/bin")
;;)


(after! tramp
  ;; 让 TRAMP 正确读取远程机器的环境变量 (特别是 SDKMAN 的 Java 路径)
  (add-to-list 'tramp-remote-path 'tramp-own-remote-path))


(setq enable-remote-dir-locals t)


;; 1. 先定义启动函数（放在外面或 inside after! 都可以）
(defun kotlin-lsp-server-start-fun (port)
  (list "kotlin-lsp" "--socket" (number-to-string port)))

;; 2. 确保在 lsp-mode 加载后再执行注册逻辑
(after! lsp-mode
  (add-to-list 'lsp-language-id-configuration '(kotlin-mode . "kotlin"))

  (lsp-register-client
   (make-lsp-client
    :new-connection (lsp-tcp-connection 'kotlin-lsp-server-start-fun)
    :activation-fn (lsp-activate-on "kotlin")
    :major-modes '(kotlin-mode)
    :priority 1  ; <--- 注意：如果你想优先用官方的，建议设为 1
    :server-id 'kotlin-jb-lsp)))


(use-package! treesit-auto
  :custom
  ;; 遇到没有语法库的情况时，弹窗询问是否下载（你也可以改成 t，让它静默自动下载）
  (treesit-auto-install 'prompt)
  :config
  ;; 自动将所有支持的语言后缀（如 .ts, .py）映射到对应的 -ts-mode
  (treesit-auto-add-to-auto-mode-alist 'all)
  ;; 全局启用 treesit-auto
  (global-treesit-auto-mode))



(use-package! combobulate
  :hook ((tsx-ts-mode
          typescript-ts-mode
          js-ts-mode
          html-ts-mode
          css-ts-mode
          python-ts-mode)
         . combobulate-mode))

(use-package! lsp-tailwindcss
  :after lsp-mode
  :init
  (setq lsp-tailwindcss-add-on-mode t)
  :config
  (setq lsp-tailwindcss-class-attributes
        ["class" "className"])

  (setq lsp-tailwindcss-experimental-class-regex
        ["clsx\\(([^)]*)\\)"
         "cn\\(([^)]*)\\)"
         "cva\\(([^)]*)\\)"]))

(add-hook 'css-mode-hook #'rainbow-mode)


(after! lsp-tailwindcss
  (setq lsp-tailwindcss-server-command
        '("tailwindcss-language-server" "--stdio")))

(use-package! visual-fill-column
  :commands visual-fill-column-mode
  :config
  (advice-add #'text-scale-adjust :after #'visual-fill-column-adjust))

(use-package! nov
  :mode ("\\.epub\\'" . nov-mode)
  :hook (nov-mode . my/nov-reading-setup)
  :config
  ;; Let visual-line-mode wrap text as the reading window is resized.
  (setq nov-text-width t
        nov-variable-pitch t)

  (defun my/nov-reading-setup ()
    "Use a centered reading column and buffer-local fonts for EPUBs."
    (setq-local visual-fill-column-width 90
                visual-fill-column-center-text t
                line-spacing 0.25)
    ;; Emacs 29+ uses shr-text for prose, leaving code in a monospace face.
    (face-remap-add-relative 'shr-text
                             :family "Noto Serif CJK SC" :height 1.15)
    (face-remap-add-relative 'shr-code
                             :family "Liberation Mono")
    (display-line-numbers-mode -1)
    (hl-line-mode -1)
    (visual-line-mode 1)
    (visual-fill-column-mode 1)))
