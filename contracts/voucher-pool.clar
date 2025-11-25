;; title: voucher-pool
;; version: 1.0.0
;; summary: Escrows health funds and redeems them when clinics submit verified visits
;; description: Core contract managing the voucher pool for subsidized healthcare services.
;;              Funders deposit STX tokens which are held in escrow until clinics submit
;;              verified visit records for redemption.

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INSUFFICIENT-FUNDS (err u101))
(define-constant ERR-INVALID-AMOUNT (err u102))
(define-constant ERR-VOUCHER-NOT-FOUND (err u103))
(define-constant ERR-VOUCHER-ALREADY-REDEEMED (err u104))
(define-constant ERR-CLINIC-NOT-REGISTERED (err u105))
(define-constant ERR-INVALID-VOUCHER (err u106))
(define-constant ERR-ZERO-AMOUNT (err u107))

;; Data Variables
(define-data-var total-pool-balance uint u0)
(define-data-var total-redeemed uint u0)
(define-data-var voucher-id-nonce uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map funders
  principal
  {
    total-deposited: uint,
    deposit-count: uint,
    first-deposit-block: uint
  }
)

(define-map registered-clinics
  principal
  {
    name: (string-ascii 50),
    registration-block: uint,
    total-redeemed: uint,
    is-active: bool
  }
)

(define-map vouchers
  uint
  {
    patient-id: (string-ascii 64),
    clinic: principal,
    amount: uint,
    service-type: (string-ascii 30),
    created-block: uint,
    redeemed: bool,
    redeemed-block: (optional uint),
    funder: principal
  }
)

(define-map patient-vouchers
  (string-ascii 64)
  (list 50 uint)
)

(define-map clinic-vouchers
  principal
  (list 100 uint)
)

;; Private Functions

(define-private (increment-voucher-nonce)
  (let ((current-id (var-get voucher-id-nonce)))
    (var-set voucher-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (is-clinic-active (clinic principal))
  (match (map-get? registered-clinics clinic)
    clinic-data (get is-active clinic-data)
    false
  )
)

;; Read-Only Functions

(define-read-only (get-pool-balance)
  (ok (var-get total-pool-balance))
)

(define-read-only (get-total-redeemed)
  (ok (var-get total-redeemed))
)

(define-read-only (get-funder-info (funder principal))
  (ok (map-get? funders funder))
)

(define-read-only (get-clinic-info (clinic principal))
  (ok (map-get? registered-clinics clinic))
)

(define-read-only (get-voucher-info (voucher-id uint))
  (ok (map-get? vouchers voucher-id))
)

(define-read-only (get-patient-vouchers (patient-id (string-ascii 64)))
  (ok (default-to (list) (map-get? patient-vouchers patient-id)))
)

(define-read-only (get-clinic-vouchers (clinic principal))
  (ok (default-to (list) (map-get? clinic-vouchers clinic)))
)

(define-read-only (get-contract-stats)
  (ok {
    total-balance: (var-get total-pool-balance),
    total-redeemed: (var-get total-redeemed),
    voucher-count: (var-get voucher-id-nonce),
    is-paused: (var-get contract-paused)
  })
)

(define-read-only (is-contract-paused)
  (ok (var-get contract-paused))
)

;; Public Functions

(define-public (register-clinic (name (string-ascii 50)))
  (let ((caller tx-sender))
    (asserts! (is-none (map-get? registered-clinics caller)) ERR-NOT-AUTHORIZED)
    (ok (map-set registered-clinics caller {
      name: name,
      registration-block: stacks-block-height,
      total-redeemed: u0,
      is-active: true
    }))
  )
)

(define-public (deactivate-clinic (clinic principal))
  (let ((caller tx-sender))
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (match (map-get? registered-clinics clinic)
      clinic-data
        (ok (map-set registered-clinics clinic
          (merge clinic-data { is-active: false })
        ))
      ERR-CLINIC-NOT-REGISTERED
    )
  )
)

(define-public (reactivate-clinic (clinic principal))
  (let ((caller tx-sender))
    (asserts! (is-eq caller CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (match (map-get? registered-clinics clinic)
      clinic-data
        (ok (map-set registered-clinics clinic
          (merge clinic-data { is-active: true })
        ))
      ERR-CLINIC-NOT-REGISTERED
    )
  )
)

(define-public (deposit-funds (amount uint))
  (let (
    (caller tx-sender)
    (current-funder-data (default-to
      { total-deposited: u0, deposit-count: u0, first-deposit-block: stacks-block-height }
      (map-get? funders caller)
    ))
  )
    (asserts! (> amount u0) ERR-ZERO-AMOUNT)
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    
    (try! (stx-transfer? amount caller (as-contract tx-sender)))
    
    (var-set total-pool-balance (+ (var-get total-pool-balance) amount))
    
    (map-set funders caller {
      total-deposited: (+ (get total-deposited current-funder-data) amount),
      deposit-count: (+ (get deposit-count current-funder-data) u1),
      first-deposit-block: (get first-deposit-block current-funder-data)
    })
    
    (ok amount)
  )
)

(define-public (create-voucher
  (patient-id (string-ascii 64))
  (clinic principal)
  (amount uint)
  (service-type (string-ascii 30))
)
  (let (
    (caller tx-sender)
    (new-voucher-id (increment-voucher-nonce))
    (current-patient-vouchers (default-to (list) (map-get? patient-vouchers patient-id)))
    (current-clinic-vouchers (default-to (list) (map-get? clinic-vouchers clinic)))
  )
    (asserts! (> amount u0) ERR-ZERO-AMOUNT)
    (asserts! (is-clinic-active clinic) ERR-CLINIC-NOT-REGISTERED)
    (asserts! (<= amount (var-get total-pool-balance)) ERR-INSUFFICIENT-FUNDS)
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    
    (map-set vouchers new-voucher-id {
      patient-id: patient-id,
      clinic: clinic,
      amount: amount,
      service-type: service-type,
      created-block: stacks-block-height,
      redeemed: false,
      redeemed-block: none,
      funder: caller
    })
    
    (map-set patient-vouchers patient-id
      (unwrap-panic (as-max-len? (append current-patient-vouchers new-voucher-id) u50))
    )
    
    (map-set clinic-vouchers clinic
      (unwrap-panic (as-max-len? (append current-clinic-vouchers new-voucher-id) u100))
    )
    
    (ok new-voucher-id)
  )
)

(define-public (redeem-voucher (voucher-id uint))
  (let (
    (caller tx-sender)
    (voucher-data (unwrap! (map-get? vouchers voucher-id) ERR-VOUCHER-NOT-FOUND))
    (clinic (get clinic voucher-data))
    (amount (get amount voucher-data))
    (clinic-data (unwrap! (map-get? registered-clinics clinic) ERR-CLINIC-NOT-REGISTERED))
  )
    (asserts! (is-eq caller clinic) ERR-NOT-AUTHORIZED)
    (asserts! (not (get redeemed voucher-data)) ERR-VOUCHER-ALREADY-REDEEMED)
    (asserts! (is-clinic-active clinic) ERR-CLINIC-NOT-REGISTERED)
    (asserts! (>= (var-get total-pool-balance) amount) ERR-INSUFFICIENT-FUNDS)
    (asserts! (not (var-get contract-paused)) ERR-NOT-AUTHORIZED)
    
    (try! (as-contract (stx-transfer? amount tx-sender caller)))
    
    (var-set total-pool-balance (- (var-get total-pool-balance) amount))
    (var-set total-redeemed (+ (var-get total-redeemed) amount))
    
    (map-set vouchers voucher-id
      (merge voucher-data {
        redeemed: true,
        redeemed-block: (some stacks-block-height)
      })
    )
    
    (map-set registered-clinics clinic
      (merge clinic-data {
        total-redeemed: (+ (get total-redeemed clinic-data) amount)
      })
    )
    
    (ok amount)
  )
)

(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)


