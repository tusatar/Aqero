;; Aqero Smart Contract
;; A multi-signature system for underground operations requiring lieutenant consensus

;; Constants
(define-constant kingpin tx-sender)
(define-constant err-kingpin-only (err u100))
(define-constant err-not-lieutenant (err u101))
(define-constant err-invalid-consensus (err u102))
(define-constant err-already-approved (err u103))
(define-constant err-invalid-operation (err u104))
(define-constant err-insufficient-approvals (err u105))
(define-constant err-operation-expired (err u106))
(define-constant err-operation-executed (err u107))
(define-constant err-lieutenant-exists (err u108))
(define-constant err-lieutenant-not-found (err u109))

;; Data Variables
(define-data-var approval-threshold uint u3)
(define-data-var operation-counter uint u0)
(define-data-var operation-window-blocks uint u1440) ;; ~24 hours at 1 minute blocks

;; Data Maps
(define-map lieutenant-network principal bool)
(define-map lieutenant-activity principal uint)
(define-map operations
    uint
    {
        mastermind: principal,
        job-type: (string-ascii 50),
        target-contact: (optional principal),
        payout: (optional uint),
        planned-at: uint,
        executed: bool,
        approval-count: uint
    }
)
(define-map lieutenant-approvals { operation-id: uint, lieutenant: principal } bool)

;; Read-only functions
(define-read-only (get-approval-threshold)
    (var-get approval-threshold)
)

(define-read-only (is-lieutenant (member principal))
    (default-to false (map-get? lieutenant-network member))
)

(define-read-only (get-lieutenant-activity (lieutenant principal))
    (default-to u0 (map-get? lieutenant-activity lieutenant))
)

(define-read-only (get-operation (operation-id uint))
    (map-get? operations operation-id)
)

(define-read-only (has-approved (operation-id uint) (lieutenant principal))
    (default-to false (map-get? lieutenant-approvals { operation-id: operation-id, lieutenant: lieutenant }))
)

(define-read-only (get-active-operations)
    (var-get operation-counter)
)

(define-read-only (is-operation-expired (operation-id uint))
    (match (get-operation operation-id)
        operation-data
        (> stacks-block-height (+ (get planned-at operation-data) (var-get operation-window-blocks)))
        true
    )
)

;; Private functions
(define-private (increment-operation-counter)
    (let ((current-count (var-get operation-counter)))
        (var-set operation-counter (+ current-count u1))
        (+ current-count u1)
    )
)

;; Public functions

;; Recruit new lieutenant
(define-public (recruit-lieutenant (new-lieutenant principal))
    (begin
        (asserts! (is-eq tx-sender kingpin) err-kingpin-only)
        (asserts! (not (is-lieutenant new-lieutenant)) err-lieutenant-exists)
        (map-set lieutenant-network new-lieutenant true)
        (map-set lieutenant-activity new-lieutenant u0)
        (ok true)
    )
)

;; Remove lieutenant
(define-public (eliminate-lieutenant (lieutenant-to-remove principal))
    (begin
        (asserts! (is-eq tx-sender kingpin) err-kingpin-only)
        (asserts! (is-lieutenant lieutenant-to-remove) err-lieutenant-not-found)
        (map-delete lieutenant-network lieutenant-to-remove)
        (map-delete lieutenant-activity lieutenant-to-remove)
        (ok true)
    )
)

;; Set approval threshold
(define-public (set-approval-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender kingpin) err-kingpin-only)
        (asserts! (> new-threshold u0) err-invalid-consensus)
        (var-set approval-threshold new-threshold)
        (ok true)
    )
)

;; Plan new operation
(define-public (plan-operation (job-type (string-ascii 50)) (target-contact (optional principal)) (payout (optional uint)))
    (let ((operation-id (increment-operation-counter)))
        (asserts! (is-lieutenant tx-sender) err-not-lieutenant)
        (map-set operations operation-id {
            mastermind: tx-sender,
            job-type: job-type,
            target-contact: target-contact,
            payout: payout,
            planned-at: stacks-block-height,
            executed: false,
            approval-count: u1
        })
        (map-set lieutenant-approvals { operation-id: operation-id, lieutenant: tx-sender } true)
        (map-set lieutenant-activity tx-sender (+ (get-lieutenant-activity tx-sender) u1))
        (ok operation-id)
    )
)

;; Approve operation
(define-public (approve-operation (operation-id uint))
    (let (
        (operation-data (unwrap! (get-operation operation-id) err-invalid-operation))
        (current-approvals (get approval-count operation-data))
    )
        (asserts! (is-lieutenant tx-sender) err-not-lieutenant)
        (asserts! (not (get executed operation-data)) err-operation-executed)
        (asserts! (not (is-operation-expired operation-id)) err-operation-expired)
        (asserts! (not (has-approved operation-id tx-sender)) err-already-approved)
        
        (map-set lieutenant-approvals { operation-id: operation-id, lieutenant: tx-sender } true)
        (map-set operations operation-id (merge operation-data { approval-count: (+ current-approvals u1) }))
        (map-set lieutenant-activity tx-sender (+ (get-lieutenant-activity tx-sender) u1))
        (ok true)
    )
)

;; Execute operation if threshold met
(define-public (execute-operation (operation-id uint))
    (let (
        (operation-data (unwrap! (get-operation operation-id) err-invalid-operation))
        (approval-count (get approval-count operation-data))
        (threshold (var-get approval-threshold))
    )
        (asserts! (is-lieutenant tx-sender) err-not-lieutenant)
        (asserts! (not (get executed operation-data)) err-operation-executed)
        (asserts! (not (is-operation-expired operation-id)) err-operation-expired)
        (asserts! (>= approval-count threshold) err-insufficient-approvals)
        
        (map-set operations operation-id (merge operation-data { executed: true }))
        (ok true)
    )
)

;; Process payout if operation approved
(define-public (process-payout (operation-id uint))
    (let (
        (operation-data (unwrap! (get-operation operation-id) err-invalid-operation))
        (approval-count (get approval-count operation-data))
        (threshold (var-get approval-threshold))
        (payout-target (unwrap! (get target-contact operation-data) err-invalid-operation))
        (payout-amount (unwrap! (get payout operation-data) err-invalid-operation))
    )
        (asserts! (is-lieutenant tx-sender) err-not-lieutenant)
        (asserts! (not (get executed operation-data)) err-operation-executed)
        (asserts! (not (is-operation-expired operation-id)) err-operation-expired)
        (asserts! (>= approval-count threshold) err-insufficient-approvals)
        (asserts! (is-eq (get job-type operation-data) "transfer") err-invalid-operation)
        
        (try! (stx-transfer? payout-amount (as-contract tx-sender) payout-target))
        (map-set operations operation-id (merge operation-data { executed: true }))
        (ok true)
    )
)

;; Emergency shutdown
(define-public (initiate-shutdown)
    (begin
        (asserts! (is-eq tx-sender kingpin) err-kingpin-only)
        (ok true)
    )
)