;; Commit-Reveal-Bids Contract
;; Handles buyer commitments and sealed bids for suppliers with privacy-preserving mechanism

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-COMMITTED (err u101))
(define-constant ERR-NOT-COMMITTED (err u102))
(define-constant ERR-ALREADY-REVEALED (err u103))
(define-constant ERR-INVALID-REVEAL (err u104))
(define-constant ERR-PROCUREMENT-NOT-FOUND (err u105))
(define-constant ERR-PROCUREMENT-CLOSED (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-REVEAL-PHASE-NOT-STARTED (err u108))
(define-constant ERR-COMMIT-PHASE-ENDED (err u109))
(define-constant ERR-INSUFFICIENT-THRESHOLD (err u110))
(define-constant ERR-BID-NOT-FOUND (err u111))

;; Data Variables
(define-data-var procurement-nonce uint u0)
(define-data-var bid-nonce uint u0)

;; Data Maps

;; Stores procurement round information
(define-map procurements
    { procurement-id: uint }
    {
        organizer: principal,
        item-name: (string-ascii 100),
        target-quantity: uint,
        current-quantity: uint,
        min-threshold: uint,
        commit-end-height: uint,
        reveal-end-height: uint,
        status: (string-ascii 20),
        winning-bid-id: (optional uint)
    }
)

;; Stores buyer commitments (hashed)
(define-map buyer-commitments
    { procurement-id: uint, buyer: principal }
    {
        commitment-hash: (buff 32),
        committed-at: uint,
        revealed: bool,
        quantity: uint,
        price-limit: uint
    }
)

;; Stores supplier bids
(define-map supplier-bids
    { bid-id: uint }
    {
        procurement-id: uint,
        supplier: principal,
        commitment-hash: (buff 32),
        committed-at: uint,
        revealed: bool,
        price-per-unit: uint,
        total-quantity: uint
    }
)

;; Tracks total committed quantities per procurement
(define-map procurement-quantities
    { procurement-id: uint }
    { total-committed: uint }
)

;; Read-Only Functions

(define-read-only (get-procurement (procurement-id uint))
    (map-get? procurements { procurement-id: procurement-id })
)

(define-read-only (get-buyer-commitment (procurement-id uint) (buyer principal))
    (map-get? buyer-commitments { procurement-id: procurement-id, buyer: buyer })
)

(define-read-only (get-supplier-bid (bid-id uint))
    (map-get? supplier-bids { bid-id: bid-id })
)

(define-read-only (get-procurement-total-quantity (procurement-id uint))
    (default-to { total-committed: u0 }
        (map-get? procurement-quantities { procurement-id: procurement-id })
    )
)

(define-read-only (is-threshold-met (procurement-id uint))
    (let
        (
            (procurement (unwrap! (get-procurement procurement-id) false))
            (quantities (get-procurement-total-quantity procurement-id))
        )
        (>= (get total-committed quantities) (get min-threshold procurement))
    )
)

;; Public Functions

;; Create a new procurement round
(define-public (create-procurement 
    (item-name (string-ascii 100))
    (target-quantity uint)
    (min-threshold uint)
    (commit-duration uint)
    (reveal-duration uint)
)
    (let
        (
            (procurement-id (var-get procurement-nonce))
            (commit-end (+ stacks-block-height commit-duration))
            (reveal-end (+ commit-end reveal-duration))
        )
        (asserts! (> min-threshold u0) ERR-INVALID-AMOUNT)
        (asserts! (>= target-quantity min-threshold) ERR-INVALID-AMOUNT)
        
        (map-set procurements
            { procurement-id: procurement-id }
            {
                organizer: tx-sender,
                item-name: item-name,
                target-quantity: target-quantity,
                current-quantity: u0,
                min-threshold: min-threshold,
                commit-end-height: commit-end,
                reveal-end-height: reveal-end,
                status: "open",
                winning-bid-id: none
            }
        )
        
        (map-set procurement-quantities
            { procurement-id: procurement-id }
            { total-committed: u0 }
        )
        
        (var-set procurement-nonce (+ procurement-id u1))
        (ok procurement-id)
    )
)

;; Buyer commits to purchase with hashed commitment
(define-public (commit-buyer-order
    (procurement-id uint)
    (commitment-hash (buff 32))
)
    (let
        (
            (procurement (unwrap! (get-procurement procurement-id) ERR-PROCUREMENT-NOT-FOUND))
        )
        (asserts! (is-eq (get status procurement) "open") ERR-PROCUREMENT-CLOSED)
        (asserts! (<= stacks-block-height (get commit-end-height procurement)) ERR-COMMIT-PHASE-ENDED)
        (asserts! (is-none (get-buyer-commitment procurement-id tx-sender)) ERR-ALREADY-COMMITTED)
        
        (map-set buyer-commitments
            { procurement-id: procurement-id, buyer: tx-sender }
            {
            commitment-hash: commitment-hash,
                committed-at: stacks-block-height,
                revealed: false,
                quantity: u0,
                price-limit: u0
            }
        )
        
        (ok true)
    )
)

;; Buyer reveals their commitment
(define-public (reveal-buyer-order
    (procurement-id uint)
    (quantity uint)
    (price-limit uint)
    (nonce (buff 32))
)
    (let
        (
            (procurement (unwrap! (get-procurement procurement-id) ERR-PROCUREMENT-NOT-FOUND))
            (commitment (unwrap! (get-buyer-commitment procurement-id tx-sender) ERR-NOT-COMMITTED))
            (computed-hash (sha256 (concat (concat (unwrap-panic (to-consensus-buff? quantity)) (unwrap-panic (to-consensus-buff? price-limit))) nonce)))
            (current-total (get total-committed (get-procurement-total-quantity procurement-id)))
        )
        (asserts! (> stacks-block-height (get commit-end-height procurement)) ERR-REVEAL-PHASE-NOT-STARTED)
        (asserts! (<= stacks-block-height (get reveal-end-height procurement)) ERR-PROCUREMENT-CLOSED)
        (asserts! (not (get revealed commitment)) ERR-ALREADY-REVEALED)
        (asserts! (is-eq computed-hash (get commitment-hash commitment)) ERR-INVALID-REVEAL)
        (asserts! (> quantity u0) ERR-INVALID-AMOUNT)
        
        (map-set buyer-commitments
            { procurement-id: procurement-id, buyer: tx-sender }
            (merge commitment {
                revealed: true,
                quantity: quantity,
                price-limit: price-limit
            })
        )
        
        (map-set procurement-quantities
            { procurement-id: procurement-id }
            { total-committed: (+ current-total quantity) }
        )
        
        (ok true)
    )
)

;; Supplier commits a bid
(define-public (commit-supplier-bid
    (procurement-id uint)
    (commitment-hash (buff 32))
)
    (let
        (
            (procurement (unwrap! (get-procurement procurement-id) ERR-PROCUREMENT-NOT-FOUND))
            (bid-id (var-get bid-nonce))
        )
        (asserts! (is-eq (get status procurement) "open") ERR-PROCUREMENT-CLOSED)
        (asserts! (<= stacks-block-height (get commit-end-height procurement)) ERR-COMMIT-PHASE-ENDED)
        
        (map-set supplier-bids
            { bid-id: bid-id }
            {
                procurement-id: procurement-id,
                supplier: tx-sender,
                commitment-hash: commitment-hash,
                committed-at: stacks-block-height,
                revealed: false,
                price-per-unit: u0,
                total-quantity: u0
            }
        )
        
        (var-set bid-nonce (+ bid-id u1))
        (ok bid-id)
    )
)

;; Supplier reveals their bid
(define-public (reveal-supplier-bid
    (bid-id uint)
    (price-per-unit uint)
    (total-quantity uint)
    (nonce (buff 32))
)
    (let
        (
            (bid (unwrap! (get-supplier-bid bid-id) ERR-BID-NOT-FOUND))
            (procurement (unwrap! (get-procurement (get procurement-id bid)) ERR-PROCUREMENT-NOT-FOUND))
            (computed-hash (sha256 (concat (concat (unwrap-panic (to-consensus-buff? price-per-unit)) (unwrap-panic (to-consensus-buff? total-quantity))) nonce)))
        )
        (asserts! (is-eq tx-sender (get supplier bid)) ERR-NOT-AUTHORIZED)
        (asserts! (> stacks-block-height (get commit-end-height procurement)) ERR-REVEAL-PHASE-NOT-STARTED)
        (asserts! (<= stacks-block-height (get reveal-end-height procurement)) ERR-PROCUREMENT-CLOSED)
        (asserts! (not (get revealed bid)) ERR-ALREADY-REVEALED)
        (asserts! (is-eq computed-hash (get commitment-hash bid)) ERR-INVALID-REVEAL)
        (asserts! (> price-per-unit u0) ERR-INVALID-AMOUNT)
        (asserts! (> total-quantity u0) ERR-INVALID-AMOUNT)
        
        (map-set supplier-bids
            { bid-id: bid-id }
            (merge bid {
                revealed: true,
                price-per-unit: price-per-unit,
                total-quantity: total-quantity
            })
        )
        
        (ok true)
    )
)

;; Select winning bid (by organizer)
(define-public (select-winning-bid
    (procurement-id uint)
    (bid-id uint)
)
    (let
        (
            (procurement (unwrap! (get-procurement procurement-id) ERR-PROCUREMENT-NOT-FOUND))
            (bid (unwrap! (get-supplier-bid bid-id) ERR-BID-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get organizer procurement)) ERR-NOT-AUTHORIZED)
        (asserts! (> stacks-block-height (get reveal-end-height procurement)) ERR-PROCUREMENT-CLOSED)
        (asserts! (is-threshold-met procurement-id) ERR-INSUFFICIENT-THRESHOLD)
        (asserts! (get revealed bid) ERR-INVALID-REVEAL)
        (asserts! (is-eq (get procurement-id bid) procurement-id) ERR-BID-NOT-FOUND)
        
        (map-set procurements
            { procurement-id: procurement-id }
            (merge procurement {
                status: "closed",
                winning-bid-id: (some bid-id)
            })
        )
        
        (ok true)
    )
)

;; Close procurement without selecting winner
(define-public (close-procurement (procurement-id uint))
    (let
        (
            (procurement (unwrap! (get-procurement procurement-id) ERR-PROCUREMENT-NOT-FOUND))
        )
        (asserts! (is-eq tx-sender (get organizer procurement)) ERR-NOT-AUTHORIZED)
        (asserts! (> stacks-block-height (get reveal-end-height procurement)) ERR-PROCUREMENT-CLOSED)
        
        (map-set procurements
            { procurement-id: procurement-id }
            (merge procurement { status: "cancelled" })
        )
        
        (ok true)
    )
)

;; title: commit-reveal-bids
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

