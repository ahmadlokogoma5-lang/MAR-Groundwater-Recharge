;; hydromet-oracle.clar
;; Stage, flow, and conductivity sensors for inflow and recovery monitoring

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-authorized (err u201))
(define-constant err-invalid-reading (err u202))
(define-constant err-sensor-not-found (err u203))
(define-constant err-duplicate-sensor (err u204))
(define-constant err-invalid-timestamp (err u205))

;; Sensor types
(define-constant SENSOR-STAGE u1)
(define-constant SENSOR-FLOW u2)
(define-constant SENSOR-CONDUCTIVITY u3)
(define-constant SENSOR-TEMPERATURE u4)

;; Data Variables
(define-data-var sensor-nonce uint u0)
(define-data-var reading-nonce uint u0)

;; Data Maps
(define-map sensors
  { sensor-id: uint }
  {
    sensor-type: uint,
    facility-id: uint,
    location: (string-ascii 100),
    calibration-date: uint,
    is-active: bool,
    operator: principal
  }
)

(define-map sensor-readings
  { reading-id: uint }
  {
    sensor-id: uint,
    value: uint,
    timestamp: uint,
    stacks-block-height: uint,
    recorded-by: principal,
    verified: bool
  }
)

(define-map latest-reading
  { sensor-id: uint }
  { reading-id: uint }
)

(define-map authorized-reporters
  { reporter: principal }
  { authorized: bool }
)

(define-map sensor-statistics
  { sensor-id: uint }
  {
    total-readings: uint,
    min-value: uint,
    max-value: uint,
    last-reading-time: uint
  }
)

;; Read-only functions
(define-read-only (get-sensor (sensor-id uint))
  (map-get? sensors { sensor-id: sensor-id })
)

(define-read-only (get-reading (reading-id uint))
  (map-get? sensor-readings { reading-id: reading-id })
)

(define-read-only (get-latest-reading (sensor-id uint))
  (match (map-get? latest-reading { sensor-id: sensor-id })
    entry (get-reading (get reading-id entry))
    none
  )
)

(define-read-only (is-reporter-authorized (reporter principal))
  (default-to false
    (get authorized (map-get? authorized-reporters { reporter: reporter }))
  )
)

(define-read-only (get-sensor-statistics (sensor-id uint))
  (map-get? sensor-statistics { sensor-id: sensor-id })
)

(define-read-only (get-sensor-count)
  (var-get sensor-nonce)
)

(define-read-only (get-reading-count)
  (var-get reading-nonce)
)

;; Public functions
(define-public (register-sensor
  (sensor-type uint)
  (facility-id uint)
  (location (string-ascii 100))
  (operator principal)
)
  (let
    (
      (sensor-id (+ (var-get sensor-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (or (is-eq sensor-type SENSOR-STAGE)
                  (or (is-eq sensor-type SENSOR-FLOW)
                      (or (is-eq sensor-type SENSOR-CONDUCTIVITY)
                          (is-eq sensor-type SENSOR-TEMPERATURE))))
              err-invalid-reading)
    
    (map-set sensors
      { sensor-id: sensor-id }
      {
        sensor-type: sensor-type,
        facility-id: facility-id,
        location: location,
        calibration-date: stacks-block-height,
        is-active: true,
        operator: operator
      }
    )
    
    (map-set sensor-statistics
      { sensor-id: sensor-id }
      {
        total-readings: u0,
        min-value: u0,
        max-value: u0,
        last-reading-time: u0
      }
    )
    
    (var-set sensor-nonce sensor-id)
    (ok sensor-id)
  )
)

(define-public (submit-reading
  (sensor-id uint)
  (value uint)
  (timestamp uint)
)
  (let
    (
      (reading-id (+ (var-get reading-nonce) u1))
      (sensor (unwrap! (get-sensor sensor-id) err-sensor-not-found))
      (stats (unwrap! (get-sensor-statistics sensor-id) err-sensor-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (or (is-eq tx-sender (get operator sensor))
                      (is-reporter-authorized tx-sender)))
              err-not-authorized)
    (asserts! (get is-active sensor) err-sensor-not-found)
    (asserts! (> timestamp (get last-reading-time stats)) err-invalid-timestamp)
    
    (map-set sensor-readings
      { reading-id: reading-id }
      {
        sensor-id: sensor-id,
        value: value,
        timestamp: timestamp,
        stacks-block-height: stacks-block-height,
        recorded-by: tx-sender,
        verified: false
      }
    )
    
    (map-set latest-reading
      { sensor-id: sensor-id }
      { reading-id: reading-id }
    )
    
    (map-set sensor-statistics
      { sensor-id: sensor-id }
      {
        total-readings: (+ (get total-readings stats) u1),
        min-value: (if (or (is-eq (get total-readings stats) u0) (< value (get min-value stats)))
                      value
                      (get min-value stats)),
        max-value: (if (or (is-eq (get total-readings stats) u0) (> value (get max-value stats)))
                      value
                      (get max-value stats)),
        last-reading-time: timestamp
      }
    )
    
    (var-set reading-nonce reading-id)
    (ok reading-id)
  )
)

(define-public (verify-reading (reading-id uint))
  (let
    (
      (reading (unwrap! (get-reading reading-id) err-invalid-reading))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set sensor-readings
      { reading-id: reading-id }
      (merge reading { verified: true })
    )
    (ok true)
  )
)

(define-public (authorize-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-reporters
      { reporter: reporter }
      { authorized: true }
    )
    (ok true)
  )
)

(define-public (revoke-reporter (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set authorized-reporters
      { reporter: reporter }
      { authorized: false }
    )
    (ok true)
  )
)

(define-public (deactivate-sensor (sensor-id uint))
  (let
    (
      (sensor (unwrap! (get-sensor sensor-id) err-sensor-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set sensors
      { sensor-id: sensor-id }
      (merge sensor { is-active: false })
    )
    (ok true)
  )
)

(define-public (recalibrate-sensor (sensor-id uint))
  (let
    (
      (sensor (unwrap! (get-sensor sensor-id) err-sensor-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (is-eq tx-sender (get operator sensor)))
              err-not-authorized)
    
    (map-set sensors
      { sensor-id: sensor-id }
      (merge sensor { calibration-date: stacks-block-height })
    )
    (ok true)
  )
)

