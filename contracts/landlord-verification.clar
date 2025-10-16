;; Tenantrix - Landlord Verification and Rating Registry
;; Independent contract that tracks landlords and tenant-submitted ratings

;; ========================================
;; DATA VARIABLES & CONSTANTS
;; ========================================

(define-data-var contract-owner principal tx-sender)

(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-LANDLORD-EXISTS (err u201))
(define-constant ERR-LANDLORD-NOT-FOUND (err u202))
(define-constant ERR-INVALID-RATING (err u203))
(define-constant ERR-DUPLICATE-RATING (err u204))

(define-data-var landlord-counter uint u0)

;; ========================================
;; DATA MAPS
;; ========================================

;; Core landlord records
(define-map landlords principal {
    landlord-id: uint,
    name: (string-ascii 80),
    website: (string-ascii 120),
    active: bool,
    created-at: uint,
    last-updated: uint
})

;; Ratings submitted by tenants (0-100)
(define-map landlord-ratings {landlord: principal, rater: principal} {
    rating: uint,
    comment: (string-ascii 200),
    rated-at: uint
})

;; Aggregates per landlord
(define-map landlord-aggregates principal {
    ratings-count: uint,
    ratings-sum: uint,
    average: uint
})

;; ========================================
;; OWNER / ADMIN FUNCTIONS
;; ========================================

(define-public (transfer-ownership (new-owner principal))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (var-set contract-owner new-owner)
        (ok true)
    )
)

(define-public (register-landlord (addr principal) (name (string-ascii 80)) (website (string-ascii 120)))
    (let (
        (exists (map-get? landlords addr))
        (current (var-get landlord-counter))
        (new-id (+ current u1))
    )
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (asserts! (is-none exists) ERR-LANDLORD-EXISTS)
        (map-set landlords addr {
            landlord-id: new-id,
            name: name,
            website: website,
            active: true,
            created-at: stacks-block-height,
            last-updated: stacks-block-height
        })
        (map-set landlord-aggregates addr {
            ratings-count: u0,
            ratings-sum: u0,
            average: u0
        })
        (var-set landlord-counter new-id)
        (ok new-id)
    )
)

(define-public (set-landlord-active (addr principal) (active bool))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (match (map-get? landlords addr)
            l
                (begin
                    (map-set landlords addr (merge l {
                        active: active,
                        last-updated: stacks-block-height
                    }))
                    (ok true)
                )
            ERR-LANDLORD-NOT-FOUND
        )
    )
)

(define-public (update-landlord-meta (addr principal) (name (string-ascii 80)) (website (string-ascii 120)))
    (begin
        (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-NOT-AUTHORIZED)
        (match (map-get? landlords addr)
            l
                (begin
                    (map-set landlords addr (merge l {
                        name: name,
                        website: website,
                        last-updated: stacks-block-height
                    }))
                    (ok true)
                )
            ERR-LANDLORD-NOT-FOUND
        )
    )
)

;; ========================================
;; RATING FUNCTIONS (PUBLIC)
;; ========================================

(define-public (rate-landlord (addr principal) (rating uint) (comment (string-ascii 200)))
    (let (
        (maybe-ll (map-get? landlords addr))
        (existing (map-get? landlord-ratings {landlord: addr, rater: tx-sender}))
    )
        (asserts! (is-some maybe-ll) ERR-LANDLORD-NOT-FOUND)
        (asserts! (and (>= rating u0) (<= rating u100)) ERR-INVALID-RATING)
        (asserts! (is-none existing) ERR-DUPLICATE-RATING)
        ;; Create rating
        (map-set landlord-ratings {landlord: addr, rater: tx-sender} {
            rating: rating,
            comment: comment,
            rated-at: stacks-block-height
        })
        ;; Update aggregates
        (let (
            (agg (default-to {ratings-count: u0, ratings-sum: u0, average: u0} (map-get? landlord-aggregates addr)))
            (new-count (+ (get ratings-count agg) u1))
            (new-sum (+ (get ratings-sum agg) rating))
            (new-avg (/ new-sum new-count))
        )
            (map-set landlord-aggregates addr {
                ratings-count: new-count,
                ratings-sum: new-sum,
                average: new-avg
            })
            (ok new-avg)
        )
    )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

(define-read-only (get-contract-owner)
    (var-get contract-owner)
)

(define-read-only (get-landlord (addr principal))
    (map-get? landlords addr)
)

(define-read-only (get-landlord-aggregate (addr principal))
    (map-get? landlord-aggregates addr)
)

(define-read-only (get-rating (addr principal) (rater principal))
    (map-get? landlord-ratings {landlord: addr, rater: rater})
)

(define-read-only (get-landlord-count)
    (var-get landlord-counter)
)

;; title: landlord-verification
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

