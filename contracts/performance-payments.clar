;; performance-payments.clar
;; Pay per verified AF of recharge under specified water quality standards

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u400))
(define-constant err-insufficient-funds (err u401))
(define-constant err-payment-not-found (err u402))
(define-constant err-already-paid (err u403))
(define-constant err-quality-not-met (err u404))
(define-constant err-not-verified (err u405))

;; Payment rate per AF (in micro-STX)
(define-constant DEFAULT-RATE-PER-AF u1000000)

;; Water quality thresholds
(define-constant MAX-CONDUCTIVITY u1500)
(define-constant MAX-TURBIDITY u50)

;; Data Variables
(define-data-var payment-nonce uint u0)
(define-data-var contract-balance uint u0)
(define-data-var rate-per-af uint DEFAULT-RATE-PER-AF)

;; Data Maps
(define-map payment-records
  { payment-id: uint }
  {
    recipient: principal,
    facility-id: uint,
    recharge-volume: uint,
    conductivity: uint,
    turbidity: uint,
    payment-amount: uint,
    paid: bool,
    payment-height: uint,
    verified-recharge: bool
  }
)

(define-map recipient-totals
  { recipient: principal }
  {
    total-payments: uint,
    total-volume: uint,
    payment-count: uint
  }
)

(define-map quality-standards
  { facility-id: uint }
  {
    max-conductivity: uint,
    max-turbidity: uint,
    min-recharge-volume: uint
  }
)

;; Read-only functions
(define-read-only (get-payment-record (payment-id uint))
  (map-get? payment-records { payment-id: payment-id })
)

(define-read-only (get-recipient-totals (recipient principal))
  (map-get? recipient-totals { recipient: recipient })
)

(define-read-only (get-contract-balance)
  (var-get contract-balance)
)

(define-read-only (get-current-rate)
  (var-get rate-per-af)
)

(define-read-only (get-quality-standards (facility-id uint))
  (map-get? quality-standards { facility-id: facility-id })
)

(define-read-only (calculate-payment (recharge-volume uint))
  (* recharge-volume (var-get rate-per-af))
)

(define-read-only (check-water-quality
  (facility-id uint)
  (conductivity uint)
  (turbidity uint)
)
  (let
    (
      (standards (default-to
        { max-conductivity: MAX-CONDUCTIVITY, max-turbidity: MAX-TURBIDITY, min-recharge-volume: u0 }
        (get-quality-standards facility-id)))
    )
    (and
      (<= conductivity (get max-conductivity standards))
      (<= turbidity (get max-turbidity standards))
    )
  )
)

;; Public functions
(define-public (fund-contract (amount uint))
  (begin
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (ok true)
  )
)

(define-public (create-payment
  (recipient principal)
  (facility-id uint)
  (recharge-volume uint)
  (conductivity uint)
  (turbidity uint)
)
  (let
    (
      (payment-id (+ (var-get payment-nonce) u1))
      (payment-amount (calculate-payment recharge-volume))
      (quality-met (check-water-quality facility-id conductivity turbidity))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! quality-met err-quality-not-met)
    
    (map-set payment-records
      { payment-id: payment-id }
      {
        recipient: recipient,
        facility-id: facility-id,
        recharge-volume: recharge-volume,
        conductivity: conductivity,
        turbidity: turbidity,
        payment-amount: payment-amount,
        paid: false,
        payment-height: u0,
        verified-recharge: false
      }
    )
    
    (var-set payment-nonce payment-id)
    (ok payment-id)
  )
)

(define-public (verify-and-pay (payment-id uint))
  (let
    (
      (payment (unwrap! (get-payment-record payment-id) err-payment-not-found))
      (current-totals (default-to
        { total-payments: u0, total-volume: u0, payment-count: u0 }
        (get-recipient-totals (get recipient payment))))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get paid payment)) err-already-paid)
    (asserts! (>= (var-get contract-balance) (get payment-amount payment)) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? (get payment-amount payment) tx-sender (get recipient payment))))
    
    (map-set payment-records
      { payment-id: payment-id }
      (merge payment {
        paid: true,
        payment-height: stacks-block-height,
        verified-recharge: true
      })
    )
    
    (map-set recipient-totals
      { recipient: (get recipient payment) }
      {
        total-payments: (+ (get total-payments current-totals) (get payment-amount payment)),
        total-volume: (+ (get total-volume current-totals) (get recharge-volume payment)),
        payment-count: (+ (get payment-count current-totals) u1)
      }
    )
    
    (var-set contract-balance (- (var-get contract-balance) (get payment-amount payment)))
    (ok true)
  )
)

(define-public (set-rate-per-af (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set rate-per-af new-rate)
    (ok true)
  )
)

(define-public (set-quality-standards
  (facility-id uint)
  (max-conductivity uint)
  (max-turbidity uint)
  (min-recharge-volume uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set quality-standards
      { facility-id: facility-id }
      {
        max-conductivity: max-conductivity,
        max-turbidity: max-turbidity,
        min-recharge-volume: min-recharge-volume
      }
    )
    (ok true)
  )
)

(define-public (bulk-verify-payments (payment-ids (list 10 uint)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map verify-payment-helper payment-ids))
  )
)

;; Private functions
(define-private (verify-payment-helper (payment-id uint))
  (match (get-payment-record payment-id)
    payment
      (begin
        (map-set payment-records
          { payment-id: payment-id }
          (merge payment { verified-recharge: true })
        )
        true
      )
    false
  )
)

