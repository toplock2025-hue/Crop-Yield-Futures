;; futures-clearing.clar
;; Margining, expiry, and cash settlement for crop yield futures

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-unauthorized (err u201))
(define-constant err-not-found (err u202))
(define-constant err-already-exists (err u203))
(define-constant err-invalid-amount (err u204))
(define-constant err-insufficient-margin (err u205))
(define-constant err-invalid-position (err u206))
(define-constant err-contract-expired (err u207))
(define-constant err-contract-not-expired (err u208))
(define-constant err-already-settled (err u209))

;; Margin requirements (in basis points)
(define-constant initial-margin-rate u2000) ;; 20%
(define-constant maintenance-margin-rate u1000) ;; 10%

;; Contract size
(define-constant contract-multiplier u1000)

;; Data Variables
(define-data-var next-contract-id uint u1)
(define-data-var total-contracts uint u0)
(define-data-var total-open-interest uint u0)
(define-data-var contract-paused bool false)

;; Data Maps

;; Futures contract specifications
(define-map futures-contracts
  { contract-id: uint }
  {
    region-id: (string-ascii 64),
    expiry-block: uint,
    strike-index: uint,
    contract-size: uint,
    settled: bool,
    settlement-index: uint,
    created-at: uint,
    creator: principal
  }
)

;; Position tracking
(define-map positions
  { contract-id: uint, trader: principal }
  {
    size: int, ;; positive = long, negative = short
    entry-index: uint,
    margin-deposited: uint,
    realized-pnl: int,
    last-mark: uint,
    opened-at: uint
  }
)

;; Margin accounts
(define-map margin-accounts
  { trader: principal }
  {
    total-deposited: uint,
    total-locked: uint,
    available: uint
  }
)

;; Settlement records
(define-map settlement-records
  { contract-id: uint, trader: principal }
  {
    final-pnl: int,
    margin-returned: uint,
    settled-at: uint
  }
)

;; Contract statistics
(define-map contract-stats
  { contract-id: uint }
  {
    total-long: uint,
    total-short: uint,
    total-volume: uint,
    num-participants: uint
  }
)

;; Authorization Functions

(define-read-only (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

;; Public Functions - Contract Creation

(define-public (create-contract
  (region-id (string-ascii 64))
  (expiry-block uint)
  (strike-index uint)
  (contract-size uint))
  (let
    (
      (contract-id (var-get next-contract-id))
    )
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (asserts! (> expiry-block burn-block-height) err-invalid-amount)
    (asserts! (> contract-size u0) err-invalid-amount)
    
    (map-set futures-contracts
      { contract-id: contract-id }
      {
        region-id: region-id,
        expiry-block: expiry-block,
        strike-index: strike-index,
        contract-size: contract-size,
        settled: false,
        settlement-index: u0,
        created-at: burn-block-height,
        creator: tx-sender
      }
    )
    
    ;; Initialize stats
    (map-set contract-stats
      { contract-id: contract-id }
      {
        total-long: u0,
        total-short: u0,
        total-volume: u0,
        num-participants: u0
      }
    )
    
    (var-set next-contract-id (+ contract-id u1))
    (var-set total-contracts (+ (var-get total-contracts) u1))
    (ok contract-id)
  )
)

;; Public Functions - Position Management

(define-public (open-position
  (contract-id uint)
  (size int)
  (entry-index uint))
  (let
    (
      (contract-data (unwrap! (map-get? futures-contracts { contract-id: contract-id }) err-not-found))
      (margin-required (unwrap-panic (calculate-required-margin (to-uint (abs size)) entry-index)))
      (account (default-to { total-deposited: u0, total-locked: u0, available: u0 }
                           (map-get? margin-accounts { trader: tx-sender })))
    )
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (asserts! (not (get settled contract-data)) err-contract-expired)
    (asserts! (< burn-block-height (get expiry-block contract-data)) err-contract-expired)
    (asserts! (not (is-eq size 0)) err-invalid-amount)
    (asserts! (>= (get available account) margin-required) err-insufficient-margin)
    
    ;; Create or update position
    (match (map-get? positions { contract-id: contract-id, trader: tx-sender })
      existing-position
        ;; Position exists, error for simplicity
        err-already-exists
      ;; New position
      (begin
        (map-set positions
          { contract-id: contract-id, trader: tx-sender }
          {
            size: size,
            entry-index: entry-index,
            margin-deposited: margin-required,
            realized-pnl: 0,
            last-mark: entry-index,
            opened-at: burn-block-height
          }
        )
        
        ;; Update margin account
        (map-set margin-accounts
          { trader: tx-sender }
          {
            total-deposited: (get total-deposited account),
            total-locked: (+ (get total-locked account) margin-required),
            available: (- (get available account) margin-required)
          }
        )
        
        ;; Update contract stats
        (match (map-get? contract-stats { contract-id: contract-id })
          stats
            (map-set contract-stats
              { contract-id: contract-id }
              {
                total-long: (if (> size 0)
                             (+ (get total-long stats) (to-uint size))
                             (get total-long stats)),
                total-short: (if (< size 0)
                              (+ (get total-short stats) (to-uint (abs size)))
                              (get total-short stats)),
                total-volume: (+ (get total-volume stats) (to-uint (abs size))),
                num-participants: (+ (get num-participants stats) u1)
              }
            )
          false
        )
        
        (var-set total-open-interest (+ (var-get total-open-interest) (to-uint (abs size))))
        (ok true)
      )
    )
  )
)

(define-public (close-position (contract-id uint) (exit-index uint))
  (let
    (
      (position (unwrap! (map-get? positions { contract-id: contract-id, trader: tx-sender }) err-not-found))
      (contract-data (unwrap! (map-get? futures-contracts { contract-id: contract-id }) err-not-found))
      (pnl (calculate-pnl (get size position) (get entry-index position) exit-index))
      (margin-to-return (get margin-deposited position))
      (account (unwrap! (map-get? margin-accounts { trader: tx-sender }) err-not-found))
    )
    (asserts! (not (get settled contract-data)) err-already-settled)
    
    ;; Remove position
    (map-delete positions { contract-id: contract-id, trader: tx-sender })
    
    ;; Update margin account
    (map-set margin-accounts
      { trader: tx-sender }
      {
        total-deposited: (get total-deposited account),
        total-locked: (- (get total-locked account) margin-to-return),
        available: (+ (get available account) margin-to-return)
      }
    )
    
    (var-set total-open-interest (- (var-get total-open-interest) (to-uint (abs (get size position)))))
    (ok pnl)
  )
)

;; Public Functions - Margin Management

(define-public (deposit-margin (amount uint))
  (let
    (
      (account (default-to { total-deposited: u0, total-locked: u0, available: u0 }
                           (map-get? margin-accounts { trader: tx-sender })))
    )
    (asserts! (> amount u0) err-invalid-amount)
    
    (map-set margin-accounts
      { trader: tx-sender }
      {
        total-deposited: (+ (get total-deposited account) amount),
        total-locked: (get total-locked account),
        available: (+ (get available account) amount)
      }
    )
    (ok true)
  )
)

(define-public (withdraw-margin (amount uint))
  (let
    (
      (account (unwrap! (map-get? margin-accounts { trader: tx-sender }) err-not-found))
    )
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (>= (get available account) amount) err-insufficient-margin)
    
    (map-set margin-accounts
      { trader: tx-sender }
      {
        total-deposited: (- (get total-deposited account) amount),
        total-locked: (get total-locked account),
        available: (- (get available account) amount)
      }
    )
    (ok true)
  )
)

;; Public Functions - Settlement

(define-public (settle-contract (contract-id uint) (final-index uint))
  (let
    (
      (contract-data (unwrap! (map-get? futures-contracts { contract-id: contract-id }) err-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (>= burn-block-height (get expiry-block contract-data)) err-contract-not-expired)
    (asserts! (not (get settled contract-data)) err-already-settled)
    
    (map-set futures-contracts
      { contract-id: contract-id }
      (merge contract-data {
        settled: true,
        settlement-index: final-index
      })
    )
    (ok true)
  )
)

(define-public (claim-settlement (contract-id uint))
  (let
    (
      (contract-data (unwrap! (map-get? futures-contracts { contract-id: contract-id }) err-not-found))
      (position (unwrap! (map-get? positions { contract-id: contract-id, trader: tx-sender }) err-not-found))
      (final-pnl (calculate-pnl (get size position) (get entry-index position) (get settlement-index contract-data)))
      (margin-return (get margin-deposited position))
      (account (unwrap! (map-get? margin-accounts { trader: tx-sender }) err-not-found))
    )
    (asserts! (get settled contract-data) err-contract-not-expired)
    
    ;; Record settlement
    (map-set settlement-records
      { contract-id: contract-id, trader: tx-sender }
      {
        final-pnl: final-pnl,
        margin-returned: margin-return,
        settled-at: burn-block-height
      }
    )
    
    ;; Delete position
    (map-delete positions { contract-id: contract-id, trader: tx-sender })
    
    ;; Update margin account
    (map-set margin-accounts
      { trader: tx-sender }
      {
        total-deposited: (get total-deposited account),
        total-locked: (- (get total-locked account) margin-return),
        available: (+ (get available account) margin-return)
      }
    )
    
    (ok final-pnl)
  )
)

;; Toggle contract pause
(define-public (toggle-pause)
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Read-only Functions

(define-read-only (get-contract-details (contract-id uint))
  (ok (map-get? futures-contracts { contract-id: contract-id }))
)

(define-read-only (get-position (contract-id uint) (trader principal))
  (ok (map-get? positions { contract-id: contract-id, trader: trader }))
)

(define-read-only (get-margin-account (trader principal))
  (ok (map-get? margin-accounts { trader: trader }))
)

(define-read-only (get-settlement-record (contract-id uint) (trader principal))
  (ok (map-get? settlement-records { contract-id: contract-id, trader: trader }))
)

(define-read-only (calculate-required-margin (size uint) (index-value uint))
  (ok (/ (* (* size index-value) initial-margin-rate) u10000))
)

(define-read-only (calculate-pnl (size int) (entry-index uint) (exit-index uint))
  (if (> size 0)
    ;; Long position
    (if (> exit-index entry-index)
      (* size (to-int (- exit-index entry-index)))
      (* size (- 0 (to-int (- entry-index exit-index)))))
    ;; Short position
    (if (> entry-index exit-index)
      (* (abs size) (to-int (- entry-index exit-index)))
      (* (abs size) (- 0 (to-int (- exit-index entry-index)))))
  )
)

(define-read-only (get-contract-stats (contract-id uint))
  (ok (map-get? contract-stats { contract-id: contract-id }))
)

(define-read-only (get-system-stats)
  (ok {
    total-contracts: (var-get total-contracts),
    total-open-interest: (var-get total-open-interest),
    paused: (var-get contract-paused)
  })
)

;; Helper to convert int to uint (absolute value)
(define-private (abs (value int))
  (if (>= value 0)
    value
    (- 0 value)
  )
)

;; title: futures-clearing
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

