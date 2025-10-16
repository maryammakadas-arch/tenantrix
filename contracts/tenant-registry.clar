;; Tenantrix - Tenant Credit History Registry
;; A smart contract for tracking tenant rental payment history and computing credit scores

;; ========================================
;; DATA VARIABLES & CONSTANTS
;; ========================================

;; Contract owner who can whitelist landlords
(define-data-var contract-owner principal tx-sender)

;; Unique ID counter for tenant registration
(define-data-var tenant-counter uint u0)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-TENANT-NOT-FOUND (err u101))
(define-constant ERR-LANDLORD-NOT-WHITELISTED (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-TENANT-ALREADY-EXISTS (err u104))
(define-constant ERR-INVALID-RATING (err u105))
(define-constant ERR-INSUFFICIENT-PAYMENTS (err u106))

;; ========================================
;; DATA MAPS
;; ========================================

;; Map of whitelisted landlords who can record payment events
(define-map whitelisted-landlords principal bool)

;; Tenant registry data structure
(define-map tenant-records principal {
    tenant-id: uint,
    registered-block: uint,
    on-time-payments: uint,
    late-payments: uint,
    disputes: uint,
    total-rent-paid: uint,
    notes: (string-ascii 500),
    last-updated: uint
})

;; Individual payment records for detailed history
(define-map payment-history {tenant: principal, payment-id: uint} {
    landlord: principal,
    amount: uint,
    is-on-time: bool,
    recorded-block: uint,
    payment-notes: (string-ascii 200)
})

;; Payment counter for each tenant
(define-map tenant-payment-counters principal uint)

;; ========================================
;; OWNER FUNCTIONS
;; ========================================

;; Transfer ownership of the contract
(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

;; Add a landlord to the whitelist
(define-public (whitelist-landlord (landlord principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (map-set whitelisted-landlords landlord true)
        (ok true)
    )
)

;; Remove a landlord from the whitelist
(define-public (remove-landlord-whitelist (landlord principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (map-delete whitelisted-landlords landlord)
        (ok true)
    )
)

;; ========================================
;; TENANT FUNCTIONS
;; ========================================

;; Self-register as a tenant
(define-public (register-tenant (initial-notes (string-ascii 500)))
    (let
        (
            (current-counter (var-get tenant-counter))
            (new-id (+ current-counter u1))
        )
        (asserts! (is-none (map-get? tenant-records tx-sender)) ERR-TENANT-ALREADY-EXISTS)
        (map-set tenant-records tx-sender {
            tenant-id: new-id,
            registered-block: stacks-block-height,
            on-time-payments: u0,
            late-payments: u0,
            disputes: u0,
            total-rent-paid: u0,
            notes: initial-notes,
            last-updated: stacks-block-height
        })
        (map-set tenant-payment-counters tx-sender u0)
        (var-set tenant-counter new-id)
        (ok new-id)
    )
)

;; Update tenant's personal notes
(define-public (update-tenant-notes (new-notes (string-ascii 500)))
    (match (map-get? tenant-records tx-sender)
        tenant-data
            (begin
                (map-set tenant-records tx-sender (merge tenant-data {
                    notes: new-notes,
                    last-updated: stacks-block-height
                }))
                (ok true)
            )
        ERR-TENANT-NOT-FOUND
    )
)

;; File a dispute (can only be done by the tenant themselves)
(define-public (file-dispute)
    (match (map-get? tenant-records tx-sender)
        tenant-data
            (begin
                (map-set tenant-records tx-sender (merge tenant-data {
                    disputes: (+ (get disputes tenant-data) u1),
                    last-updated: stacks-block-height
                }))
                (ok true)
            )
        ERR-TENANT-NOT-FOUND
    )
)

;; ========================================
;; LANDLORD FUNCTIONS
;; ========================================

;; Record a payment (only whitelisted landlords)
(define-public (record-payment
    (tenant principal)
    (amount uint)
    (is-on-time bool)
    (payment-notes (string-ascii 200))
)
    (let
        (
            (payment-counter (default-to u0 (map-get? tenant-payment-counters tenant)))
            (new-payment-id (+ payment-counter u1))
        )
        (asserts! (default-to false (map-get? whitelisted-landlords tx-sender)) ERR-LANDLORD-NOT-WHITELISTED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        
        (match (map-get? tenant-records tenant)
            tenant-data
                (let
                    (
                        (new-on-time (if is-on-time (+ (get on-time-payments tenant-data) u1) (get on-time-payments tenant-data)))
                        (new-late (if is-on-time (get late-payments tenant-data) (+ (get late-payments tenant-data) u1)))
                        (new-total (+ (get total-rent-paid tenant-data) amount))
                    )
                    ;; Update tenant record
                    (map-set tenant-records tenant (merge tenant-data {
                        on-time-payments: new-on-time,
                        late-payments: new-late,
                        total-rent-paid: new-total,
                        last-updated: stacks-block-height
                    }))
                    ;; Record individual payment
                    (map-set payment-history {tenant: tenant, payment-id: new-payment-id} {
                        landlord: tx-sender,
                        amount: amount,
                        is-on-time: is-on-time,
                        recorded-block: stacks-block-height,
                        payment-notes: payment-notes
                    })
                    ;; Update payment counter
                    (map-set tenant-payment-counters tenant new-payment-id)
                    (ok new-payment-id)
                )
            ERR-TENANT-NOT-FOUND
        )
    )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

;; Get current contract owner
(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

;; Check if a landlord is whitelisted
(define-read-only (is-landlord-whitelisted (landlord principal))
    (default-to false (map-get? whitelisted-landlords landlord))
)

;; Get complete tenant record
(define-read-only (get-tenant-record (tenant principal))
    (map-get? tenant-records tenant)
)

;; Get payment history for a tenant
(define-read-only (get-payment-record (tenant principal) (payment-id uint))
    (map-get? payment-history {tenant: tenant, payment-id: payment-id})
)

;; Get tenant payment counter
(define-read-only (get-tenant-payment-count (tenant principal))
    (default-to u0 (map-get? tenant-payment-counters tenant))
)

;; Calculate tenant credit score (0-1000 scale)
(define-read-only (calculate-tenant-score (tenant principal))
    (match (map-get? tenant-records tenant)
        tenant-data
            (let
                (
                    (on-time (get on-time-payments tenant-data))
                    (late (get late-payments tenant-data))
                    (disputes (get disputes tenant-data))
                    (total-payments (+ on-time late))
                )
                (if (is-eq total-payments u0)
                    (some u500) ;; Default neutral score
                    (let
                        (
                            ;; Base score from payment ratio (0-800 points)
                            (payment-ratio-score (/ (* on-time u800) total-payments))
                            ;; Penalty for disputes (up to -200 points)
                            (dispute-penalty (* disputes u50))
                            ;; Bonus for having many payments (up to +200 points)
                            (payment-volume-bonus (if (>= total-payments u10)
                                (if (<= (/ total-payments u2) u200)
                                    (/ total-payments u2)
                                    u200
                                )
                                u0
                            ))
                            ;; Calculate final score
                            (raw-score (+ payment-ratio-score payment-volume-bonus))
                            (final-score (if (>= raw-score dispute-penalty)
                                (- raw-score dispute-penalty)
                                u0
                            ))
                        )
                        (some (if (<= final-score u1000) final-score u1000))
                    )
                )
            )
        none
    )
)

;; Get tenant summary (record + score)
(define-read-only (get-tenant-summary (tenant principal))
    (match (map-get? tenant-records tenant)
        tenant-data
            (some {
                record: tenant-data,
                score: (default-to u500 (calculate-tenant-score tenant))
            })
        none
    )
)

;; Get total number of registered tenants
(define-read-only (get-total-tenants)
    (var-get tenant-counter)
)

;; Check if tenant exists
(define-read-only (tenant-exists (tenant principal))
    (is-some (map-get? tenant-records tenant))
)

;; title: tenant-registry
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

