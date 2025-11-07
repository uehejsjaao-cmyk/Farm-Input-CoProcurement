;; Delivery-Escrow Contract
;; Escrow released on quality and delivery proof with multi-party verification

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-ESCROW-NOT-FOUND (err u201))
(define-constant ERR-INVALID-AMOUNT (err u202))
(define-constant ERR-ESCROW-ALREADY-EXISTS (err u203))
(define-constant ERR-INSUFFICIENT-FUNDS (err u204))
(define-constant ERR-ESCROW-NOT-ACTIVE (err u205))
(define-constant ERR-ALREADY-CONFIRMED (err u206))
(define-constant ERR-NOT-ENOUGH-CONFIRMATIONS (err u207))
(define-constant ERR-ESCROW-EXPIRED (err u208))
(define-constant ERR-ESCROW-NOT-EXPIRED (err u209))
(define-constant ERR-ALREADY-RELEASED (err u210))
(define-constant ERR-ALREADY-REFUNDED (err u211))
(define-constant ERR-DISPUTE-ACTIVE (err u212))
(define-constant ERR-INVALID-STATUS (err u213))
(define-constant ERR-VALIDATOR-ALREADY-ADDED (err u214))
(define-constant ERR-NOT-VALIDATOR (err u215))

;; Data Variables
(define-data-var escrow-nonce uint u0)
(define-data-var min-confirmations uint u2)

;; Data Maps

;; Stores escrow details
(define-map escrows
    { escrow-id: uint }
    {
        buyer: principal,
        supplier: principal,
        amount: uint,
        created-at: uint,
        expiry-height: uint,
        status: (string-ascii 20),
        confirmation-count: uint,
        required-confirmations: uint,
        item-description: (string-ascii 200),
        quality-verified: bool
    }
)

;; Tracks who has confirmed delivery
(define-map delivery-confirmations
    { escrow-id: uint, validator: principal }
    { confirmed: bool, confirmed-at: uint }
)

;; Authorized validators per escrow
(define-map escrow-validators
    { escrow-id: uint, validator: principal }
    { authorized: bool, added-at: uint }
)

;; Tracks validator count per escrow
(define-map validator-counts
    { escrow-id: uint }
    { count: uint }
)

;; Stores dispute information
(define-map disputes
    { escrow-id: uint }
    {
        initiated-by: principal,
        initiated-at: uint,
        reason: (string-ascii 500),
        resolved: bool,
        resolution: (optional (string-ascii 50))
    }
)

;; Read-Only Functions

(define-read-only (get-escrow (escrow-id uint))
    (map-get? escrows { escrow-id: escrow-id })
)

(define-read-only (get-confirmation (escrow-id uint) (validator principal))
    (map-get? delivery-confirmations { escrow-id: escrow-id, validator: validator })
)

(define-read-only (is-validator (escrow-id uint) (validator principal))
    (match (map-get? escrow-validators { escrow-id: escrow-id, validator: validator })
        validator-data (get authorized validator-data)
        false
    )
)

(define-read-only (get-validator-count (escrow-id uint))
    (default-to { count: u0 }
        (map-get? validator-counts { escrow-id: escrow-id })
    )
)

(define-read-only (get-dispute (escrow-id uint))
    (map-get? disputes { escrow-id: escrow-id })
)

(define-read-only (has-sufficient-confirmations (escrow-id uint))
    (let
        (
            (escrow (unwrap! (get-escrow escrow-id) false))
        )
        (>= (get confirmation-count escrow) (get required-confirmations escrow))
    )
)

;; Public Functions

;; Create new escrow
(define-public (create-escrow
    (supplier principal)
    (amount uint)
    (expiry-duration uint)
    (item-description (string-ascii 200))
    (required-confirmations uint)
)
    (let
        (
            (escrow-id (var-get escrow-nonce))
            (expiry (+ stacks-block-height expiry-duration))
        )
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> expiry-duration u0) ERR-INVALID-AMOUNT)
        (asserts! (> required-confirmations u0) ERR-INVALID-AMOUNT)
        
        ;; Transfer funds to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        (map-set escrows
            { escrow-id: escrow-id }
            {
                buyer: tx-sender,
                supplier: supplier,
                amount: amount,
                created-at: stacks-block-height,
                expiry-height: expiry,
                status: "active",
                confirmation-count: u0,
                required-confirmations: required-confirmations,
                item-description: item-description,
                quality-verified: false
            }
        )
        
        (map-set validator-counts
            { escrow-id: escrow-id }
            { count: u0 }
        )
        
        (var-set escrow-nonce (+ escrow-id u1))
        (ok escrow-id)
    )
)

;; Add authorized validator
(define-public (add-validator
    (escrow-id uint)
    (validator principal)
)
    (let
        (
            (escrow (unwrap! (get-escrow escrow-id) ERR-ESCROW-NOT-FOUND))
            (current-count (get count (get-validator-count escrow-id)))
        )
        (asserts! (is-eq tx-sender (get buyer escrow)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status escrow) "active") ERR-ESCROW-NOT-ACTIVE)
        (asserts! (not (is-validator escrow-id validator)) ERR-VALIDATOR-ALREADY-ADDED)
        
        (map-set escrow-validators
            { escrow-id: escrow-id, validator: validator }
            { authorized: true, added-at: stacks-block-height }
        )
        
        (map-set validator-counts
            { escrow-id: escrow-id }
            { count: (+ current-count u1) }
        )
        
        (ok true)
    )
)

;; Confirm delivery (by validator)
(define-public (confirm-delivery
    (escrow-id uint)
)
    (let
        (
            (escrow (unwrap! (get-escrow escrow-id) ERR-ESCROW-NOT-FOUND))
            (current-confirmations (get confirmation-count escrow))
        )
        (asserts! (is-validator escrow-id tx-sender) ERR-NOT-VALIDATOR)
        (asserts! (is-eq (get status escrow) "active") ERR-ESCROW-NOT-ACTIVE)
        (asserts! (<= stacks-block-height (get expiry-height escrow)) ERR-ESCROW-EXPIRED)
        (asserts! (is-none (get-confirmation escrow-id tx-sender)) ERR-ALREADY-CONFIRMED)
        
        (map-set delivery-confirmations
            { escrow-id: escrow-id, validator: tx-sender }
            { confirmed: true, confirmed-at: stacks-block-height }
        )
        
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                confirmation-count: (+ current-confirmations u1)
            })
        )
        
        (ok true)
    )
)

;; Verify quality (by buyer)
(define-public (verify-quality
    (escrow-id uint)
)
    (let
        (
            (escrow (unwrap! (get-escrow escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get buyer escrow)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status escrow) "active") ERR-ESCROW-NOT-ACTIVE)
        (asserts! (<= stacks-block-height (get expiry-height escrow)) ERR-ESCROW-EXPIRED)
        
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow { quality-verified: true })
        )
        
        (ok true)
    )
)

;; Release funds to supplier
(define-public (release-funds
    (escrow-id uint)
)
    (let
        (
            (escrow (unwrap! (get-escrow escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        (asserts! (is-eq (get status escrow) "active") ERR-ESCROW-NOT-ACTIVE)
        (asserts! (has-sufficient-confirmations escrow-id) ERR-NOT-ENOUGH-CONFIRMATIONS)
        (asserts! (get quality-verified escrow) ERR-NOT-AUTHORIZED)
        
        ;; Transfer funds from contract to supplier
        (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get supplier escrow))))
        
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow { status: "completed" })
        )
        
        (ok true)
    )
)

;; Refund to buyer (if expired)
(define-public (refund-escrow
    (escrow-id uint)
)
    (let
        (
            (escrow (unwrap! (get-escrow escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        (asserts! (is-eq (get status escrow) "active") ERR-ESCROW-NOT-ACTIVE)
        (asserts! (> stacks-block-height (get expiry-height escrow)) ERR-ESCROW-NOT-EXPIRED)
        
        ;; Transfer funds from contract back to buyer
        (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get buyer escrow))))
        
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow { status: "refunded" })
        )
        
        (ok true)
    )
)

;; Initiate dispute
(define-public (initiate-dispute
    (escrow-id uint)
    (reason (string-ascii 500))
)
    (let
        (
            (escrow (unwrap! (get-escrow escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        (asserts! (or (is-eq tx-sender (get buyer escrow)) (is-eq tx-sender (get supplier escrow))) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status escrow) "active") ERR-ESCROW-NOT-ACTIVE)
        (asserts! (is-none (get-dispute escrow-id)) ERR-DISPUTE-ACTIVE)
        
        (map-set disputes
            { escrow-id: escrow-id }
            {
                initiated-by: tx-sender,
                initiated-at: stacks-block-height,
                reason: reason,
                resolved: false,
                resolution: none
            }
        )
        
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow { status: "disputed" })
        )
        
        (ok true)
    )
)

;; Resolve dispute (buyer decides)
(define-public (resolve-dispute
    (escrow-id uint)
    (release-to-supplier bool)
    (resolution-note (string-ascii 50))
)
    (let
        (
            (escrow (unwrap! (get-escrow escrow-id) ERR-ESCROW-NOT-FOUND))
            (dispute (unwrap! (get-dispute escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get buyer escrow)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status escrow) "disputed") ERR-INVALID-STATUS)
        (asserts! (not (get resolved dispute)) ERR-ALREADY-RELEASED)
        
        (if release-to-supplier
            (begin
                (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get supplier escrow))))
                (map-set escrows
                    { escrow-id: escrow-id }
                    (merge escrow { status: "completed" })
                )
            )
            (begin
                (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get buyer escrow))))
                (map-set escrows
                    { escrow-id: escrow-id }
                    (merge escrow { status: "refunded" })
                )
            )
        )
        
        (map-set disputes
            { escrow-id: escrow-id }
            (merge dispute {
                resolved: true,
                resolution: (some resolution-note)
            })
        )
        
        (ok true)
    )
)

;; Cancel escrow (only if no confirmations yet)
(define-public (cancel-escrow
    (escrow-id uint)
)
    (let
        (
            (escrow (unwrap! (get-escrow escrow-id) ERR-ESCROW-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get buyer escrow)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status escrow) "active") ERR-ESCROW-NOT-ACTIVE)
        (asserts! (is-eq (get confirmation-count escrow) u0) ERR-ALREADY-CONFIRMED)
        
        ;; Refund to buyer
        (try! (as-contract (stx-transfer? (get amount escrow) tx-sender (get buyer escrow))))
        
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow { status: "cancelled" })
        )
        
        (ok true)
    )
)

;; title: delivery-escrow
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

