;; recharge-accounting.clar
;; Net infiltration and storage change with losses and return flow calculations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u300))
(define-constant err-not-authorized (err u301))
(define-constant err-invalid-data (err u302))
(define-constant err-record-not-found (err u303))
(define-constant err-already-verified (err u304))

;; Data Variables
(define-data-var accounting-nonce uint u0)
(define-data-var total-recharge uint u0)

;; Data Maps
(define-map recharge-records
  { record-id: uint }
  {
    facility-id: uint,
    period-start: uint,
    period-end: uint,
    gross-inflow: uint,
    evaporation-loss: uint,
    seepage-loss: uint,
    return-flow: uint,
    net-recharge: uint,
    recorded-by: principal,
    verified: bool,
    verification-height: uint
  }
)

(define-map facility-totals
  { facility-id: uint }
  {
    total-gross-inflow: uint,
    total-losses: uint,
    total-net-recharge: uint,
    record-count: uint,
    last-updated: uint
  }
)

(define-map authorized-accountants
  { accountant: principal }
  { authorized: bool }
)

(define-map water-balance
  { facility-id: uint, period: uint }
  {
    inflow-volume: uint,
    outflow-volume: uint,
    storage-change: uint,
    balance-verified: bool
  }
)

;; Read-only functions
(define-read-only (get-recharge-record (record-id uint))
  (map-get? recharge-records { record-id: record-id })
)

(define-read-only (get-facility-totals (facility-id uint))
  (map-get? facility-totals { facility-id: facility-id })
)

(define-read-only (get-total-recharge)
  (var-get total-recharge)
)

(define-read-only (is-accountant-authorized (accountant principal))
  (default-to false
    (get authorized (map-get? authorized-accountants { accountant: accountant }))
  )
)

(define-read-only (get-water-balance (facility-id uint) (period uint))
  (map-get? water-balance { facility-id: facility-id, period: period })
)

(define-read-only (calculate-net-recharge
  (gross-inflow uint)
  (evaporation uint)
  (seepage uint)
  (return-flow uint)
)
  (let
    (
      (total-losses (+ (+ evaporation seepage) return-flow))
    )
    (if (>= gross-inflow total-losses)
      (ok (- gross-inflow total-losses))
      (err err-invalid-data)
    )
  )
)

;; Public functions
(define-public (record-recharge
  (facility-id uint)
  (period-start uint)
  (period-end uint)
  (gross-inflow uint)
  (evaporation-loss uint)
  (seepage-loss uint)
  (return-flow uint)
)
  (let
    (
      (record-id (+ (var-get accounting-nonce) u1))
      (total-losses (+ (+ evaporation-loss seepage-loss) return-flow))
      (net-recharge (if (>= gross-inflow total-losses)
                       (- gross-inflow total-losses)
                       u0))
      (current-totals (default-to
        { total-gross-inflow: u0, total-losses: u0, total-net-recharge: u0, record-count: u0, last-updated: u0 }
        (get-facility-totals facility-id)))
    )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (is-accountant-authorized tx-sender))
              err-not-authorized)
    (asserts! (> period-end period-start) err-invalid-data)
    (asserts! (>= gross-inflow total-losses) err-invalid-data)
    
    (map-set recharge-records
      { record-id: record-id }
      {
        facility-id: facility-id,
        period-start: period-start,
        period-end: period-end,
        gross-inflow: gross-inflow,
        evaporation-loss: evaporation-loss,
        seepage-loss: seepage-loss,
        return-flow: return-flow,
        net-recharge: net-recharge,
        recorded-by: tx-sender,
        verified: false,
        verification-height: u0
      }
    )
    
    (map-set facility-totals
      { facility-id: facility-id }
      {
        total-gross-inflow: (+ (get total-gross-inflow current-totals) gross-inflow),
        total-losses: (+ (get total-losses current-totals) total-losses),
        total-net-recharge: (+ (get total-net-recharge current-totals) net-recharge),
        record-count: (+ (get record-count current-totals) u1),
        last-updated: stacks-block-height
      }
    )
    
    (var-set accounting-nonce record-id)
    (ok record-id)
  )
)

(define-public (verify-recharge-record (record-id uint))
  (let
    (
      (record (unwrap! (get-recharge-record record-id) err-record-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get verified record)) err-already-verified)
    
    (map-set recharge-records
      { record-id: record-id }
      (merge record { verified: true, verification-height: stacks-block-height })
    )
    
    (var-set total-recharge (+ (var-get total-recharge) (get net-recharge record)))
    (ok true)
  )
)

(define-public (record-water-balance
  (facility-id uint)
  (period uint)
  (inflow-volume uint)
  (outflow-volume uint)
  (storage-change uint)
)
  (begin
    (asserts! (or (is-eq tx-sender contract-owner)
                  (is-accountant-authorized tx-sender))
              err-not-authorized)
    
    (map-set water-balance
      { facility-id: facility-id, period: period }
      {
        inflow-volume: inflow-volume,
        outflow-volume: outflow-volume,
        storage-change: storage-change,
        balance-verified: false
      }
    )
    (ok true)
  )
)

(define-public (verify-water-balance (facility-id uint) (period uint))
  (let
    (
      (balance (unwrap! (get-water-balance facility-id period) err-record-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set water-balance
      { facility-id: facility-id, period: period }
      (merge balance { balance-verified: true })
    )
    (ok true)
  )
)

(define-public (authorize-accountant (accountant principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-accountants
      { accountant: accountant }
      { authorized: true }
    )
    (ok true)
  )
)

(define-public (revoke-accountant (accountant principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-accountants
      { accountant: accountant }
      { authorized: false }
    )
    (ok true)
  )
)

