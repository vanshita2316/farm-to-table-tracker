;; FarmToTable Tracker Contract
;; Complete food traceability from farm to consumer with quality and safety verification

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-product-not-found (err u102))
(define-constant err-invalid-data (err u103))

;; Data structures
(define-map products
  { product-id: uint }
  {
    farmer: principal,
    product-name: (string-ascii 50),
    origin-location: (string-ascii 100),
    harvest-date: uint,
    quality-score: uint,
    safety-certifications: (list 5 (string-ascii 30)),
    current-location: (string-ascii 100),
    status: (string-ascii 50),
    last-updated: uint
  }
)

(define-map supply-chain-log
  { product-id: uint, log-id: uint }
  {
    timestamp: uint,
    location: (string-ascii 100),
    handler: principal,
    action: (string-ascii 50),
    temperature: (optional uint),
    quality-check: (optional uint),
    notes: (string-ascii 200)
  }
)

;; Counters
(define-data-var next-product-id uint u1)
(define-data-var total-products uint u0)

;; Function 1: Register Food Product
;; Registers a new food product from farm with initial traceability data
(define-public (register-food-product 
    (product-name (string-ascii 50))
    (origin-location (string-ascii 100))
    (harvest-date uint)
    (quality-score uint)
    (safety-certifications (list 5 (string-ascii 30))))
  (let ((product-id (var-get next-product-id)))
    (begin
      ;; Validate input data
      (asserts! (> (len product-name) u0) err-invalid-data)
      (asserts! (> (len origin-location) u0) err-invalid-data)
      (asserts! (and (>= quality-score u1) (<= quality-score u10)) err-invalid-data)
      (asserts! (> harvest-date u0) err-invalid-data)
      
      ;; Register the product
      (map-set products
        { product-id: product-id }
        {
          farmer: tx-sender,
          product-name: product-name,
          origin-location: origin-location,
          harvest-date: harvest-date,
          quality-score: quality-score,
          safety-certifications: safety-certifications,
          current-location: origin-location,
          status: "harvested",
          last-updated: stacks-block-height
        }
      )
      
      ;; Create initial supply chain log entry
      (map-set supply-chain-log
        { product-id: product-id, log-id: u1 }
        {
          timestamp: stacks-block-height,
          location: origin-location,
          handler: tx-sender,
          action: "harvest-registered",
          temperature: none,
          quality-check: (some quality-score),
          notes: "Initial product registration at farm"
        }
      )
      
      ;; Initialize log count for this product
      (map-set product-log-counts product-id u1)
      
      ;; Update counters
      (var-set next-product-id (+ product-id u1))
      (var-set total-products (+ (var-get total-products) u1))
      
      ;; Print event for tracking
      (print {
        event: "product-registered",
        product-id: product-id,
        farmer: tx-sender,
        product-name: product-name,
        quality-score: quality-score
      })
      
      (ok product-id)
    )
  )
)

;; Function 2: Update Supply Chain Status
;; Updates the location and status of a food product as it moves through the supply chain
(define-public (update-supply-chain-status
    (product-id uint)
    (new-location (string-ascii 100))
    (action (string-ascii 50))
    (temperature (optional uint))
    (quality-check (optional uint))
    (notes (string-ascii 200)))
  (let ((product-data (map-get? products { product-id: product-id })))
    (begin
      ;; Validate product exists
      (asserts! (is-some product-data) err-product-not-found)
      
      ;; Validate input data
      (asserts! (> (len new-location) u0) err-invalid-data)
      (asserts! (> (len action) u0) err-invalid-data)
      
      ;; Update product location and status
      (map-set products
        { product-id: product-id }
        (merge (unwrap-panic product-data)
          {
            current-location: new-location,
            status: action,
            last-updated: stacks-block-height
          }
        )
      )
      
      ;; Add supply chain log entry
      (let ((log-count (+ u1 (get-supply-chain-count product-id))))
        (map-set supply-chain-log
          { product-id: product-id, log-id: log-count }
          {
            timestamp: stacks-block-height,
            location: new-location,
            handler: tx-sender,
            action: action,
            temperature: temperature,
            quality-check: quality-check,
            notes: notes
          }
        )
        ;; Update the log count for this product
        (map-set product-log-counts product-id log-count)
      )
      
      ;; Print event for tracking
      (print {
        event: "supply-chain-updated",
        product-id: product-id,
        handler: tx-sender,
        location: new-location,
        action: action
      })
      
      (ok true)
    )
  )
)

;; Data map to track log counts for each product
(define-map product-log-counts uint uint)

;; Helper function to get supply chain log count for a product
(define-private (get-supply-chain-count (product-id uint))
  (default-to u0 (map-get? product-log-counts product-id))
)

;; Read-only functions for data retrieval
(define-read-only (get-product-info (product-id uint))
  (ok (map-get? products { product-id: product-id })))

(define-read-only (get-supply-chain-log (product-id uint) (log-id uint))
  (ok (map-get? supply-chain-log { product-id: product-id, log-id: log-id })))

(define-read-only (get-total-products)
  (ok (var-get total-products)))