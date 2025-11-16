;; Housing Rent-to-Own Program Smart Contract
;; A system that allows tenants to accumulate equity through monthly rent payments
;; and eventually gain full ownership of the property.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-invalid-duration (err u105))
(define-constant err-property-not-available (err u106))
(define-constant err-agreement-exists (err u107))
(define-constant err-no-agreement (err u108))
(define-constant err-insufficient-payment (err u109))
(define-constant err-already-paid (err u110))
(define-constant err-not-eligible (err u111))
(define-constant err-transfer-failed (err u112))
(define-constant err-invalid-status (err u113))

;; Data Variables
(define-data-var property-nonce uint u0)
(define-data-var agreement-nonce uint u0)
(define-data-var payment-nonce uint u0)

;; Data Maps

;; Property details
(define-map properties
  { property-id: uint }
  {
    owner: principal,
    total-price: uint,
    monthly-amount: uint,
    duration-months: uint,
    address: (string-ascii 256),
    property-type: (string-ascii 64),
    is-available: bool,
    created-at: uint
  }
)

;; Rent-to-own agreements
(define-map agreements
  { agreement-id: uint }
  {
    property-id: uint,
    tenant: principal,
    landlord: principal,
    start-block: uint,
    total-price: uint,
    monthly-amount: uint,
    duration-months: uint,
    payments-made: uint,
    total-paid: uint,
    equity-percentage: uint,
    is-active: bool,
    ownership-transferred: bool
  }
)

;; Track agreements by tenant
(define-map tenant-agreements
  { tenant: principal }
  { agreement-id: uint }
)

;; Track agreements by property
(define-map property-agreements
  { property-id: uint }
  { agreement-id: uint }
)

;; Payment records
(define-map payments
  { payment-id: uint }
  {
    agreement-id: uint,
    tenant: principal,
    amount: uint,
    payment-number: uint,
    block-height: uint,
    is-verified: bool
  }
)

;; Track payment count per agreement
(define-map agreement-payment-count
  { agreement-id: uint }
  { count: uint }
)

;; Public Functions

;; Register a new property for rent-to-own
(define-public (register-property (total-price uint) (monthly-amount uint) (duration-months uint) (address (string-ascii 256)) (property-type (string-ascii 64)))
  (let
    (
      (property-id (+ (var-get property-nonce) u1))
    )
    (asserts! (> total-price u0) err-invalid-amount)
    (asserts! (> monthly-amount u0) err-invalid-amount)
    (asserts! (> duration-months u0) err-invalid-duration)
    (asserts! (<= duration-months u360) err-invalid-duration)
    
    (map-set properties
      { property-id: property-id }
      {
        owner: tx-sender,
        total-price: total-price,
        monthly-amount: monthly-amount,
        duration-months: duration-months,
        address: address,
        property-type: property-type,
        is-available: true,
        created-at: stacks-block-height
      }
    )
    
    (var-set property-nonce property-id)
    (ok property-id)
  )
)

;; Create a rent-to-own agreement
(define-public (create-agreement (property-id uint))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
      (agreement-id (+ (var-get agreement-nonce) u1))
      (existing-tenant-agreement (map-get? tenant-agreements { tenant: tx-sender }))
    )
    (asserts! (get is-available property) err-property-not-available)
    (asserts! (is-none existing-tenant-agreement) err-agreement-exists)
    (asserts! (not (is-eq tx-sender (get owner property))) err-unauthorized)
    
    (map-set agreements
      { agreement-id: agreement-id }
      {
        property-id: property-id,
        tenant: tx-sender,
        landlord: (get owner property),
        start-block: stacks-block-height,
        total-price: (get total-price property),
        monthly-amount: (get monthly-amount property),
        duration-months: (get duration-months property),
        payments-made: u0,
        total-paid: u0,
        equity-percentage: u0,
        is-active: true,
        ownership-transferred: false
      }
    )
    
    (map-set tenant-agreements
      { tenant: tx-sender }
      { agreement-id: agreement-id }
    )
    
    (map-set property-agreements
      { property-id: property-id }
      { agreement-id: agreement-id }
    )
    
    (map-set properties
      { property-id: property-id }
      (merge property { is-available: false })
    )
    
    (map-set agreement-payment-count
      { agreement-id: agreement-id }
      { count: u0 }
    )
    
    (var-set agreement-nonce agreement-id)
    (ok agreement-id)
  )
)

;; Submit monthly rent payment
(define-public (submit-payment (agreement-id uint))
  (let
    (
      (agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) err-not-found))
      (payment-id (+ (var-get payment-nonce) u1))
      (current-payments (get payments-made agreement))
      (new-payment-count (+ current-payments u1))
      (new-total-paid (+ (get total-paid agreement) (get monthly-amount agreement)))
      (new-equity (calculate-equity new-total-paid (get total-price agreement)))
    )
    (asserts! (is-eq tx-sender (get tenant agreement)) err-unauthorized)
    (asserts! (get is-active agreement) err-invalid-status)
    (asserts! (< current-payments (get duration-months agreement)) err-already-paid)
    
    (try! (stx-transfer? (get monthly-amount agreement) tx-sender (get landlord agreement)))
    
    (map-set payments
      { payment-id: payment-id }
      {
        agreement-id: agreement-id,
        tenant: tx-sender,
        amount: (get monthly-amount agreement),
        payment-number: new-payment-count,
        block-height: stacks-block-height,
        is-verified: true
      }
    )
    
    (map-set agreements
      { agreement-id: agreement-id }
      (merge agreement {
        payments-made: new-payment-count,
        total-paid: new-total-paid,
        equity-percentage: new-equity
      })
    )
    
    (map-set agreement-payment-count
      { agreement-id: agreement-id }
      { count: new-payment-count }
    )
    
    (var-set payment-nonce payment-id)
    (ok payment-id)
  )
)

;; Transfer ownership to tenant after full payment
(define-public (transfer-ownership (agreement-id uint))
  (let
    (
      (agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) err-not-found))
      (property (unwrap! (map-get? properties { property-id: (get property-id agreement) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get tenant agreement)) err-unauthorized)
    (asserts! (get is-active agreement) err-invalid-status)
    (asserts! (not (get ownership-transferred agreement)) err-transfer-failed)
    (asserts! (>= (get payments-made agreement) (get duration-months agreement)) err-not-eligible)
    (asserts! (>= (get total-paid agreement) (get total-price agreement)) err-not-eligible)
    
    (map-set agreements
      { agreement-id: agreement-id }
      (merge agreement {
        is-active: false,
        ownership-transferred: true,
        equity-percentage: u100
      })
    )
    
    (map-set properties
      { property-id: (get property-id agreement) }
      (merge property { owner: (get tenant agreement) })
    )
    
    (ok true)
  )
)

;; Cancel agreement (only by landlord before first payment)
(define-public (cancel-agreement (agreement-id uint))
  (let
    (
      (agreement (unwrap! (map-get? agreements { agreement-id: agreement-id }) err-not-found))
      (property (unwrap! (map-get? properties { property-id: (get property-id agreement) }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get landlord agreement)) err-unauthorized)
    (asserts! (is-eq (get payments-made agreement) u0) err-invalid-status)
    (asserts! (get is-active agreement) err-invalid-status)
    
    (map-set agreements
      { agreement-id: agreement-id }
      (merge agreement { is-active: false })
    )
    
    (map-set properties
      { property-id: (get property-id agreement) }
      (merge property { is-available: true })
    )
    
    (map-delete tenant-agreements { tenant: (get tenant agreement) })
    (map-delete property-agreements { property-id: (get property-id agreement) })
    
    (ok true)
  )
)

;; Update property availability
(define-public (update-property-availability (property-id uint) (available bool))
  (let
    (
      (property (unwrap! (map-get? properties { property-id: property-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner property)) err-unauthorized)
    
    (map-set properties
      { property-id: property-id }
      (merge property { is-available: available })
    )
    (ok true)
  )
)

;; Read-only Functions

;; Get property details
(define-read-only (get-property (property-id uint))
  (map-get? properties { property-id: property-id })
)

;; Get agreement details
(define-read-only (get-agreement (agreement-id uint))
  (map-get? agreements { agreement-id: agreement-id })
)

;; Get tenant's agreement
(define-read-only (get-tenant-agreement (tenant principal))
  (match (map-get? tenant-agreements { tenant: tenant })
    tenant-data (map-get? agreements { agreement-id: (get agreement-id tenant-data) })
    none
  )
)

;; Get property agreement
(define-read-only (get-property-agreement (property-id uint))
  (match (map-get? property-agreements { property-id: property-id })
    property-data (map-get? agreements { agreement-id: (get agreement-id property-data) })
    none
  )
)

;; Get payment details
(define-read-only (get-payment (payment-id uint))
  (map-get? payments { payment-id: payment-id })
)

;; Get payment count for agreement
(define-read-only (get-payment-count (agreement-id uint))
  (default-to { count: u0 } (map-get? agreement-payment-count { agreement-id: agreement-id }))
)

;; Calculate equity percentage
(define-read-only (calculate-equity (total-paid uint) (total-price uint))
  (if (is-eq total-price u0)
    u0
    (/ (* total-paid u100) total-price)
  )
)

;; Check if tenant can transfer ownership
(define-read-only (can-transfer-ownership (agreement-id uint))
  (match (map-get? agreements { agreement-id: agreement-id })
    agreement
      (and
        (get is-active agreement)
        (not (get ownership-transferred agreement))
        (>= (get payments-made agreement) (get duration-months agreement))
        (>= (get total-paid agreement) (get total-price agreement))
      )
    false
  )
)

;; Get remaining payments
(define-read-only (get-remaining-payments (agreement-id uint))
  (match (map-get? agreements { agreement-id: agreement-id })
    agreement
      (if (>= (get payments-made agreement) (get duration-months agreement))
        u0
        (- (get duration-months agreement) (get payments-made agreement))
      )
    u0
  )
)

;; Get remaining balance
(define-read-only (get-remaining-balance (agreement-id uint))
  (match (map-get? agreements { agreement-id: agreement-id })
    agreement
      (if (>= (get total-paid agreement) (get total-price agreement))
        u0
        (- (get total-price agreement) (get total-paid agreement))
      )
    u0
  )
)

;; Get total properties count
(define-read-only (get-property-count)
  (var-get property-nonce)
)

;; Get total agreements count
(define-read-only (get-agreement-count)
  (var-get agreement-nonce)
)

;; Get total payments count
(define-read-only (get-payment-count-total)
  (var-get payment-nonce)
)

;; Check if property is available
(define-read-only (is-property-available (property-id uint))
  (match (map-get? properties { property-id: property-id })
    property (get is-available property)
    false
  )
)

;; Check if agreement is active
(define-read-only (is-agreement-active (agreement-id uint))
  (match (map-get? agreements { agreement-id: agreement-id })
    agreement (get is-active agreement)
    false
  )
)

;; Get next payment amount for agreement
(define-read-only (get-next-payment-amount (agreement-id uint))
  (match (map-get? agreements { agreement-id: agreement-id })
    agreement
      (if (and (get is-active agreement) (< (get payments-made agreement) (get duration-months agreement)))
        (some (get monthly-amount agreement))
        none
      )
    none
  )
)

;; title: housing-rent-to-own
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

