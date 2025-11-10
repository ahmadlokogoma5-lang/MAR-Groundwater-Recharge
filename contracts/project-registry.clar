;; project-registry.clar
;; Register basins, spreading grounds, and injection wells for MAR operations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-unauthorized (err u104))

;; Facility types
(define-constant FACILITY-BASIN u1)
(define-constant FACILITY-SPREADING-GROUND u2)
(define-constant FACILITY-INJECTION-WELL u3)

;; Facility status
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-INACTIVE u2)
(define-constant STATUS-MAINTENANCE u3)
(define-constant STATUS-DECOMMISSIONED u4)

;; Data Variables
(define-data-var facility-nonce uint u0)

;; Data Maps
(define-map facilities
  { facility-id: uint }
  {
    name: (string-ascii 100),
    facility-type: uint,
    latitude: int,
    longitude: int,
    capacity: uint,
    operator: principal,
    status: uint,
    registration-height: uint,
    last-updated: uint
  }
)

(define-map facility-operators
  { operator: principal, facility-id: uint }
  { authorized: bool }
)

(define-map facility-metadata
  { facility-id: uint }
  {
    basin-area: uint,
    max-depth: uint,
    infiltration-rate: uint,
    well-depth: uint,
    screen-interval: uint,
    notes: (string-utf8 500)
  }
)

;; Read-only functions
(define-read-only (get-facility (facility-id uint))
  (map-get? facilities { facility-id: facility-id })
)

(define-read-only (get-facility-metadata (facility-id uint))
  (map-get? facility-metadata { facility-id: facility-id })
)

(define-read-only (is-operator (operator principal) (facility-id uint))
  (default-to false
    (get authorized (map-get? facility-operators { operator: operator, facility-id: facility-id }))
  )
)

(define-read-only (get-facility-count)
  (var-get facility-nonce)
)

(define-read-only (is-facility-active (facility-id uint))
  (match (get-facility facility-id)
    facility (is-eq (get status facility) STATUS-ACTIVE)
    false
  )
)

;; Public functions
(define-public (register-facility
  (name (string-ascii 100))
  (facility-type uint)
  (latitude int)
  (longitude int)
  (capacity uint)
  (operator principal)
)
  (let
    (
      (facility-id (+ (var-get facility-nonce) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (or (is-eq facility-type FACILITY-BASIN)
                  (or (is-eq facility-type FACILITY-SPREADING-GROUND)
                      (is-eq facility-type FACILITY-INJECTION-WELL)))
              err-invalid-status)
    
    (map-set facilities
      { facility-id: facility-id }
      {
        name: name,
        facility-type: facility-type,
        latitude: latitude,
        longitude: longitude,
        capacity: capacity,
        operator: operator,
        status: STATUS-ACTIVE,
        registration-height: stacks-block-height,
        last-updated: stacks-block-height
      }
    )
    
    (map-set facility-operators
      { operator: operator, facility-id: facility-id }
      { authorized: true }
    )
    
    (var-set facility-nonce facility-id)
    (ok facility-id)
  )
)

(define-public (update-facility-status (facility-id uint) (new-status uint))
  (let
    (
      (facility (unwrap! (get-facility facility-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (is-eq tx-sender (get operator facility)))
              err-unauthorized)
    (asserts! (or (is-eq new-status STATUS-ACTIVE)
                  (or (is-eq new-status STATUS-INACTIVE)
                      (or (is-eq new-status STATUS-MAINTENANCE)
                          (is-eq new-status STATUS-DECOMMISSIONED))))
              err-invalid-status)
    
    (map-set facilities
      { facility-id: facility-id }
      (merge facility { status: new-status, last-updated: stacks-block-height })
    )
    (ok true)
  )
)

(define-public (add-facility-metadata
  (facility-id uint)
  (basin-area uint)
  (max-depth uint)
  (infiltration-rate uint)
  (well-depth uint)
  (screen-interval uint)
  (notes (string-utf8 500))
)
  (let
    (
      (facility (unwrap! (get-facility facility-id) err-not-found))
    )
    (asserts! (or (is-eq tx-sender contract-owner)
                  (is-eq tx-sender (get operator facility)))
              err-unauthorized)
    
    (map-set facility-metadata
      { facility-id: facility-id }
      {
        basin-area: basin-area,
        max-depth: max-depth,
        infiltration-rate: infiltration-rate,
        well-depth: well-depth,
        screen-interval: screen-interval,
        notes: notes
      }
    )
    (ok true)
  )
)

(define-public (authorize-operator (facility-id uint) (operator principal))
  (let
    (
      (facility (unwrap! (get-facility facility-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set facility-operators
      { operator: operator, facility-id: facility-id }
      { authorized: true }
    )
    (ok true)
  )
)

(define-public (revoke-operator (facility-id uint) (operator principal))
  (let
    (
      (facility (unwrap! (get-facility facility-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set facility-operators
      { operator: operator, facility-id: facility-id }
      { authorized: false }
    )
    (ok true)
  )
)
