;; community-monitoring.clar
;; Citizen well readings and field sampling rewards

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u500))
(define-constant err-not-found (err u501))
(define-constant err-already-verified (err u502))
(define-constant err-invalid-data (err u503))
(define-constant err-not-registered (err u504))

;; Reward amounts (in micro-STX)
(define-constant REWARD-WELL-READING u100000)
(define-constant REWARD-FIELD-SAMPLE u250000)
(define-constant REWARD-QUALITY-DATA u200000)

;; Data Variables
(define-data-var observation-nonce uint u0)
(define-data-var total-rewards-paid uint u0)

;; Data Maps
(define-map citizen-observers
  { observer: principal }
  {
    registered: bool,
    registration-height: uint,
    total-observations: uint,
    total-rewards: uint,
    reputation-score: uint
  }
)

(define-map observations
  { observation-id: uint }
  {
    observer: principal,
    observation-type: uint,
    facility-id: uint,
    well-depth: uint,
    water-level: uint,
    temperature: uint,
    notes: (string-utf8 500),
    timestamp: uint,
    verified: bool,
    reward-paid: bool
  }
)

(define-map field-samples
  { sample-id: uint }
  {
    observer: principal,
    location: (string-ascii 100),
    ph-level: uint,
    conductivity: uint,
    turbidity: uint,
    sample-time: uint,
    verified: bool,
    reward-paid: bool
  }
)

(define-map verification-queue
  { queue-id: uint }
  {
    item-type: uint,
    item-id: uint,
    submitted-at: uint
  }
)

;; Observation types
(define-constant OBS-WELL-READING u1)
(define-constant OBS-FIELD-SAMPLE u2)
(define-constant OBS-QUALITY-DATA u3)

;; Read-only functions
(define-read-only (get-observer (observer principal))
  (map-get? citizen-observers { observer: observer })
)

(define-read-only (get-observation (observation-id uint))
  (map-get? observations { observation-id: observation-id })
)

(define-read-only (get-field-sample (sample-id uint))
  (map-get? field-samples { sample-id: sample-id })
)

(define-read-only (is-observer-registered (observer principal))
  (default-to false
    (get registered (map-get? citizen-observers { observer: observer }))
  )
)

(define-read-only (get-total-rewards-paid)
  (var-get total-rewards-paid)
)

(define-read-only (calculate-reward (observation-type uint))
  (if (is-eq observation-type OBS-WELL-READING)
    REWARD-WELL-READING
    (if (is-eq observation-type OBS-FIELD-SAMPLE)
      REWARD-FIELD-SAMPLE
      (if (is-eq observation-type OBS-QUALITY-DATA)
        REWARD-QUALITY-DATA
        u0
      )
    )
  )
)

;; Public functions
(define-public (register-observer)
  (let
    (
      (existing (get-observer tx-sender))
    )
    (asserts! (is-none existing) err-already-verified)
    
    (map-set citizen-observers
      { observer: tx-sender }
      {
        registered: true,
        registration-height: stacks-block-height,
        total-observations: u0,
        total-rewards: u0,
        reputation-score: u100
      }
    )
    (ok true)
  )
)

(define-public (submit-well-reading
  (facility-id uint)
  (well-depth uint)
  (water-level uint)
  (temperature uint)
  (notes (string-utf8 500))
)
  (let
    (
      (observation-id (+ (var-get observation-nonce) u1))
      (observer-data (unwrap! (get-observer tx-sender) err-not-registered))
    )
    (asserts! (get registered observer-data) err-not-registered)
    (asserts! (> well-depth water-level) err-invalid-data)
    
    (map-set observations
      { observation-id: observation-id }
      {
        observer: tx-sender,
        observation-type: OBS-WELL-READING,
        facility-id: facility-id,
        well-depth: well-depth,
        water-level: water-level,
        temperature: temperature,
        notes: notes,
        timestamp: stacks-block-height,
        verified: false,
        reward-paid: false
      }
    )
    
    (var-set observation-nonce observation-id)
    (ok observation-id)
  )
)

(define-public (submit-field-sample
  (location (string-ascii 100))
  (ph-level uint)
  (conductivity uint)
  (turbidity uint)
)
  (let
    (
      (sample-id (+ (var-get observation-nonce) u1))
      (observer-data (unwrap! (get-observer tx-sender) err-not-registered))
    )
    (asserts! (get registered observer-data) err-not-registered)
    (asserts! (and (>= ph-level u0) (<= ph-level u1400)) err-invalid-data)
    
    (map-set field-samples
      { sample-id: sample-id }
      {
        observer: tx-sender,
        location: location,
        ph-level: ph-level,
        conductivity: conductivity,
        turbidity: turbidity,
        sample-time: stacks-block-height,
        verified: false,
        reward-paid: false
      }
    )
    
    (var-set observation-nonce sample-id)
    (ok sample-id)
  )
)

(define-public (verify-observation (observation-id uint))
  (let
    (
      (observation (unwrap! (get-observation observation-id) err-not-found))
      (observer-data (unwrap! (get-observer (get observer observation)) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get verified observation)) err-already-verified)
    
    (map-set observations
      { observation-id: observation-id }
      (merge observation { verified: true })
    )
    
    (map-set citizen-observers
      { observer: (get observer observation) }
      (merge observer-data {
        total-observations: (+ (get total-observations observer-data) u1),
        reputation-score: (+ (get reputation-score observer-data) u10)
      })
    )
    
    (ok true)
  )
)

(define-public (verify-field-sample (sample-id uint))
  (let
    (
      (sample (unwrap! (get-field-sample sample-id) err-not-found))
      (observer-data (unwrap! (get-observer (get observer sample)) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (get verified sample)) err-already-verified)
    
    (map-set field-samples
      { sample-id: sample-id }
      (merge sample { verified: true })
    )
    
    (map-set citizen-observers
      { observer: (get observer sample) }
      (merge observer-data {
        total-observations: (+ (get total-observations observer-data) u1),
        reputation-score: (+ (get reputation-score observer-data) u15)
      })
    )
    
    (ok true)
  )
)

(define-public (pay-observation-reward (observation-id uint))
  (let
    (
      (observation (unwrap! (get-observation observation-id) err-not-found))
      (observer-data (unwrap! (get-observer (get observer observation)) err-not-found))
      (reward-amount (calculate-reward (get observation-type observation)))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get verified observation) err-invalid-data)
    (asserts! (not (get reward-paid observation)) err-already-verified)
    
    (try! (as-contract (stx-transfer? reward-amount tx-sender (get observer observation))))
    
    (map-set observations
      { observation-id: observation-id }
      (merge observation { reward-paid: true })
    )
    
    (map-set citizen-observers
      { observer: (get observer observation) }
      (merge observer-data {
        total-rewards: (+ (get total-rewards observer-data) reward-amount)
      })
    )
    
    (var-set total-rewards-paid (+ (var-get total-rewards-paid) reward-amount))
    (ok true)
  )
)

(define-public (pay-sample-reward (sample-id uint))
  (let
    (
      (sample (unwrap! (get-field-sample sample-id) err-not-found))
      (observer-data (unwrap! (get-observer (get observer sample)) err-not-found))
      (reward-amount REWARD-FIELD-SAMPLE)
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get verified sample) err-invalid-data)
    (asserts! (not (get reward-paid sample)) err-already-verified)
    
    (try! (as-contract (stx-transfer? reward-amount tx-sender (get observer sample))))
    
    (map-set field-samples
      { sample-id: sample-id }
      (merge sample { reward-paid: true })
    )
    
    (map-set citizen-observers
      { observer: (get observer sample) }
      (merge observer-data {
        total-rewards: (+ (get total-rewards observer-data) reward-amount)
      })
    )
    
    (var-set total-rewards-paid (+ (var-get total-rewards-paid) reward-amount))
    (ok true)
  )
)

