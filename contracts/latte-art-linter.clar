;; Latte Art Linter Contract
;; Fails builds if the foam looks like a 404
;; Validates latte art quality for deployment approval

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u200))
(define-constant err-poor-quality (err u201))
(define-constant err-invalid-score (err u202))
(define-constant err-pattern-not-found (err u203))
(define-constant err-build-blocked (err u204))
(define-constant err-validation-failed (err u205))

;; Quality thresholds
(define-constant min-quality-score u70) ;; Minimum score to pass
(define-constant excellent-score u90)   ;; Excellence threshold
(define-constant max-score u100)         ;; Perfect score

;; Pattern recognition constants
(define-constant pattern-404-penalty u50) ;; Major penalty for 404 pattern
(define-constant pattern-bonus u10)       ;; Bonus for recognized patterns

;; Data Variables
(define-data-var total-validations uint u0)
(define-data-var total-passes uint u0)
(define-data-var total-fails uint u0)
(define-data-var strict-mode bool false)

;; Data Maps
;; Track latte art submissions per developer
(define-map latte-submissions
    {developer: principal, submission-id: uint}
    {
        quality-score: uint,
        pattern-type: (string-ascii 20),
        block-height: uint,
        passed: bool,
        reviewer-notes: (string-ascii 50)
    }
)

;; Track developer latte art statistics
(define-map developer-art-stats
    principal
    {
        total-submissions: uint,
        passed-count: uint,
        failed-count: uint,
        average-score: uint,
        best-score: uint,
        current-streak: uint
    }
)

;; Track pattern recognition database
(define-map pattern-database
    (string-ascii 20)
    {
        appearance-count: uint,
        average-quality: uint,
        is-approved: bool
    }
)

;; Build approval status
(define-map build-status
    principal
    {
        approved: bool,
        last-validation: uint,
        current-score: uint
    }
)

;; Blocked patterns (e.g., "404")
(define-map blocked-patterns
    (string-ascii 20)
    bool
)

;; Read-only functions

;; Get developer's art statistics
(define-read-only (get-art-stats (developer principal))
    (ok (map-get? developer-art-stats developer))
)

;; Get specific submission details
(define-read-only (get-submission (developer principal) (submission-id uint))
    (ok (map-get? latte-submissions {developer: developer, submission-id: submission-id}))
)

;; Check if pattern is blocked
(define-read-only (is-pattern-blocked (pattern (string-ascii 20)))
    (ok (default-to false (map-get? blocked-patterns pattern)))
)

;; Get pattern database entry
(define-read-only (get-pattern-info (pattern (string-ascii 20)))
    (ok (map-get? pattern-database pattern))
)

;; Check if developer can deploy
(define-read-only (can-deploy)
    (let
        (
            (status (map-get? build-status tx-sender))
        )
        (ok (match status
            approval-data (get approved approval-data)
            false
        ))
    )
)

;; Get build status for developer
(define-read-only (get-build-status (developer principal))
    (ok (map-get? build-status developer))
)

;; Get system statistics
(define-read-only (get-system-stats)
    (ok {
        total-validations: (var-get total-validations),
        total-passes: (var-get total-passes),
        total-fails: (var-get total-fails),
        pass-rate: (calculate-pass-rate),
        strict-mode: (var-get strict-mode)
    })
)

;; Calculate pass rate
(define-read-only (calculate-pass-rate)
    (let
        (
            (total (var-get total-validations))
            (passes (var-get total-passes))
        )
        (if (is-eq total u0)
            u0
            (/ (* passes u100) total)
        )
    )
)

;; Public functions

;; Validate latte art and update build status
(define-public (validate-art (quality-score uint) (pattern-type (string-ascii 20)))
    (let
        (
            (developer tx-sender)
            (current-stats (default-to
                {total-submissions: u0, passed-count: u0, failed-count: u0, average-score: u0, best-score: u0, current-streak: u0}
                (map-get? developer-art-stats developer)
            ))
            (submission-id (get total-submissions current-stats))
            (is-blocked (default-to false (map-get? blocked-patterns pattern-type)))
            (adjusted-score (if is-blocked
                (if (> quality-score pattern-404-penalty)
                    (- quality-score pattern-404-penalty)
                    u0
                )
                quality-score
            ))
            (passes (>= adjusted-score min-quality-score))
        )
        ;; Validate score range
        (asserts! (<= quality-score max-score) err-invalid-score)
        
        ;; Check for blocked patterns (like 404)
        (asserts! (not is-blocked) err-build-blocked)
        
        ;; Record submission
        (map-set latte-submissions
            {developer: developer, submission-id: submission-id}
            {
                quality-score: adjusted-score,
                pattern-type: pattern-type,
                block-height: stacks-block-height,
                passed: passes,
                reviewer-notes: (if passes "Approved" "Quality too low")
            }
        )
        
        ;; Update developer statistics
        (update-developer-stats developer current-stats adjusted-score passes)
        
        ;; Update pattern database
        (update-pattern-database pattern-type quality-score passes)
        
        ;; Update build status
        (map-set build-status developer {
            approved: passes,
            last-validation: stacks-block-height,
            current-score: adjusted-score
        })
        
        ;; Update global counters
        (var-set total-validations (+ (var-get total-validations) u1))
        (if passes
            (var-set total-passes (+ (var-get total-passes) u1))
            (var-set total-fails (+ (var-get total-fails) u1))
        )
        
        (if passes
            (ok {approved: true, score: adjusted-score, message: "Build approved!"})
            (ok {approved: false, score: adjusted-score, message: "Quality too low"})
        )
    )
)

;; Update developer statistics
(define-private (update-developer-stats (developer principal) (current-stats (tuple (total-submissions uint) (passed-count uint) (failed-count uint) (average-score uint) (best-score uint) (current-streak uint))) (score uint) (passed bool))
    (let
        (
            (new-total (+ (get total-submissions current-stats) u1))
            (new-passed (if passed (+ (get passed-count current-stats) u1) (get passed-count current-stats)))
            (new-failed (if passed (get failed-count current-stats) (+ (get failed-count current-stats) u1)))
            (new-avg (/ (+ (* (get average-score current-stats) (get total-submissions current-stats)) score) new-total))
            (new-best (if (> score (get best-score current-stats)) score (get best-score current-stats)))
            (new-streak (if passed (+ (get current-streak current-stats) u1) u0))
        )
        (map-set developer-art-stats developer {
            total-submissions: new-total,
            passed-count: new-passed,
            failed-count: new-failed,
            average-score: new-avg,
            best-score: new-best,
            current-streak: new-streak
        })
    )
)

;; Update pattern database
(define-private (update-pattern-database (pattern (string-ascii 20)) (quality uint) (approved bool))
    (let
        (
            (current-data (default-to
                {appearance-count: u0, average-quality: u0, is-approved: false}
                (map-get? pattern-database pattern)
            ))
            (new-count (+ (get appearance-count current-data) u1))
            (new-avg (/ (+ (* (get average-quality current-data) (get appearance-count current-data)) quality) new-count))
        )
        (map-set pattern-database pattern {
            appearance-count: new-count,
            average-quality: new-avg,
            is-approved: approved
        })
    )
)

;; Block a pattern (admin only)
(define-public (block-pattern (pattern (string-ascii 20)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        (map-set blocked-patterns pattern true)
        (ok true)
    )
)

;; Unblock a pattern (admin only)
(define-public (unblock-pattern (pattern (string-ascii 20)))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        (map-set blocked-patterns pattern false)
        (ok true)
    )
)

;; Toggle strict mode (admin only)
(define-public (set-strict-mode (enabled bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        (var-set strict-mode enabled)
        (ok true)
    )
)

;; Override build approval (admin only, emergency use)
(define-public (override-approval (developer principal) (approved bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        (map-set build-status developer {
            approved: approved,
            last-validation: stacks-block-height,
            current-score: (if approved max-score u0)
        })
        (ok true)
    )
)

;; Initialize blocked patterns
(map-set blocked-patterns "404" true)
(map-set blocked-patterns "error" true)
(map-set blocked-patterns "broken" true)

