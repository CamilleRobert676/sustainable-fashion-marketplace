;; title: fashion-sustainability-tracker
;; version: 1.0.0
;; summary: Tracks garment lifecycle, manages resale/repair, and measures sustainability impact
;; description: Core sustainability tracker for circular fashion marketplace with environmental metrics

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-invalid-params (err u105))
(define-constant err-insufficient-balance (err u106))

;; Garment status constants
(define-constant status-new u0)
(define-constant status-owned u1)
(define-constant status-listed u2)
(define-constant status-sold u3)
(define-constant status-repair u4)
(define-constant status-upcycled u5)
(define-constant status-disposed u6)

;; Service provider status
(define-constant provider-active u0)
(define-constant provider-verified u1)
(define-constant provider-suspended u2)

;; data vars
(define-data-var garment-count uint u0)
(define-data-var user-count uint u0)
(define-data-var repair-service-count uint u0)
(define-data-var transaction-count uint u0)
(define-data-var total-co2-saved uint u0)
(define-data-var total-water-saved uint u0)

;; data maps

;; Garment registry with lifecycle tracking
(define-map garments
  uint
  {
    garment-id: uint,
    owner: principal,
    original-owner: principal,
    material-type: (string-ascii 100),
    brand: (string-ascii 50),
    status: uint,
    sustainability-score: uint,
    co2-footprint: uint,
    water-usage: uint,
    ownership-changes: uint,
    repair-count: uint,
    created-at: uint,
    updated-at: uint
  }
)

;; User profiles with sustainability metrics
(define-map users
  principal
  {
    user-id: uint,
    total-garments: uint,
    garments-resold: uint,
    garments-repaired: uint,
    sustainability-points: uint,
    co2-saved: uint,
    water-saved: uint,
    joined-at: uint
  }
)

;; Marketplace listings
(define-map listings
  uint
  {
    garment-id: uint,
    seller: principal,
    price: uint,
    condition: (string-ascii 50),
    description: (string-ascii 200),
    listed-at: uint,
    active: bool
  }
)

;; Repair service providers
(define-map repair-services
  principal
  {
    service-id: uint,
    name: (string-ascii 100),
    specialization: (string-ascii 100),
    verification-status: uint,
    total-repairs: uint,
    rating: uint,
    registered-at: uint
  }
)

;; Repair records
(define-map repairs
  uint
  {
    repair-id: uint,
    garment-id: uint,
    service-provider: principal,
    owner: principal,
    repair-type: (string-ascii 100),
    cost: uint,
    sustainability-impact: uint,
    completed-at: uint
  }
)

;; Upcycling records
(define-map upcycles
  { garment-id: uint, version: uint }
  {
    original-garment: uint,
    transformer: principal,
    transformation-type: (string-ascii 100),
    value-added: uint,
    before-hash: (buff 32),
    after-hash: (buff 32),
    completed-at: uint
  }
)

;; Transaction history
(define-map transactions
  uint
  {
    transaction-id: uint,
    garment-id: uint,
    from: principal,
    to: principal,
    price: uint,
    transaction-type: (string-ascii 20),
    timestamp: uint
  }
)

;; Environmental impact records
(define-map impact-records
  { user: principal, period: uint }
  {
    garments-saved: uint,
    co2-prevented: uint,
    water-conserved: uint,
    repairs-completed: uint,
    period-start: uint,
    period-end: uint
  }
)

;; Sustainability milestones
(define-map milestones
  { user: principal, milestone-id: uint }
  {
    milestone-type: (string-ascii 50),
    achieved-at: uint,
    reward-points: uint
  }
)

;; public functions

;; Register a new user
(define-public (register-user)
  (let
    (
      (user-id (+ (var-get user-count) u1))
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? users caller)) err-already-exists)
    (map-set users
      caller
      {
        user-id: user-id,
        total-garments: u0,
        garments-resold: u0,
        garments-repaired: u0,
        sustainability-points: u0,
        co2-saved: u0,
        water-saved: u0,
        joined-at: burn-block-height
      }
    )
    (var-set user-count user-id)
    (ok user-id)
  )
)

;; Register a new garment
(define-public (register-garment (material-type (string-ascii 100)) (brand (string-ascii 50)) (co2-footprint uint) (water-usage uint))
  (let
    (
      (garment-id (+ (var-get garment-count) u1))
      (caller tx-sender)
      (user-data (unwrap! (map-get? users caller) err-not-found))
    )
    (asserts! (> (len material-type) u0) err-invalid-params)
    (map-set garments
      garment-id
      {
        garment-id: garment-id,
        owner: caller,
        original-owner: caller,
        material-type: material-type,
        brand: brand,
        status: status-owned,
        sustainability-score: u50,
        co2-footprint: co2-footprint,
        water-usage: water-usage,
        ownership-changes: u0,
        repair-count: u0,
        created-at: burn-block-height,
        updated-at: burn-block-height
      }
    )
    (map-set users
      caller
      (merge user-data { total-garments: (+ (get total-garments user-data) u1) })
    )
    (var-set garment-count garment-id)
    (ok garment-id)
  )
)

;; List garment for resale
(define-public (list-garment (garment-id uint) (price uint) (condition (string-ascii 50)) (description (string-ascii 200)))
  (let
    (
      (garment-data (unwrap! (map-get? garments garment-id) err-not-found))
      (caller tx-sender)
    )
    (asserts! (is-eq caller (get owner garment-data)) err-unauthorized)
    (asserts! (is-eq (get status garment-data) status-owned) err-invalid-status)
    (asserts! (> price u0) err-invalid-params)
    (map-set listings
      garment-id
      {
        garment-id: garment-id,
        seller: caller,
        price: price,
        condition: condition,
        description: description,
        listed-at: burn-block-height,
        active: true
      }
    )
    (map-set garments
      garment-id
      (merge garment-data { status: status-listed, updated-at: burn-block-height })
    )
    (ok true)
  )
)

;; Purchase listed garment
(define-public (purchase-garment (garment-id uint))
  (let
    (
      (garment-data (unwrap! (map-get? garments garment-id) err-not-found))
      (listing-data (unwrap! (map-get? listings garment-id) err-not-found))
      (buyer tx-sender)
      (seller (get seller listing-data))
      (transaction-id (+ (var-get transaction-count) u1))
      (buyer-data (unwrap! (map-get? users buyer) err-not-found))
      (seller-data (unwrap! (map-get? users seller) err-not-found))
    )
    (asserts! (get active listing-data) err-invalid-status)
    (asserts! (not (is-eq buyer seller)) err-unauthorized)
    ;; Update garment ownership
    (map-set garments
      garment-id
      (merge garment-data {
        owner: buyer,
        status: status-sold,
        ownership-changes: (+ (get ownership-changes garment-data) u1),
        updated-at: burn-block-height
      })
    )
    ;; Deactivate listing
    (map-set listings
      garment-id
      (merge listing-data { active: false })
    )
    ;; Record transaction
    (map-set transactions
      transaction-id
      {
        transaction-id: transaction-id,
        garment-id: garment-id,
        from: seller,
        to: buyer,
        price: (get price listing-data),
        transaction-type: "resale",
        timestamp: burn-block-height
      }
    )
    ;; Update buyer stats
    (map-set users
      buyer
      (merge buyer-data {
        total-garments: (+ (get total-garments buyer-data) u1),
        sustainability-points: (+ (get sustainability-points buyer-data) u10)
      })
    )
    ;; Update seller stats
    (map-set users
      seller
      (merge seller-data {
        garments-resold: (+ (get garments-resold seller-data) u1),
        sustainability-points: (+ (get sustainability-points seller-data) u15)
      })
    )
    (var-set transaction-count transaction-id)
    (ok transaction-id)
  )
)

;; Register repair service provider
(define-public (register-repair-service (name (string-ascii 100)) (specialization (string-ascii 100)))
  (let
    (
      (service-id (+ (var-get repair-service-count) u1))
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? repair-services caller)) err-already-exists)
    (asserts! (> (len name) u0) err-invalid-params)
    (map-set repair-services
      caller
      {
        service-id: service-id,
        name: name,
        specialization: specialization,
        verification-status: provider-active,
        total-repairs: u0,
        rating: u50,
        registered-at: burn-block-height
      }
    )
    (var-set repair-service-count service-id)
    (ok service-id)
  )
)

;; Record a repair
(define-public (record-repair (garment-id uint) (service-provider principal) (repair-type (string-ascii 100)) (cost uint) (impact uint))
  (let
    (
      (garment-data (unwrap! (map-get? garments garment-id) err-not-found))
      (service-data (unwrap! (map-get? repair-services service-provider) err-not-found))
      (caller tx-sender)
      (repair-id (var-get repair-service-count))
      (user-data (unwrap! (map-get? users caller) err-not-found))
    )
    (asserts! (is-eq caller (get owner garment-data)) err-unauthorized)
    (map-set repairs
      repair-id
      {
        repair-id: repair-id,
        garment-id: garment-id,
        service-provider: service-provider,
        owner: caller,
        repair-type: repair-type,
        cost: cost,
        sustainability-impact: impact,
        completed-at: burn-block-height
      }
    )
    ;; Update garment
    (map-set garments
      garment-id
      (merge garment-data {
        repair-count: (+ (get repair-count garment-data) u1),
        sustainability-score: (+ (get sustainability-score garment-data) u5),
        updated-at: burn-block-height
      })
    )
    ;; Update service provider
    (map-set repair-services
      service-provider
      (merge service-data { total-repairs: (+ (get total-repairs service-data) u1) })
    )
    ;; Update user stats
    (map-set users
      caller
      (merge user-data {
        garments-repaired: (+ (get garments-repaired user-data) u1),
        sustainability-points: (+ (get sustainability-points user-data) u20),
        co2-saved: (+ (get co2-saved user-data) impact)
      })
    )
    (var-set total-co2-saved (+ (var-get total-co2-saved) impact))
    (ok repair-id)
  )
)

;; Record upcycling
(define-public (record-upcycle (garment-id uint) (transformation-type (string-ascii 100)) (value-added uint) (before-hash (buff 32)) (after-hash (buff 32)))
  (let
    (
      (garment-data (unwrap! (map-get? garments garment-id) err-not-found))
      (caller tx-sender)
      (version (get repair-count garment-data))
    )
    (asserts! (is-eq caller (get owner garment-data)) err-unauthorized)
    (map-set upcycles
      { garment-id: garment-id, version: version }
      {
        original-garment: garment-id,
        transformer: caller,
        transformation-type: transformation-type,
        value-added: value-added,
        before-hash: before-hash,
        after-hash: after-hash,
        completed-at: burn-block-height
      }
    )
    (map-set garments
      garment-id
      (merge garment-data {
        status: status-upcycled,
        sustainability-score: (+ (get sustainability-score garment-data) u15),
        updated-at: burn-block-height
      })
    )
    (ok true)
  )
)

;; Update environmental impact
(define-public (update-impact (period uint) (garments-saved uint) (co2-prevented uint) (water-conserved uint))
  (let
    (
      (caller tx-sender)
      (user-data (unwrap! (map-get? users caller) err-not-found))
    )
    (map-set impact-records
      { user: caller, period: period }
      {
        garments-saved: garments-saved,
        co2-prevented: co2-prevented,
        water-conserved: water-conserved,
        repairs-completed: (get garments-repaired user-data),
        period-start: burn-block-height,
        period-end: (+ burn-block-height u1000)
      }
    )
    (var-set total-co2-saved (+ (var-get total-co2-saved) co2-prevented))
    (var-set total-water-saved (+ (var-get total-water-saved) water-conserved))
    (ok true)
  )
)

;; Award milestone
(define-public (award-milestone (user principal) (milestone-id uint) (milestone-type (string-ascii 50)) (reward-points uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set milestones
      { user: user, milestone-id: milestone-id }
      {
        milestone-type: milestone-type,
        achieved-at: burn-block-height,
        reward-points: reward-points
      }
    )
    (match (map-get? users user)
      user-data (map-set users
        user
        (merge user-data { sustainability-points: (+ (get sustainability-points user-data) reward-points) })
      )
      false
    )
    (ok true)
  )
)

;; Verify repair service provider (owner only)
(define-public (verify-repair-service (provider principal))
  (let
    (
      (service-data (unwrap! (map-get? repair-services provider) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set repair-services
      provider
      (merge service-data { verification-status: provider-verified })
    )
    (ok true)
  )
)

;; read only functions

;; Get garment information
(define-read-only (get-garment (garment-id uint))
  (ok (map-get? garments garment-id))
)

;; Get user profile
(define-read-only (get-user (user principal))
  (ok (map-get? users user))
)

;; Get listing details
(define-read-only (get-listing (garment-id uint))
  (ok (map-get? listings garment-id))
)

;; Get repair service info
(define-read-only (get-repair-service (provider principal))
  (ok (map-get? repair-services provider))
)

;; Get repair record
(define-read-only (get-repair (repair-id uint))
  (ok (map-get? repairs repair-id))
)

;; Get upcycle record
(define-read-only (get-upcycle (garment-id uint) (version uint))
  (ok (map-get? upcycles { garment-id: garment-id, version: version }))
)

;; Get transaction history
(define-read-only (get-transaction (transaction-id uint))
  (ok (map-get? transactions transaction-id))
)

;; Get impact record
(define-read-only (get-impact (user principal) (period uint))
  (ok (map-get? impact-records { user: user, period: period }))
)

;; Get milestone
(define-read-only (get-milestone (user principal) (milestone-id uint))
  (ok (map-get? milestones { user: user, milestone-id: milestone-id }))
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  (ok {
    total-garments: (var-get garment-count),
    total-users: (var-get user-count),
    total-repairs: (var-get repair-service-count),
    total-transactions: (var-get transaction-count),
    total-co2-saved: (var-get total-co2-saved),
    total-water-saved: (var-get total-water-saved)
  })
)

