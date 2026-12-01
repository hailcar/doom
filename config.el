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
(setq org-directory (expand-file-name "~/Documents/Org/")
      org-roam-directory (file-truename (expand-file-name "roam/" org-directory))
      org-roam-dailies-directory "daily/")

(after! org
  ;; Doom's default refile targets already use the Agenda file list.
  (when (listp org-agenda-files)
    (add-to-list 'org-agenda-files org-directory t)
    (add-to-list 'org-agenda-files (expand-file-name "projects/" org-roam-directory) t))
  (setf (alist-get "t" org-capture-templates nil nil #'equal)
        '("Inbox 任务" entry (file+headline +org-capture-todo-file "Inbox")
          "* TODO %?\n%U\n%i\n%a")))

(after! org-agenda
  (setf (alist-get "P" org-agenda-custom-commands nil nil #'equal)
        '("项目与 Inbox"
          ((agenda "")
           (tags-todo "+next"
                      ((org-agenda-overriding-header "下一步行动")))
           (alltodo ""
                    ((org-agenda-files (list (expand-file-name +org-capture-todo-file org-directory)))
                     (org-agenda-overriding-header "Inbox 待办")))
           (tags-todo (format "+project|+TODO=\"WAIT\"|+FILE=%S"
                              (file-truename (expand-file-name +org-capture-projects-file org-directory)))
                      ((org-agenda-overriding-header "项目待办与等待项")))))))

(defun my/org-merge-capture-templates (templates existing)
  "Replace the matching keys in EXISTING with TEMPLATES."
  (append templates (seq-remove (lambda (entry) (assoc (car entry) templates)) existing)))

(defun my/org-roam-capture-file (node)
  "Choose the path for a new Roam NODE."
  (let* ((directory (expand-file-name (org-capture-get :my/roam-directory)
                                      org-roam-directory))
         (timestamp (string-trim (org-capture-fill-template "%<%Y%m%d%H%M%S>")))
         ;; Leave space for a collision suffix even with a long Unicode title.
         (slug (string-limit (org-roam-node-slug node) 48))
         (stem (expand-file-name (concat timestamp "-" (if (string-empty-p slug) "note" slug))
                                 directory))
         (file (concat stem ".org")))
    (make-directory directory t)
    (if (or (file-exists-p file) (file-symlink-p file) (org-find-base-buffer-visiting file))
        (concat stem "-" (org-roam-node-id node) ".org")
      file)))

(defun my/org-roam-note-template (key description directory body &optional tag)
  "Build a Roam capture template.  TAG marks a structured new-node template."
  (list key description 'plain body
        :target '(file "${my/org-roam-capture-file}")
        :my/roam-directory directory
        :my/roam-tag tag
        :unnarrowed t))

(defun my/org-roam-write-note-header-h ()
  "Insert file metadata for a newly captured note after Org-roam creates its ID."
  (when (and (org-capture-get :my/roam-directory)
             (org-roam-capture--get :new-file))
    ;; Writing the title directly keeps text like %CPU out of template expansion.
    (let ((title (org-roam-node-title org-roam-capture--node))
          (tag (org-capture-get :my/roam-tag)))
      (save-excursion
        (org-roam-end-of-meta-data 'drawers)
        (insert "#+title: " title "\n")
        (when tag
          (insert "#+filetags: :" tag ":\n"))
        (when (equal tag "project")
          (insert "#+category: " title "\n"))
        (insert "\n")))))

(defun my/org-roam-require-new-note-h ()
  "Prevent structured capture templates from appending to existing nodes."
  (when (and (org-capture-get :my/roam-tag)
             (org-capture-get :original-buffer)
             (org-roam-node-file org-roam-capture--node))
    (user-error "请使用 org-roam-node-find 打开已有节点，结构化模板用于新建节点"))
  nil)

(after! org-roam
  (let* ((templates (expand-file-name "templates/org-roam/" doom-user-dir))
         (source (list 'file (expand-file-name "source.org" templates))))
    (setq org-roam-capture-templates
          (my/org-merge-capture-templates
           (list
            (my/org-roam-note-template "d" "随手记" "notes/" "%?")
            (my/org-roam-note-template "p" "项目" "projects/"
                                      (list 'file (expand-file-name "project.org" templates)) "project")
            (my/org-roam-note-template "r" "读书笔记" "reading/" source "reading")
            (my/org-roam-note-template "m" "会议纪要" "meetings/"
                                      "时间：%U\n参会人：%^{参会人}\n\n* 讨论\n%?\n\n* 决定\n\n* 行动项\n- [ ] "
                                      "meeting")
            (my/org-roam-note-template "s" "来源笔记" "sources/" source "source")
            (my/org-roam-note-template "k" "概念笔记" "concepts/"
                                      (list 'file (expand-file-name "concept.org" templates)) "concept")
            (my/org-roam-note-template "h" "主题索引" "hubs/"
                                      (list 'file (expand-file-name "hub.org" templates)) "hub"))
           org-roam-capture-templates)))
  (add-hook 'org-roam-capture-new-node-hook #'my/org-roam-write-note-header-h)
  (add-hook 'org-roam-capture-preface-hook #'my/org-roam-require-new-note-h))

(defconst my/org-roam-daily-file-template "%<%Y-%m-%d>.org"
  "The file path template for an Org-roam daily note.")

(defun my/org-roam-prepare-daily-h ()
  "Create the daily directory on demand and leave existing files as-is on visits."
  (when (org-capture-get :my/daily)
    (make-directory org-roam-directory t)
    ;; Goto uses capture targeting but does not set :original-buffer.
    (unless (org-capture-get :original-buffer)
      (org-capture-put :template nil)
      (let ((file (expand-file-name (string-trim (org-capture-fill-template my/org-roam-daily-file-template))
                                    org-roam-directory)))
        (when (or (file-exists-p file) (org-find-base-buffer-visiting file))
          (set-buffer (org-capture-target-buffer file))
          (widen)
          (goto-char (point-min))
          (or (org-id-get) (org-roam-node-id org-roam-capture--node)))))))

(after! org-roam-dailies
  (let* ((daily-head (concat "#+title: %<%Y-%m-%d>\n#+filetags: :daily:\n\n"
                             "* 今日重点\n\n* 记录\n\n* 今天学到的\n\n* 待整理\n"))
         (log-target (list 'file+head+olp my/org-roam-daily-file-template daily-head '("记录")))
         (review-target (list 'file+head+olp my/org-roam-daily-file-template daily-head '("每周回顾"))))
    (setq org-roam-dailies-capture-templates
          (my/org-merge-capture-templates
           `(("d" "当天记录" entry "* %<%H:%M> %?"
              :target ,log-target :my/daily t :unnarrowed t)
             ("m" "短会" entry "* %<%H:%M> %^{主题} :meeting:\n%?"
              :target ,log-target :my/daily t :unnarrowed t)
             ("w" "每周回顾" entry
              (file ,(expand-file-name "templates/org-roam/weekly-review.org" doom-user-dir))
              :target ,review-target :my/daily t :unnarrowed t))
           org-roam-dailies-capture-templates)))
  ;; Dailies sets the capture time before this hook resolves the path.
  (add-hook 'org-roam-capture-preface-hook #'my/org-roam-prepare-daily-h 10))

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




(after! lsp-mode
  (setq-default lsp-enable-snippet nil
                lsp-completion-enable-additional-text-edit t)
  (require 'lsp-python-ty)
  (require 'lsp-ruff)
  ;; The bundled client sends empty lint rule lists, overriding project rules.
  ;; Register native Ruff with project-first settings and its own defaults.
  (lsp-register-client
   (make-lsp-client
    :new-connection (lsp-stdio-connection '("ruff" "server"))
    :activation-fn (lsp-activate-on "python")
    :server-id 'ruff
    :priority -2
    :add-on? t
    :multi-root t
    :initialization-options
    '(:settings (:configurationPreference "filesystemFirst" :logLevel "error"))))
  (lsp-register-custom-settings
   '(("ty.disableLanguageServices" nil t)
     ("ty.diagnosticMode" "openFilesOnly")
     ("ty.showSyntaxErrors" t t)
     ("ty.inlayHints.variableTypes" t t)
     ("ty.inlayHints.callArgumentNames" t t)
     ("ty.completions.autoImport" t t)
     ("ty.completions.completeFunctionParentheses" t t))))

(defun my/python-lsp-setup ()
  "Use ty for Python language services and Company for completion."
  (setq-local lsp-enabled-clients '(ty-ls ruff)
              lsp-enable-snippet t
              lsp-inlay-hint-enable t
              lsp-semantic-tokens-enable t
              lsp-eldoc-enable-hover t
              lsp-signature-auto-activate
              '(:on-trigger-char :after-completion :on-server-request)
              lsp-signature-render-documentation t
              lsp-enable-symbol-highlighting t
              lsp-enable-imenu t
              lsp-enable-folding t
              lsp-headerline-breadcrumb-enable nil
              lsp-modeline-code-actions-enable t
              lsp-modeline-diagnostics-enable t
              lsp-completion-show-detail t
              lsp-completion-show-kind t)
  (require 'company)
  (company-mode 1))

(add-hook 'python-mode-hook #'my/python-lsp-setup)
(add-hook 'python-ts-mode-hook #'my/python-lsp-setup)

(after! apheleia
  ;; Keep formatting independent of the LSP connection; respect project settings.
  (setf (alist-get 'python-mode apheleia-mode-alist) '(ruff-isort ruff)
        (alist-get 'python-ts-mode apheleia-mode-alist) '(ruff-isort ruff)))

(defun my/python-project-check ()
  "Check the entire Python project with ty in a compilation buffer."
  (interactive)
  (let ((default-directory
         (or (locate-dominating-file default-directory "pyproject.toml")
             (projectile-project-root)
             default-directory)))
    (compile "ty check --output-format concise")))

(after! python
  (map! :map python-base-mode-map
        :localleader
        (:prefix ("l" . "language")
         :desc "Check project with ty" "c" #'my/python-project-check
         :desc "Code actions" "a" #'lsp-execute-code-action
         :desc "Rename symbol" "r" #'lsp-rename
         :desc "Organize imports" "o" #'lsp-organize-imports
         :desc "Toggle inlay hints" "h" #'lsp-inlay-hints-mode)))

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


(after! treesit
  (setq treesit-auto-install-grammar 'ask))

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
