;;; emacs-ssh-auth-sock-test.el --- Test the agent socket refresh -*- lexical-binding: t; -*-

;;; Commentary:

;; Check that config.org makes the Emacs daemon take SSH_AUTH_SOCK from each
;; emacsclient that opens a frame.  Loading all of config.org would install
;; packages, so this evaluates only the forms for this feature.

;;; Code:

(require 'ert)

(defconst ejb-test/config-file
  (expand-file-name "../dotfiles/emacs.d/config.org"
                    (file-name-directory (or load-file-name buffer-file-name)))
  "The literate configuration that has the code under test.")

(defun ejb-test/load-forms ()
  "Evaluate the top-level forms that define and register the refresh."
  (with-temp-buffer
    (insert-file-contents ejb-test/config-file)
    (while (re-search-forward "^(.*ejb/refresh-ssh-auth-sock" nil t)
      (goto-char (match-beginning 0))
      (eval (read (current-buffer)) t))))

(defun ejb-test/socket-after-frame (daemon client)
  "Return SSH_AUTH_SOCK in the daemon after a client opens a frame.
DAEMON and CLIENT are the initial values in each, or nil if unset."
  (let ((process-environment (copy-sequence process-environment))
        (old (frame-parameter nil 'environment)))
    (setenv "SSH_AUTH_SOCK" daemon)
    (unwind-protect
        (progn
          ;; This is where server.el keeps the environment of the client.
          (set-frame-parameter
           nil 'environment
           (cons "TERM=dumb"
                 (and client (list (concat "SSH_AUTH_SOCK=" client)))))
          (run-hooks 'server-after-make-frame-hook)
          (getenv "SSH_AUTH_SOCK"))
      (set-frame-parameter nil 'environment old))))

(defmacro ejb-test/with-socket (var &rest body)
  "Bind VAR to the path of a live socket while running BODY."
  (declare (indent 1))
  `(let* ((dir (make-temp-file "ejb-test-" t))
          (,var (expand-file-name "agent" dir))
          (proc (make-network-process :name "ejb-test-agent" :server t
                                      :family 'local :service ,var)))
     (unwind-protect
         (progn ,@body)
       (delete-process proc)
       (delete-directory dir t))))

(ejb-test/load-forms)

(ert-deftest ejb-test/unset-socket-is-set ()
  "A daemon without a socket gets that of the client."
  (ejb-test/with-socket live
    (should (equal (ejb-test/socket-after-frame nil live) live))))

(ert-deftest ejb-test/stale-socket-is-replaced ()
  "A daemon with a stale socket gets that of the client."
  (ejb-test/with-socket live
    (should (equal (ejb-test/socket-after-frame "/nonexistent/old" live)
                   live))))

(ert-deftest ejb-test/dead-client-socket-is-ignored ()
  "A client with a stale socket does not change the daemon."
  (ejb-test/with-socket live
    (should (equal (ejb-test/socket-after-frame live "/nonexistent/new")
                   live))))

(ert-deftest ejb-test/client-without-socket-is-ignored ()
  "A client without a socket does not change the daemon."
  (ejb-test/with-socket live
    (should (equal (ejb-test/socket-after-frame live nil) live))))

;;; emacs-ssh-auth-sock-test.el ends here
