;;; signal-msg.el --- Send Signal messages from GNU Emacs using signal-cli


;;; Commentary:

;; This pakcages sends Signal messages using signal-cli command line
;; client.

;; https://github.com/mrkrd/signal-msg
;; https://github.com/airwoodix/signal-msg

;;; Code:


(require 'json)

(defcustom signal-msg-phone-number nil
  "Signal phone number with plus sign and the country code.")

(defcustom signal-msg-data-root
  (file-name-concat (or (getenv "XDG_DATA_HOME")
                        (expand-file-name "~/.local/share"))
                    "signal-cli" "data")
  "Signal CLI data directory.")


(defun signal-msg--datapath-from-phone-number (number)
  "Search accounts.json for an entry with the given phone NUMBER
  and return the corresponding data path."
  (let* ((accounts-file
          (file-name-concat signal-msg-data-root "accounts.json"))
         (data (json-read-file accounts-file))
         (accounts (alist-get 'accounts data)))
    (alist-get
     'path
     (car
      (seq-filter
       (lambda (a)
         (string-equal (alist-get 'number a) number))
       accounts)))))

(defun signal-msg--fetch-contacts ()
  "Fetch contacts. Return an assoc list of labels to phone numbers."
  (let* ((data-dir
          (concat
           (signal-msg--datapath-from-phone-number
            signal-msg-phone-number)
           ".d"))
         (db-path
          (file-name-concat signal-msg-data-root
                            data-dir
                            "account.db"))
         (db (sqlite-open db-path))
         (data (sqlite-select db "
SELECT
  number,given_name,family_name
FROM recipient
WHERE number IS NOT NULL AND given_name IS NOT NULL AND family_name IS NOT NULL
ORDER BY family_name
")))
    (mapcar
     (lambda (c)
       (cons
        (concat (string-join (cdr c) " ") " (" (car c) ")") (car c)))
     data)))


(defvar signal-msg-mode-map
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd "C-c C-c") 'signal-msg-send)
    (define-key map (kbd "C-c C-k") 'signal-msg-cancel)
    map)
  "Keymap for `signal-msg-mode'.")


(define-derived-mode
 signal-msg-mode text-mode "Signal" "Signal Message Mode")


(defun signal-msg-send ()
  (interactive)
  (let ((exit-code
         (call-process-region (point-min) (point-max) "signal-cli"
                              nil ; delete
                              nil ; buffer
                              nil ; display
                              "send"
                              "--message-from-stdin"
                              signal-msg-dest-number)))
    (if (= exit-code 0)
        (kill-buffer)
      (warn
       (format "Something went wrong. signal-cli returned %d"
               exit-code)))))


(defun signal-msg-cancel ()
  (interactive)
  (when (y-or-n-p "Cancel? ")
    (kill-buffer)))

(defun signal-msg-new-message ()
  (interactive)
  (let* ((labels-and-numbers (signal-msg--fetch-contacts))
         (label
          (completing-read "Signal Contact: " labels-and-numbers
                           nil
                           t))
         (number (cdr (assoc-string label labels-and-numbers)))
         (buf-name (format "*New Signal message to %s*" label))
         (buffer (generate-new-buffer buf-name)))
    (switch-to-buffer buffer)
    (signal-msg-mode)
    (turn-off-auto-fill)
    (visual-line-mode 1)
    (setq-local signal-msg-dest-number number)))

(provide 'signal-msg)

;;; signal-msg.el ends here
