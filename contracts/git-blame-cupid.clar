;; git-blame-cupid.clar
;; Identifies likely caretakers by commit scent
;; Tracks developer contributions and suggests maintainers for orphaned files

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-invalid-file (err u101))
(define-constant err-invalid-contribution (err u102))
(define-constant err-no-contributions (err u103))
(define-constant err-file-not-found (err u104))
(define-constant err-unauthorized (err u105))

;; Data Variables
(define-data-var total-files uint u0)
(define-data-var total-contributions uint u0)
(define-data-var recency-weight uint u70) ;; 70% weight for recent contributions
(define-data-var frequency-weight uint u30) ;; 30% weight for frequency

;; Data Maps

;; Track contributions by developer and file
;; Key: {developer: principal, file-path: string-ascii}
;; Value: {commit-count: uint, last-commit-block: uint, total-lines: uint}
(define-map contributions
  {developer: principal, file-path: (string-ascii 256)}
  {commit-count: uint, last-commit-block: uint, total-lines: uint}
)

;; Track file metadata
;; Key: file-path
;; Value: {total-commits: uint, unique-contributors: uint, is-active: bool}
(define-map files
  (string-ascii 256)
  {total-commits: uint, unique-contributors: uint, is-active: bool}
)

;; Track developer statistics
;; Key: developer principal
;; Value: {total-contributions: uint, files-maintained: uint, last-active: uint}
(define-map developer-stats
  principal
  {total-contributions: uint, files-maintained: uint, last-active: uint}
)

;; Track maintainer assignments
;; Key: file-path
;; Value: {maintainer: principal, assigned-block: uint, score: uint}
(define-map maintainer-assignments
  (string-ascii 256)
  {maintainer: principal, assigned-block: uint, score: uint}
)

;; Read-only functions

(define-read-only (get-contribution (developer principal) (file-path (string-ascii 256)))
  (ok (map-get? contributions {developer: developer, file-path: file-path}))
)

(define-read-only (get-file-info (file-path (string-ascii 256)))
  (ok (map-get? files file-path))
)

(define-read-only (get-developer-stats (developer principal))
  (ok (map-get? developer-stats developer))
)

(define-read-only (get-maintainer (file-path (string-ascii 256)))
  (ok (map-get? maintainer-assignments file-path))
)

(define-read-only (get-total-files)
  (ok (var-get total-files))
)

(define-read-only (get-total-contributions)
  (ok (var-get total-contributions))
)

(define-read-only (get-recency-weight)
  (ok (var-get recency-weight))
)

(define-read-only (get-frequency-weight)
  (ok (var-get frequency-weight))
)

;; Calculate ownership score for a developer on a specific file
(define-read-only (calculate-ownership-score (developer principal) (file-path (string-ascii 256)))
  (let (
    (contribution-data (map-get? contributions {developer: developer, file-path: file-path}))
  )
    (match contribution-data
      contribution
      (let (
        (commit-count (get commit-count contribution))
        (last-commit (get last-commit-block contribution))
        (current-block stacks-block-height)
        (blocks-since-last (* u1 (if (> current-block last-commit) (- current-block last-commit) u0)))
        (recency-score (if (> blocks-since-last u0)
                         (/ (* u1000 u10000) (+ blocks-since-last u1))
                         u10000))
        (frequency-score (* commit-count u100))
        (weighted-recency (/ (* recency-score (var-get recency-weight)) u100))
        (weighted-frequency (/ (* frequency-score (var-get frequency-weight)) u100))
        (total-score (+ weighted-recency weighted-frequency))
      )
        (ok total-score)
      )
      (err err-no-contributions)
    )
  )
)

;; Public functions

;; Record a contribution (commit) to a file
(define-public (record-contribution (file-path (string-ascii 256)) (lines-changed uint))
  (let (
    (developer tx-sender)
    (current-contribution (default-to 
      {commit-count: u0, last-commit-block: u0, total-lines: u0}
      (map-get? contributions {developer: developer, file-path: file-path})
    ))
    (current-file (default-to
      {total-commits: u0, unique-contributors: u0, is-active: true}
      (map-get? files file-path)
    ))
    (current-dev-stats (default-to
      {total-contributions: u0, files-maintained: u0, last-active: u0}
      (map-get? developer-stats developer)
    ))
    (is-new-contributor (is-eq (get commit-count current-contribution) u0))
  )
    ;; Validate input
    (asserts! (> lines-changed u0) err-invalid-contribution)
    (asserts! (> (len file-path) u0) err-invalid-file)
    
    ;; Update contribution data
    (map-set contributions
      {developer: developer, file-path: file-path}
      {
        commit-count: (+ (get commit-count current-contribution) u1),
        last-commit-block: stacks-block-height,
        total-lines: (+ (get total-lines current-contribution) lines-changed)
      }
    )
    
    ;; Update file metadata
    (map-set files file-path
      {
        total-commits: (+ (get total-commits current-file) u1),
        unique-contributors: (if is-new-contributor 
                              (+ (get unique-contributors current-file) u1)
                              (get unique-contributors current-file)),
        is-active: true
      }
    )
    
    ;; Update developer stats
    (map-set developer-stats developer
      {
        total-contributions: (+ (get total-contributions current-dev-stats) u1),
        files-maintained: (get files-maintained current-dev-stats),
        last-active: stacks-block-height
      }
    )
    
    ;; Update totals
    (var-set total-contributions (+ (var-get total-contributions) u1))
    (if is-new-contributor
      (if (is-eq (get total-commits current-file) u0)
        (var-set total-files (+ (var-get total-files) u1))
        true
      )
      true
    )
    
    (ok true)
  )
)

;; Assign a maintainer to a file based on calculated scores
(define-public (assign-maintainer (file-path (string-ascii 256)) (developer principal))
  (let (
    (file-info (map-get? files file-path))
    (score-result (calculate-ownership-score developer file-path))
  )
    ;; Validate file exists
    (asserts! (is-some file-info) err-file-not-found)
    
    ;; Get the score
    (match score-result
      score
      (begin
        ;; Update maintainer assignment
        (map-set maintainer-assignments file-path
          {
            maintainer: developer,
            assigned-block: stacks-block-height,
            score: score
          }
        )
        
        ;; Update developer stats
        (let (
          (dev-stats (default-to
            {total-contributions: u0, files-maintained: u0, last-active: u0}
            (map-get? developer-stats developer)
          ))
        )
          (map-set developer-stats developer
            {
              total-contributions: (get total-contributions dev-stats),
              files-maintained: (+ (get files-maintained dev-stats) u1),
              last-active: stacks-block-height
            }
          )
        )
        
        (ok true)
      )
      error-val
      error-val
    )
  )
)

;; Mark a file as inactive (orphaned)
(define-public (mark-file-orphaned (file-path (string-ascii 256)))
  (let (
    (file-info (unwrap! (map-get? files file-path) err-file-not-found))
  )
    (map-set files file-path
      {
        total-commits: (get total-commits file-info),
        unique-contributors: (get unique-contributors file-info),
        is-active: false
      }
    )
    (ok true)
  )
)

;; Update scoring weights (owner only)
(define-public (update-weights (new-recency-weight uint) (new-frequency-weight uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (+ new-recency-weight new-frequency-weight) u100) err-invalid-contribution)
    
    (var-set recency-weight new-recency-weight)
    (var-set frequency-weight new-frequency-weight)
    
    (ok true)
  )
)

;; title: git-blame-cupid
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

