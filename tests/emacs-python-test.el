;;; emacs-python-test.el --- Test the Python and JSON setup -*- lexical-binding: t; -*-

;;; Commentary:

;; Check how config.org sets up Python buffers: which language server Eglot
;; starts, which Flycheck checkers run, and which files Projectile indexes.
;; Also check which Flycheck checkers run in JSON buffers, since one of them
;; needs a Python interpreter.
;; Loading all of config.org would install packages, so this evaluates only the
;; forms for these features, against the package sources that Elpaca cloned.
;;
;; The tools are fake executables in a temporary directory, so the result does
;; not depend on what is installed.  They all fail, which is how Flycheck finds
;; out that a Python interpreter does not have the flake8 and pylint modules.

;;; Code:

(require 'cl-lib)
(require 'ert)
(require 'use-package)

(defconst ejb-test/emacs-directory
  (expand-file-name "../dotfiles/emacs.d/"
                    (file-name-directory (or load-file-name buffer-file-name)))
  "The Emacs directory in this repository.")

;; Packages write their state here.  Keep that away from the real one.
(setq user-emacs-directory
      (file-name-as-directory (make-temp-file "ejb-test-emacs-" t)))
(add-hook 'kill-emacs-hook
          (lambda () (delete-directory user-emacs-directory t)))

(dolist (package '("dash" "flycheck" "projectile"))
  (add-to-list 'load-path
               (expand-file-name (concat "elpaca/sources/" package)
                                 ejb-test/emacs-directory)))

(require 'dash)
(require 'eglot)
(require 'flycheck)
(require 'projectile)

(defun ejb-test/read-form (regexp)
  "Return the first top-level form in config.org that matches REGEXP, or nil."
  (with-temp-buffer
    (insert-file-contents
     (expand-file-name "config.org" ejb-test/emacs-directory))
    (when (re-search-forward (concat "^" regexp) nil t)
      (goto-char (match-beginning 0))
      (read (current-buffer)))))

(defun ejb-test/package-form (package)
  "Return the `use-package' form for PACKAGE, or nil."
  (ejb-test/read-form (format "(use-package %s$" (regexp-quote package))))

(defun ejb-test/without-keywords (form keywords)
  "Return the `use-package' FORM without the sections named in KEYWORDS."
  (let (skip)
    (cl-remove-if (lambda (item)
                    (when (keywordp item)
                      (setq skip (memq item keywords)))
                    skip)
                  form)))

;; config.org installs this package only if Emacs has no tree-sitter, so define
;; the part that the configuration needs.
(define-derived-mode jsonian-mode js-json-mode "JSON"
  "Stand-in for the mode from the jsonian package.")
(dolist (checker '(json-python-json json-jq))
  (flycheck-add-mode checker 'jsonian-mode))

(defun ejb-test/load-forms ()
  "Evaluate the parts of config.org that these tests cover."
  (dolist (name '("ejb/conditional-prepend" "ejb/projectile-root-qchem"
                  "ejb/pyright"))
    (when-let* ((form (ejb-test/read-form
                       (format "(def\\(?:un\\|var\\) %s\\_>" name))))
      (eval form t)))
  ;; Report errors in the forms, and do not turn them into warnings.
  (let ((use-package-expand-minimally t))
    (dolist (package '("projectile" "eglot" "flycheck" "python"))
      ;; :ensure would install packages.  :init turns on global modes, and
      ;; Projectile then searches the home directory for projects.
      (eval (ejb-test/without-keywords (ejb-test/package-form package)
                                       '(:ensure :init))
            t))
    ;; This one is inside another form.
    (eval (ejb-test/without-keywords
           (ejb-test/read-form " *(use-package jsonian$") '(:ensure :init))
          t)))

(defmacro ejb-test/with-tools (tools &rest body)
  "Run BODY in a new directory where only TOOLS are on variable `exec-path'."
  (declare (indent 1))
  `(let* ((dir (file-name-as-directory (make-temp-file "ejb-test-" t)))
          (bin (expand-file-name "bin/" dir))
          (default-directory dir)
          (exec-path (list bin)))
     (unwind-protect
         (progn
           (make-directory bin)
           (dolist (tool ,tools)
             (let ((file (expand-file-name tool bin)))
               (write-region "#!/bin/sh\nexit 1\n" nil file nil 'silent)
               (set-file-modes file #o755)))
           ,@body)
       (delete-directory dir t))))

(defun ejb-test/checkers (mode managed &optional text)
  "Return the checkers that run, in order, in a new buffer in MODE.
MANAGED is non-nil if Eglot has a language server for the buffer.  TEXT is
the content of the buffer, which is empty by default."
  (cl-letf (((symbol-function 'eglot-managed-p) (lambda () managed))
            ((symbol-function 'eglot-flymake-backend) #'ignore)
            ;; Do not start a check, only find out which ones would run.
            ((symbol-function 'flycheck-buffer) #'ignore)
            ((symbol-function 'flycheck-buffer-deferred) #'ignore))
    (with-temp-buffer
      (setq buffer-file-name (expand-file-name "new"))
      (unwind-protect
          (progn
            (insert (or text ""))
            (set-buffer-modified-p nil)
            (funcall mode)
            (flycheck-mode 1)
            (when managed
              (flycheck-eglot-mode 1))
            (cl-loop for checker = (flycheck-get-checker-for-buffer)
                     then (flycheck-get-next-checker-for-buffer checker)
                     while checker collect checker))
        (set-buffer-modified-p nil)
        (setq buffer-file-name nil)))))

(defun ejb-test/server (mode)
  "Return the command of the language server that Eglot starts for MODE."
  (with-temp-buffer
    (setq buffer-file-name (expand-file-name "new.py"))
    (unwind-protect
        (progn
          (delay-mode-hooks (funcall mode))
          (let ((command (nth 3 (eglot--guess-contact))))
            (cons (file-name-nondirectory (car command)) (cdr command))))
      (set-buffer-modified-p nil)
      (setq buffer-file-name nil))))

(ejb-test/load-forms)

(ert-deftest ejb-test/eglot-starts-ty ()
  "Eglot starts ty even if it finds a server that it likes better."
  (ejb-test/with-tools '("basedpyright-langserver" "pylsp" "ty")
    (should (equal (ejb-test/server 'python-mode) '("ty" "server")))))

(ert-deftest ejb-test/eglot-is-built-in ()
  "Eglot comes with Emacs, because the latest one needs newer core packages."
  (let ((ensure (plist-member (cddr (ejb-test/package-form "eglot")) :ensure)))
    (should ensure)
    (should-not (cadr ensure))))

(ert-deftest ejb-test/language-server-then-ruff ()
  "Flycheck shows the diagnostics from the language server, then from ruff."
  (ejb-test/with-tools '("python" "python3" "ruff" "ty")
    (should (equal (ejb-test/checkers 'python-mode t)
                   '(eglot-check python-ruff)))))

(ert-deftest ejb-test/ruff-without-language-server ()
  "Ruff finds syntax errors, so the bytecode compiler does not run too."
  (ejb-test/with-tools '("python" "python3" "ruff")
    (should (equal (ejb-test/checkers 'python-mode nil) '(python-ruff)))))

(ert-deftest ejb-test/ruff-without-python ()
  "Ruff runs on a machine that has no Python interpreter."
  (ejb-test/with-tools '("ruff")
    (should (equal (ejb-test/checkers 'python-mode nil) '(python-ruff)))))

(ert-deftest ejb-test/only-python ()
  "The bytecode compiler is the fallback if there is nothing else."
  (ejb-test/with-tools '("python" "python3")
    (should (equal (ejb-test/checkers 'python-mode nil)
                   '(python-pycompile)))))

(ert-deftest ejb-test/json-without-python ()
  "JSON checking uses jq on a machine that has no Python interpreter."
  (ejb-test/with-tools '("jq")
    (should (equal (ejb-test/checkers 'jsonian-mode nil "{}") '(json-jq)))))

(ert-deftest ejb-test/json-empty-buffer ()
  "An empty JSON buffer opens without an error."
  (ejb-test/with-tools '("jq" "python" "python3")
    (should (equal (ejb-test/checkers 'jsonian-mode nil) '(json-jq)))))

(ert-deftest ejb-test/json-with-python ()
  "JSON checking uses Python first, then jq."
  (ejb-test/with-tools '("jq" "python" "python3")
    (should (equal (ejb-test/checkers 'jsonian-mode nil "{}")
                   '(json-python-json json-jq)))))

(ert-deftest ejb-test/projectile-skips-generated-directories ()
  "Projectile indexes the sources, but not environments and caches."
  (ejb-test/with-tools nil
    (let ((projectile-enable-caching nil)
          (inhibit-message t))
      (dolist (file '("pyproject.toml" "src/a.py"
                      ".hypothesis/a" ".mypy_cache/a" ".pixi/envs/a.py"
                      ".pytest_cache/a" ".ruff_cache/a" ".venv/lib/a.py"
                      "build/a.py" "htmlcov/a.html" "src/__pycache__/a.py"
                      "sub/.pixi/a.py"))
        (make-directory (file-name-directory (expand-file-name file)) t)
        (write-region "" nil file nil 'silent))
      (should (equal (sort (projectile-dir-files dir) #'string<)
                     '("pyproject.toml" "src/a.py"))))))

;;; emacs-python-test.el ends here
