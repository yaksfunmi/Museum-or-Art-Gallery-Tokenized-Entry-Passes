(define-non-fungible-token museum-pass uint)

(define-data-var token-id-nonce uint u0)
(define-data-var contract-owner principal tx-sender)

(define-map passes uint {
  museum: principal,
  tier: (string-ascii 20),
  expiration: uint,
  resale-price: (optional uint),
  resaleable: bool,
  used: bool
}) 

(define-map museums principal {
  name: (string-ascii 50),
  active: bool,
  base-price: uint
})

(define-map tier-prices principal {
  basic: uint,
  premium: uint,
  vip: uint
})

(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-EXPIRED (err u102))
(define-constant ERR-ALREADY-USED (err u103))
(define-constant ERR-NOT-RESALEABLE (err u104))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u105))
(define-constant ERR-MUSEUM-INACTIVE (err u106))
(define-constant ERR-INVALID-TIER (err u107))

(define-read-only (get-last-token-id)
  (ok (var-get token-id-nonce))
)

(define-read-only (get-token-uri (token-id uint))
  (ok none)
)

(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? museum-pass token-id))
)

(define-read-only (get-pass-info (token-id uint))
  (map-get? passes token-id)
)

(define-read-only (get-museum-info (museum principal))
  (map-get? museums museum)
)

(define-read-only (is-pass-valid (token-id uint))
  (match (map-get? passes token-id)
    pass-info (and 
      (not (get used pass-info))
      (>= (get expiration pass-info) stacks-block-height)
    )
    false
  )
)

(define-public (register-museum (name (string-ascii 50)) (basic-price uint) (premium-price uint) (vip-price uint))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
    (map-set museums tx-sender {
      name: name,
      active: true,
      base-price: basic-price
    })
    (map-set tier-prices tx-sender {
      basic: basic-price,
      premium: premium-price,
      vip: vip-price
    })
    (ok true)
  )
)

(define-public (mint-pass (to principal) (tier (string-ascii 20)) (duration uint))
  (let (
    (token-id (+ (var-get token-id-nonce) u1))
    (museum-info (unwrap! (map-get? museums tx-sender) ERR-NOT-FOUND))
    (tier-pricing (unwrap! (map-get? tier-prices tx-sender) ERR-NOT-FOUND))
    (price (if (is-eq tier "basic")
      (get basic tier-pricing)
      (if (is-eq tier "premium")
        (get premium tier-pricing)
        (if (is-eq tier "vip")
          (get vip tier-pricing)
          u0
        )
      )
    ))
  )
    (asserts! (get active museum-info) ERR-MUSEUM-INACTIVE)
    (asserts! (> price u0) ERR-INVALID-TIER)
    (try! (stx-transfer? price to tx-sender))
    (try! (nft-mint? museum-pass token-id to))
    (map-set passes token-id {
      museum: tx-sender,
      tier: tier,
      expiration: (+ stacks-block-height duration),
      resale-price: none,
      resaleable: true,
      used: false
    })
    (var-set token-id-nonce token-id)
    (ok token-id)
  )
)

(define-public (list-for-resale (token-id uint) (price uint))
  (let (
    (pass-info (unwrap! (map-get? passes token-id) ERR-NOT-FOUND))
    (owner (unwrap! (nft-get-owner? museum-pass token-id) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender owner) ERR-OWNER-ONLY)
    (asserts! (get resaleable pass-info) ERR-NOT-RESALEABLE)
    (asserts! (is-pass-valid token-id) ERR-EXPIRED)
    (map-set passes token-id (merge pass-info {resale-price: (some price)}))
    (ok true)
  )
)

(define-public (buy-resale-pass (token-id uint))
  (let (
    (pass-info (unwrap! (map-get? passes token-id) ERR-NOT-FOUND))
    (resale-price (unwrap! (get resale-price pass-info) ERR-NOT-RESALEABLE))
    (current-owner (unwrap! (nft-get-owner? museum-pass token-id) ERR-NOT-FOUND))
  )
    (asserts! (is-pass-valid token-id) ERR-EXPIRED)
    (try! (stx-transfer? resale-price tx-sender current-owner))
    (try! (nft-transfer? museum-pass token-id current-owner tx-sender))
    (map-set passes token-id (merge pass-info {resale-price: none}))
    (ok true)
  )
)

(define-public (use-pass (token-id uint))
  (let (
    (pass-info (unwrap! (map-get? passes token-id) ERR-NOT-FOUND))
    (owner (unwrap! (nft-get-owner? museum-pass token-id) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender owner) ERR-OWNER-ONLY)
    (asserts! (not (get used pass-info)) ERR-ALREADY-USED)
    (asserts! (>= (get expiration pass-info) stacks-block-height) ERR-EXPIRED)
    (map-set passes token-id (merge pass-info {used: true}))
    (ok true)
  )
)

(define-public (set-museum-status (museum principal) (active bool))
  (let (
    (museum-info (unwrap! (map-get? museums museum) ERR-NOT-FOUND))
  )
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
    (map-set museums museum (merge museum-info {active: active}))
    (ok true)
  )
)

(define-public (transfer (token-id uint) (sender principal) (recipient principal))
  (begin
    (asserts! (is-eq tx-sender sender) ERR-OWNER-ONLY)
    (nft-transfer? museum-pass token-id sender recipient)
  )
)

(define-public (set-contract-owner (new-owner principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-owner)) ERR-OWNER-ONLY)
    (var-set contract-owner new-owner)
    (ok true)
  )
)
