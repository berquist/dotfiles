;;; emacs-tty-colors-test.el --- Test the per-terminal color table -*- lexical-binding: t; -*-

;;; Commentary:

;; Check that config.org makes Emacs keep one color table for each terminal.
;; Otherwise, a frame on a terminal with a different number of colors breaks
;; the colors of all other terminal frames.  Loading all of config.org would
;; install packages, so this evaluates only the forms for this feature.
;;
;; Run this without COLORTERM in the environment.  Emacs reads that variable
;; when it opens a terminal, and "truecolor" gives all terminals the same
;; number of colors, which hides the bug.

;;; Code:

(require 'ert)

(defconst ejb-test/config-file
  (expand-file-name "../dotfiles/emacs.d/config.org"
                    (file-name-directory (or load-file-name buffer-file-name)))
  "The literate configuration that has the code under test.")

(defun ejb-test/load-forms ()
  "Evaluate the top-level forms that define and register the color tables."
  (with-temp-buffer
    (insert-file-contents ejb-test/config-file)
    (while (re-search-forward "^(.*ejb/.*tty-color" nil t)
      (goto-char (match-beginning 0))
      (eval (read (current-buffer)) t))))

(defun ejb-test/open-frame (type)
  "Open a frame on a new pseudoterminal with terminal type TYPE.
The process that holds the pseudoterminal is a frame parameter."
  (let ((proc (make-process :name "ejb-test-tty" :command '("sleep" "60")
                            :connection-type 'pty :noquery t
                            :filter #'ignore)))
    (set-process-window-size proc 24 80)
    (make-frame `((window-system . nil)
                  (tty . ,(process-tty-name proc))
                  (tty-type . ,type)
                  (ejb-test/process . ,proc)))))

(defun ejb-test/close-frame (frame)
  "Delete FRAME, its terminal, and the process that holds the terminal."
  (let ((proc (frame-parameter frame 'ejb-test/process)))
    (delete-terminal (frame-terminal frame) t)
    (delete-process proc)))

(defmacro ejb-test/with-frame (var type &rest body)
  "Bind VAR to a frame on a new terminal of type TYPE while running BODY."
  (declare (indent 2))
  `(let ((,var (ejb-test/open-frame ,type)))
     (unwind-protect
         (progn ,@body)
       (ejb-test/close-frame ,var))))

(defun ejb-test/color-index (frame)
  "Return the number that Emacs sends to the terminal of FRAME for a color.
The color is that of keywords in the wombat2 theme."
  (nth 1 (tty-color-desc "#8ac6f2" frame)))

(ejb-test/load-forms)

(ert-deftest ejb-test/24-bit-frame-keeps-256-colors ()
  "A 24-bit frame does not change the colors of a 256-color frame."
  (ejb-test/with-frame old "tmux-256color"
    (should (= (display-color-cells old) 256))
    (should (= (ejb-test/color-index old) 117))
    (ejb-test/with-frame new "tmux-direct"
      (should (= (display-color-cells new) 16777216))
      (should (= (ejb-test/color-index new) #x8ac6f2))
      (should (= (ejb-test/color-index old) 117)))
    ;; The table must also be correct after the other frame is gone.
    (should (= (ejb-test/color-index old) 117))))

(ert-deftest ejb-test/8-color-frame-keeps-256-colors ()
  "An 8-color frame does not change the colors of a 256-color frame."
  (ejb-test/with-frame old "tmux-256color"
    (should (= (ejb-test/color-index old) 117))
    (ejb-test/with-frame new "screen"
      (should (= (display-color-cells new) 8))
      (should (< (ejb-test/color-index new) 8))
      (should (= (ejb-test/color-index old) 117)))))

;;; emacs-tty-colors-test.el ends here
