;; yield-index-oracle.clar
;; NDVI-derived yield index per region from satellite data

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-unauthorized (err u101))
(define-constant err-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-index (err u104))
(define-constant err-invalid-region (err u105))
(define-constant err-stale-data (err u106))

;; Index bounds (0-10,000 representing NDVI * 10,000)
(define-constant min-index u0)
(define-constant max-index u10000)

;; Maximum age for index data (in blocks)
(define-constant max-index-age u144) ;; ~24 hours

;; Data Variables
(define-data-var authorized-oracles (list 10 principal) (list))
(define-data-var total-regions uint u0)
(define-data-var total-indices-published uint u0)
(define-data-var contract-paused bool false)

;; Data Maps

;; Regional metadata
(define-map regions
  { region-id: (string-ascii 64) }
  {
    name: (string-ascii 128),
    crop-type: (string-ascii 32),
    area-km2: uint,
    baseline-index: uint,
    active: bool,
    created-at: uint,
    last-updated: uint
  }
)

;; Current yield index per region
(define-map current-indices
  { region-id: (string-ascii 64) }
  {
    index-value: uint,
    publisher: principal,
    timestamp: uint,
    block-height: uint,
    confidence: uint ;; 0-100 representing confidence level
  }
)

;; Historical indices (last 10 readings per region)
(define-map historical-indices
  { region-id: (string-ascii 64), sequence: uint }
  {
    index-value: uint,
    timestamp: uint,
    block-height: uint,
    publisher: principal
  }
)

;; Track history sequence per region
(define-map index-sequence
  { region-id: (string-ascii 64) }
  { current-sequence: uint }
)

;; Oracle performance tracking
(define-map oracle-stats
  { oracle: principal }
  {
    total-submissions: uint,
    regions-covered: uint,
    last-submission: uint,
    active: bool
  }
)

;; Authorization Functions

(define-read-only (is-contract-owner)
  (is-eq tx-sender contract-owner)
)

(define-read-only (is-authorized-oracle (oracle principal))
  (is-some (index-of (var-get authorized-oracles) oracle))
)

;; Public Functions - Oracle Management

(define-public (add-oracle (oracle principal))
  (begin
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (not (is-authorized-oracle oracle)) err-already-exists)
    (var-set authorized-oracles 
      (unwrap-panic (as-max-len? (append (var-get authorized-oracles) oracle) u10)))
    
    ;; Initialize oracle stats
    (map-set oracle-stats
      { oracle: oracle }
      {
        total-submissions: u0,
        regions-covered: u0,
        last-submission: u0,
        active: true
      }
    )
    (ok true)
  )
)

(define-public (deactivate-oracle (oracle principal))
  (let
    (
      (stats (unwrap! (map-get? oracle-stats { oracle: oracle }) err-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (map-set oracle-stats
      { oracle: oracle }
      (merge stats { active: false })
    )
    (ok true)
  )
)

;; Public Functions - Region Management

(define-public (register-region
  (region-id (string-ascii 64))
  (name (string-ascii 128))
  (crop-type (string-ascii 32))
  (area-km2 uint)
  (baseline-index uint))
  (begin
    (asserts! (or (is-contract-owner) (is-authorized-oracle tx-sender)) err-unauthorized)
    (asserts! (is-none (map-get? regions { region-id: region-id })) err-already-exists)
    (asserts! (and (>= baseline-index min-index) (<= baseline-index max-index)) err-invalid-index)
    
    (map-set regions
      { region-id: region-id }
      {
        name: name,
        crop-type: crop-type,
        area-km2: area-km2,
        baseline-index: baseline-index,
        active: true,
        created-at: burn-block-height,
        last-updated: burn-block-height
      }
    )
    
    ;; Initialize sequence tracking
    (map-set index-sequence
      { region-id: region-id }
      { current-sequence: u0 }
    )
    
    (var-set total-regions (+ (var-get total-regions) u1))
    (ok true)
  )
)

(define-public (update-region-metadata
  (region-id (string-ascii 64))
  (name (string-ascii 128))
  (baseline-index uint))
  (let
    (
      (region (unwrap! (map-get? regions { region-id: region-id }) err-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (asserts! (and (>= baseline-index min-index) (<= baseline-index max-index)) err-invalid-index)
    
    (map-set regions
      { region-id: region-id }
      (merge region {
        name: name,
        baseline-index: baseline-index,
        last-updated: burn-block-height
      })
    )
    (ok true)
  )
)

(define-public (toggle-region-status (region-id (string-ascii 64)))
  (let
    (
      (region (unwrap! (map-get? regions { region-id: region-id }) err-not-found))
    )
    (asserts! (is-contract-owner) err-owner-only)
    (map-set regions
      { region-id: region-id }
      (merge region { active: (not (get active region)) })
    )
    (ok (not (get active region)))
  )
)

;; Public Functions - Index Publishing

(define-public (publish-index
  (region-id (string-ascii 64))
  (index-value uint)
  (timestamp uint)
  (confidence uint))
  (let
    (
      (region (unwrap! (map-get? regions { region-id: region-id }) err-invalid-region))
      (seq (default-to { current-sequence: u0 } (map-get? index-sequence { region-id: region-id })))
      (next-seq (mod (+ (get current-sequence seq) u1) u10))
    )
    (asserts! (not (var-get contract-paused)) err-unauthorized)
    (asserts! (is-authorized-oracle tx-sender) err-unauthorized)
    (asserts! (get active region) err-invalid-region)
    (asserts! (and (>= index-value min-index) (<= index-value max-index)) err-invalid-index)
    (asserts! (<= confidence u100) err-invalid-index)
    
    ;; Update current index
    (map-set current-indices
      { region-id: region-id }
      {
        index-value: index-value,
        publisher: tx-sender,
        timestamp: timestamp,
        block-height: burn-block-height,
        confidence: confidence
      }
    )
    
    ;; Store in historical data
    (map-set historical-indices
      { region-id: region-id, sequence: next-seq }
      {
        index-value: index-value,
        timestamp: timestamp,
        block-height: burn-block-height,
        publisher: tx-sender
      }
    )
    
    ;; Update sequence
    (map-set index-sequence
      { region-id: region-id }
      { current-sequence: next-seq }
    )
    
    ;; Update oracle stats
    (match (map-get? oracle-stats { oracle: tx-sender })
      stats
        (map-set oracle-stats
          { oracle: tx-sender }
          (merge stats {
            total-submissions: (+ (get total-submissions stats) u1),
            last-submission: burn-block-height
          })
        )
      false
    )
    
    ;; Update region last-updated
    (map-set regions
      { region-id: region-id }
      (merge region { last-updated: burn-block-height })
    )
    
    (var-set total-indices-published (+ (var-get total-indices-published) u1))
    (ok index-value)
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

(define-read-only (get-current-index (region-id (string-ascii 64)))
  (ok (map-get? current-indices { region-id: region-id }))
)

(define-read-only (get-region-details (region-id (string-ascii 64)))
  (ok (map-get? regions { region-id: region-id }))
)

(define-read-only (get-historical-index (region-id (string-ascii 64)) (sequence uint))
  (ok (map-get? historical-indices { region-id: region-id, sequence: sequence }))
)

(define-read-only (is-index-fresh (region-id (string-ascii 64)))
  (match (map-get? current-indices { region-id: region-id })
    index-data
      (ok (<= (- burn-block-height (get block-height index-data)) max-index-age))
    (ok false)
  )
)

(define-read-only (get-oracle-stats (oracle principal))
  (ok (map-get? oracle-stats { oracle: oracle }))
)

(define-read-only (get-authorized-oracles)
  (ok (var-get authorized-oracles))
)

(define-read-only (calculate-yield-deviation (region-id (string-ascii 64)))
  (match (map-get? current-indices { region-id: region-id })
    index-data
      (match (map-get? regions { region-id: region-id })
        region-data
          (let
            (
              (current (get index-value index-data))
              (baseline (get baseline-index region-data))
            )
            (ok {
              current-index: current,
              baseline-index: baseline,
              deviation-points: (if (> current baseline)
                                 (- current baseline)
                                 (- baseline current)),
              deviation-pct: (if (> baseline u0)
                              (/ (* (if (> current baseline)
                                       (- current baseline)
                                       (- baseline current)) u100) baseline)
                              u0),
              above-baseline: (> current baseline)
            })
          )
        (err err-not-found)
      )
    (err err-not-found)
  )
)

(define-read-only (get-average-index (region-id (string-ascii 64)) (num-readings uint))
  (let
    (
      (limited-readings (if (<= num-readings u10) num-readings u10))
      (sum-0 (get-index-at-seq region-id u0))
      (sum-1 (+ sum-0 (get-index-at-seq region-id u1)))
      (sum-2 (+ sum-1 (get-index-at-seq region-id u2)))
      (sum-3 (+ sum-2 (get-index-at-seq region-id u3)))
      (sum-4 (+ sum-3 (get-index-at-seq region-id u4)))
      (sum-5 (+ sum-4 (get-index-at-seq region-id u5)))
      (sum-6 (+ sum-5 (get-index-at-seq region-id u6)))
      (sum-7 (+ sum-6 (get-index-at-seq region-id u7)))
      (sum-8 (+ sum-7 (get-index-at-seq region-id u8)))
      (sum-9 (+ sum-8 (get-index-at-seq region-id u9)))
    )
    (ok (if (> limited-readings u0) (/ sum-9 limited-readings) u0))
  )
)

(define-private (get-index-at-seq (region-id (string-ascii 64)) (seq uint))
  (match (map-get? historical-indices { region-id: region-id, sequence: seq })
    hist-data (get index-value hist-data)
    u0
  )
)

(define-read-only (get-contract-stats)
  (ok {
    total-regions: (var-get total-regions),
    total-indices-published: (var-get total-indices-published),
    total-oracles: (len (var-get authorized-oracles)),
    paused: (var-get contract-paused)
  })
)

;; title: yield-index-oracle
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

