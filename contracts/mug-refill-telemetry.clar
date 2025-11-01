;; Mug Refill Telemetry Contract
;; Streams espresso metrics to feature flags
;; Tracks coffee consumption and caffeine levels for deployment gating

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-invalid-amount (err u101))
(define-constant err-invalid-brew-type (err u102))
(define-constant err-insufficient-caffeine (err u103))
(define-constant err-refill-too-soon (err u104))
(define-constant err-not-found (err u105))

;; Minimum caffeine threshold for deployments (in mg)
(define-constant min-deploy-caffeine u200)

;; Cooldown period between refills (in blocks, ~10 minutes)
(define-constant refill-cooldown u100)

;; Maximum caffeine per refill (safety limit)
(define-constant max-caffeine-dose u400)

;; Data Variables
(define-data-var total-refills uint u0)
(define-data-var total-caffeine-consumed uint u0)
(define-data-var active-developers uint u0)

;; Data Maps
;; Track individual developer caffeine levels
(define-map developer-caffeine 
    principal 
    {
        current-level: uint,
        total-consumed: uint,
        refill-count: uint,
        last-refill-block: uint,
        favorite-brew: (string-ascii 20)
    }
)

;; Track refill events for telemetry
(define-map refill-history
    {developer: principal, refill-id: uint}
    {
        caffeine-amount: uint,
        brew-type: (string-ascii 20),
        block-height: uint,
        timestamp: uint
    }
)

;; Track brew type statistics
(define-map brew-stats
    (string-ascii 20)
    {
        total-count: uint,
        total-caffeine: uint
    }
)

;; Deployment gate status
(define-map deployment-status
    principal
    {
        can-deploy: bool,
        last-check: uint
    }
)

;; Read-only functions

;; Get developer's current caffeine level
(define-read-only (get-caffeine-level (developer principal))
    (ok (get current-level 
        (default-to 
            {current-level: u0, total-consumed: u0, refill-count: u0, last-refill-block: u0, favorite-brew: "none"}
            (map-get? developer-caffeine developer)
        )
    ))
)

;; Check if developer can deploy based on caffeine level
(define-read-only (can-deploy (developer principal))
    (let 
        (
            (caffeine-data (default-to 
                {current-level: u0, total-consumed: u0, refill-count: u0, last-refill-block: u0, favorite-brew: "none"}
                (map-get? developer-caffeine developer)
            ))
        )
        (ok (>= (get current-level caffeine-data) min-deploy-caffeine))
    )
)

;; Get developer statistics
(define-read-only (get-developer-stats (developer principal))
    (ok (map-get? developer-caffeine developer))
)

;; Get refill history entry
(define-read-only (get-refill-event (developer principal) (refill-id uint))
    (ok (map-get? refill-history {developer: developer, refill-id: refill-id}))
)

;; Get brew type statistics
(define-read-only (get-brew-stats (brew-type (string-ascii 20)))
    (ok (map-get? brew-stats brew-type))
)

;; Get total system statistics
(define-read-only (get-system-stats)
    (ok {
        total-refills: (var-get total-refills),
        total-caffeine: (var-get total-caffeine-consumed),
        active-devs: (var-get active-developers),
        min-threshold: min-deploy-caffeine
    })
)

;; Calculate caffeine decay (simplified linear decay)
(define-read-only (calculate-decay (current-level uint) (blocks-passed uint))
    (let
        (
            (decay-rate u2) ;; 2mg per block (~10mg per minute)
            (decay-amount (* blocks-passed decay-rate))
        )
        (if (> decay-amount current-level)
            u0
            (- current-level decay-amount)
        )
    )
)

;; Public functions

;; Record a mug refill
(define-public (record-refill (caffeine-amount uint) (brew-type (string-ascii 20)))
    (let
        (
            (developer tx-sender)
            (current-data (default-to
                {current-level: u0, total-consumed: u0, refill-count: u0, last-refill-block: u0, favorite-brew: "none"}
                (map-get? developer-caffeine developer)
            ))
            (refill-id (get refill-count current-data))
            (blocks-since-last (- stacks-block-height (get last-refill-block current-data)))
            (decayed-level (calculate-decay (get current-level current-data) blocks-since-last))
        )
        ;; Validate caffeine amount
        (asserts! (and (> caffeine-amount u0) (<= caffeine-amount max-caffeine-dose)) err-invalid-amount)
        
        ;; Check cooldown (skip for first refill)
        (asserts! (or (is-eq (get refill-count current-data) u0) 
                      (>= blocks-since-last refill-cooldown)) 
                  err-refill-too-soon)
        
        ;; Update developer data
        (map-set developer-caffeine developer {
            current-level: (+ decayed-level caffeine-amount),
            total-consumed: (+ (get total-consumed current-data) caffeine-amount),
            refill-count: (+ refill-id u1),
            last-refill-block: stacks-block-height,
            favorite-brew: brew-type
        })
        
        ;; Record refill event
        (map-set refill-history 
            {developer: developer, refill-id: refill-id}
            {
                caffeine-amount: caffeine-amount,
                brew-type: brew-type,
                block-height: stacks-block-height,
                timestamp: stacks-block-height ;; Simplified timestamp
            }
        )
        
        ;; Update brew statistics
        (update-brew-stats brew-type caffeine-amount)
        
        ;; Update global counters
        (var-set total-refills (+ (var-get total-refills) u1))
        (var-set total-caffeine-consumed (+ (var-get total-caffeine-consumed) caffeine-amount))
        
        ;; Update deployment status
        (update-deployment-gate developer (+ decayed-level caffeine-amount))
        
        (ok {
            new-level: (+ decayed-level caffeine-amount),
            refill-id: refill-id,
            can-deploy: (>= (+ decayed-level caffeine-amount) min-deploy-caffeine)
        })
    )
)

;; Update brew statistics
(define-private (update-brew-stats (brew-type (string-ascii 20)) (caffeine uint))
    (let
        (
            (current-stats (default-to
                {total-count: u0, total-caffeine: u0}
                (map-get? brew-stats brew-type)
            ))
        )
        (map-set brew-stats brew-type {
            total-count: (+ (get total-count current-stats) u1),
            total-caffeine: (+ (get total-caffeine current-stats) caffeine)
        })
    )
)

;; Update deployment gate status
(define-private (update-deployment-gate (developer principal) (caffeine-level uint))
    (begin
        (map-set deployment-status developer {
            can-deploy: (>= caffeine-level min-deploy-caffeine),
            last-check: stacks-block-height
        })
        true
    )
)

;; Emergency caffeine boost (admin only)
(define-public (emergency-boost (developer principal) (boost-amount uint))
    (let
        (
            (current-data (default-to
                {current-level: u0, total-consumed: u0, refill-count: u0, last-refill-block: u0, favorite-brew: "emergency"}
                (map-get? developer-caffeine developer)
            ))
        )
        (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
        (asserts! (<= boost-amount max-caffeine-dose) err-invalid-amount)
        
        (map-set developer-caffeine developer {
            current-level: (+ (get current-level current-data) boost-amount),
            total-consumed: (+ (get total-consumed current-data) boost-amount),
            refill-count: (get refill-count current-data),
            last-refill-block: (get last-refill-block current-data),
            favorite-brew: (get favorite-brew current-data)
        })
        
        (ok true)
    )
)

