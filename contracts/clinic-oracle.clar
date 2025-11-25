;; title: clinic-oracle
;; version: 1.0.0
;; summary: Verifies visit records, vaccination logs, and basic eligibility checks
;; description: Oracle contract that validates clinic visits, vaccination records, and patient
;;              eligibility before authorizing voucher redemptions. Provides trusted verification
;;              layer for the health voucher system.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-VISIT-NOT-FOUND (err u201))
(define-constant ERR-VISIT-ALREADY-VERIFIED (err u202))
(define-constant ERR-INVALID-VISIT-DATA (err u203))
(define-constant ERR-PATIENT-NOT-ELIGIBLE (err u204))
(define-constant ERR-VERIFIER-NOT-AUTHORIZED (err u205))
(define-constant ERR-VACCINATION-NOT-FOUND (err u206))
(define-constant ERR-DUPLICATE-VISIT (err u207))
(define-constant ERR-INVALID-DATE (err u208))

;; Service type constants
(define-constant SERVICE-TYPE-CHECKUP "checkup")
(define-constant SERVICE-TYPE-VACCINATION "vaccination")
(define-constant SERVICE-TYPE-EMERGENCY "emergency")
(define-constant SERVICE-TYPE-FOLLOWUP "followup")

;; Data Variables
(define-data-var visit-id-nonce uint u0)
(define-data-var vaccination-id-nonce uint u0)
(define-data-var total-verifications uint u0)
(define-data-var oracle-active bool true)

;; Data Maps
(define-map authorized-verifiers
  principal
  {
    name: (string-ascii 50),
    authorized-date: uint,
    verification-count: uint,
    is-active: bool
  }
)

(define-map visit-records
  uint
  {
    patient-id: (string-ascii 64),
    clinic: principal,
    visit-date: uint,
    service-type: (string-ascii 30),
    verified: bool,
    verified-by: (optional principal),
    verification-date: (optional uint),
    notes: (string-ascii 100)
  }
)

(define-map vaccination-records
  uint
  {
    patient-id: (string-ascii 64),
    vaccine-type: (string-ascii 50),
    clinic: principal,
    administration-date: uint,
    dose-number: uint,
    verified: bool,
    verified-by: (optional principal),
    lot-number: (string-ascii 30)
  }
)

(define-map patient-eligibility
  (string-ascii 64)
  {
    is-eligible: bool,
    income-verified: bool,
    verification-date: uint,
    expiry-date: uint,
    verifier: principal
  }
)

(define-map patient-visits
  (string-ascii 64)
  (list 100 uint)
)

(define-map patient-vaccinations
  (string-ascii 64)
  (list 50 uint)
)

(define-map clinic-visit-count
  principal
  uint
)

;; Private Functions

(define-private (increment-visit-nonce)
  (let ((current-id (var-get visit-id-nonce)))
    (var-set visit-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (increment-vaccination-nonce)
  (let ((current-id (var-get vaccination-id-nonce)))
    (var-set vaccination-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (is-verifier-active (verifier principal))
  (match (map-get? authorized-verifiers verifier)
    verifier-data (get is-active verifier-data)
    false
  )
)

(define-private (check-patient-eligibility (patient-id (string-ascii 64)))
  (match (map-get? patient-eligibility patient-id)
    eligibility-data
      (and
        (get is-eligible eligibility-data)
        (< stacks-block-height (get expiry-date eligibility-data))
      )
    false
  )
)

;; Read-Only Functions

(define-read-only (get-visit-record (visit-id uint))
  (ok (map-get? visit-records visit-id))
)

(define-read-only (get-vaccination-record (vaccination-id uint))
  (ok (map-get? vaccination-records vaccination-id))
)

(define-read-only (get-patient-eligibility-status (patient-id (string-ascii 64)))
  (ok (map-get? patient-eligibility patient-id))
)

(define-read-only (is-patient-eligible (patient-id (string-ascii 64)))
  (ok (check-patient-eligibility patient-id))
)

(define-read-only (get-patient-visit-history (patient-id (string-ascii 64)))
  (ok (default-to (list) (map-get? patient-visits patient-id)))
)

(define-read-only (get-patient-vaccination-history (patient-id (string-ascii 64)))
  (ok (default-to (list) (map-get? patient-vaccinations patient-id)))
)

(define-read-only (get-verifier-info (verifier principal))
  (ok (map-get? authorized-verifiers verifier))
)

(define-read-only (get-clinic-statistics (clinic principal))
  (ok (default-to u0 (map-get? clinic-visit-count clinic)))
)

(define-read-only (get-oracle-stats)
  (ok {
    total-verifications: (var-get total-verifications),
    total-visits: (var-get visit-id-nonce),
    total-vaccinations: (var-get vaccination-id-nonce),
    is-active: (var-get oracle-active)
  })
)

;; Public Functions

(define-public (authorize-verifier (verifier principal) (name (string-ascii 50)))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? authorized-verifiers verifier)) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-verifiers verifier {
      name: name,
      authorized-date: stacks-block-height,
      verification-count: u0,
      is-active: true
    }))
  )
)

(define-public (deactivate-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (match (map-get? authorized-verifiers verifier)
      verifier-data
        (ok (map-set authorized-verifiers verifier
          (merge verifier-data { is-active: false })
        ))
      ERR-VERIFIER-NOT-AUTHORIZED
    )
  )
)

(define-public (register-patient-eligibility
  (patient-id (string-ascii 64))
  (income-verified bool)
  (validity-blocks uint)
)
  (let ((caller tx-sender))
    (asserts! (is-verifier-active caller) ERR-VERIFIER-NOT-AUTHORIZED)
    (asserts! (var-get oracle-active) ERR-NOT-AUTHORIZED)
    (ok (map-set patient-eligibility patient-id {
      is-eligible: true,
      income-verified: income-verified,
      verification-date: stacks-block-height,
      expiry-date: (+ stacks-block-height validity-blocks),
      verifier: caller
    }))
  )
)

(define-public (revoke-patient-eligibility (patient-id (string-ascii 64)))
  (let ((caller tx-sender))
    (asserts! (is-verifier-active caller) ERR-VERIFIER-NOT-AUTHORIZED)
    (match (map-get? patient-eligibility patient-id)
      eligibility-data
        (ok (map-set patient-eligibility patient-id
          (merge eligibility-data { is-eligible: false })
        ))
      ERR-PATIENT-NOT-ELIGIBLE
    )
  )
)

(define-public (submit-visit-record
  (patient-id (string-ascii 64))
  (clinic principal)
  (service-type (string-ascii 30))
  (notes (string-ascii 100))
)
  (let (
    (new-visit-id (increment-visit-nonce))
    (current-patient-visits (default-to (list) (map-get? patient-visits patient-id)))
    (current-clinic-count (default-to u0 (map-get? clinic-visit-count clinic)))
  )
    (asserts! (is-eq tx-sender clinic) ERR-NOT-AUTHORIZED)
    (asserts! (check-patient-eligibility patient-id) ERR-PATIENT-NOT-ELIGIBLE)
    (asserts! (var-get oracle-active) ERR-NOT-AUTHORIZED)
    
    (map-set visit-records new-visit-id {
      patient-id: patient-id,
      clinic: clinic,
      visit-date: stacks-block-height,
      service-type: service-type,
      verified: false,
      verified-by: none,
      verification-date: none,
      notes: notes
    })
    
    (map-set patient-visits patient-id
      (unwrap-panic (as-max-len? (append current-patient-visits new-visit-id) u100))
    )
    
    (map-set clinic-visit-count clinic (+ current-clinic-count u1))
    
    (ok new-visit-id)
  )
)

(define-public (verify-visit (visit-id uint))
  (let (
    (caller tx-sender)
    (visit-data (unwrap! (map-get? visit-records visit-id) ERR-VISIT-NOT-FOUND))
    (verifier-data (unwrap! (map-get? authorized-verifiers caller) ERR-VERIFIER-NOT-AUTHORIZED))
  )
    (asserts! (is-verifier-active caller) ERR-VERIFIER-NOT-AUTHORIZED)
    (asserts! (not (get verified visit-data)) ERR-VISIT-ALREADY-VERIFIED)
    (asserts! (var-get oracle-active) ERR-NOT-AUTHORIZED)
    
    (map-set visit-records visit-id
      (merge visit-data {
        verified: true,
        verified-by: (some caller),
        verification-date: (some stacks-block-height)
      })
    )
    
    (map-set authorized-verifiers caller
      (merge verifier-data {
        verification-count: (+ (get verification-count verifier-data) u1)
      })
    )
    
    (var-set total-verifications (+ (var-get total-verifications) u1))
    
    (ok true)
  )
)

(define-public (submit-vaccination-record
  (patient-id (string-ascii 64))
  (vaccine-type (string-ascii 50))
  (dose-number uint)
  (lot-number (string-ascii 30))
)
  (let (
    (caller tx-sender)
    (new-vaccination-id (increment-vaccination-nonce))
    (current-patient-vaccinations (default-to (list) (map-get? patient-vaccinations patient-id)))
  )
    (asserts! (check-patient-eligibility patient-id) ERR-PATIENT-NOT-ELIGIBLE)
    (asserts! (var-get oracle-active) ERR-NOT-AUTHORIZED)
    
    (map-set vaccination-records new-vaccination-id {
      patient-id: patient-id,
      vaccine-type: vaccine-type,
      clinic: caller,
      administration-date: stacks-block-height,
      dose-number: dose-number,
      verified: false,
      verified-by: none,
      lot-number: lot-number
    })
    
    (map-set patient-vaccinations patient-id
      (unwrap-panic (as-max-len? (append current-patient-vaccinations new-vaccination-id) u50))
    )
    
    (ok new-vaccination-id)
  )
)

(define-public (verify-vaccination (vaccination-id uint))
  (let (
    (caller tx-sender)
    (vaccination-data (unwrap! (map-get? vaccination-records vaccination-id) ERR-VACCINATION-NOT-FOUND))
    (verifier-data (unwrap! (map-get? authorized-verifiers caller) ERR-VERIFIER-NOT-AUTHORIZED))
  )
    (asserts! (is-verifier-active caller) ERR-VERIFIER-NOT-AUTHORIZED)
    (asserts! (not (get verified vaccination-data)) ERR-VISIT-ALREADY-VERIFIED)
    (asserts! (var-get oracle-active) ERR-NOT-AUTHORIZED)
    
    (map-set vaccination-records vaccination-id
      (merge vaccination-data {
        verified: true,
        verified-by: (some caller)
      })
    )
    
    (map-set authorized-verifiers caller
      (merge verifier-data {
        verification-count: (+ (get verification-count verifier-data) u1)
      })
    )
    
    (var-set total-verifications (+ (var-get total-verifications) u1))
    
    (ok true)
  )
)

(define-public (deactivate-oracle)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set oracle-active false)
    (ok true)
  )
)

(define-public (reactivate-oracle)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set oracle-active true)
    (ok true)
  )
)


