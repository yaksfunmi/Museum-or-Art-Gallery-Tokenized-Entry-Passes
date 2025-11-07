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

(define-map patron-loyalty principal {
  total-visits: uint,
  loyalty-points: uint,
  tier: (string-ascii 10),
  last-visit-museum: (optional principal)
})

(define-map loyalty-tiers (string-ascii 10) {
  min-visits: uint,
  point-multiplier: uint,
  discount-percent: uint
})

(define-constant ERR-LOYALTY-NOT-FOUND (err u108))

(define-private (initialize-loyalty-tiers)
  (begin
    (map-set loyalty-tiers "bronze" {min-visits: u3, point-multiplier: u1, discount-percent: u5})
    (map-set loyalty-tiers "silver" {min-visits: u10, point-multiplier: u2, discount-percent: u10})
    (map-set loyalty-tiers "gold" {min-visits: u25, point-multiplier: u3, discount-percent: u15})
    (map-set loyalty-tiers "platinum" {min-visits: u50, point-multiplier: u5, discount-percent: u20})
  )
)

(define-private (determine-loyalty-tier (visit-count uint))
  (if (>= visit-count u50) "platinum"
    (if (>= visit-count u25) "gold"
      (if (>= visit-count u10) "silver"
        (if (>= visit-count u3) "bronze" "none")))))

(define-private (calculate-loyalty-discount (user principal) (base-price uint))
  (match (map-get? patron-loyalty user)
    loyalty-data
      (let ((tier (get tier loyalty-data))
            (tier-info (unwrap! (map-get? loyalty-tiers tier) base-price)))
        (- base-price (/ (* base-price (get discount-percent tier-info)) u100)))
    base-price))

(define-public (award-loyalty-points (token-id uint))
  (let ((pass-info (unwrap! (map-get? passes token-id) ERR-NOT-FOUND))
        (owner (unwrap! (nft-get-owner? museum-pass token-id) ERR-NOT-FOUND))
        (museum (get museum pass-info)))
    (asserts! (is-eq tx-sender owner) ERR-OWNER-ONLY)
    (asserts! (get used pass-info) ERR-NOT-FOUND)
    (let ((current-loyalty (default-to {total-visits: u0, loyalty-points: u0, tier: "none", last-visit-museum: none}
                           (map-get? patron-loyalty owner)))
          (new-visits (+ (get total-visits current-loyalty) u1))
          (new-tier (determine-loyalty-tier new-visits))
          (tier-data (unwrap! (map-get? loyalty-tiers new-tier) ERR-LOYALTY-NOT-FOUND))
          (points-earned (* u10 (get point-multiplier tier-data)))
          (new-points (+ (get loyalty-points current-loyalty) points-earned)))
      (map-set patron-loyalty owner {
        total-visits: new-visits,
        loyalty-points: new-points,
        tier: new-tier,
        last-visit-museum: (some museum)})
      (ok points-earned))))

(define-public (redeem-loyalty-discount (user principal) (points-to-use uint))
  (let ((loyalty-data (unwrap! (map-get? patron-loyalty user) ERR-LOYALTY-NOT-FOUND)))
    (asserts! (>= (get loyalty-points loyalty-data) points-to-use) ERR-INSUFFICIENT-PAYMENT)
    (map-set patron-loyalty user 
      (merge loyalty-data {loyalty-points: (- (get loyalty-points loyalty-data) points-to-use)}))
    (ok (/ points-to-use u10))))

(define-read-only (get-patron-loyalty (user principal))
  (map-get? patron-loyalty user))

(define-read-only (get-loyalty-tier-info (tier (string-ascii 10)))
  (map-get? loyalty-tiers tier))

(define-read-only (calculate-discounted-price (user principal) (base-price uint))
  (ok (calculate-loyalty-discount user base-price)))


  (define-data-var voucher-id-nonce uint u0)

(define-map gift-vouchers uint {
  giver: principal,
  recipient: principal,
  museum: principal,
  max-tier-value: uint,
  expiration: uint,
  redeemed: bool
})

(define-constant ERR-VOUCHER-NOT-FOUND (err u109))
(define-constant ERR-VOUCHER-EXPIRED (err u110))
(define-constant ERR-VOUCHER-REDEEMED (err u111))
(define-constant ERR-UNAUTHORIZED-RECIPIENT (err u112))
(define-constant ERR-TIER-EXCEEDS-VOUCHER (err u113))

(define-public (purchase-gift-voucher (recipient principal) (museum principal) (tier (string-ascii 20)) (expiration-blocks uint))
  (let (
    (voucher-id (+ (var-get voucher-id-nonce) u1))
    (museum-info (unwrap! (map-get? museums museum) ERR-NOT-FOUND))
    (tier-pricing (unwrap! (map-get? tier-prices museum) ERR-NOT-FOUND))
    (tier-value (if (is-eq tier "basic") (get basic tier-pricing)
                 (if (is-eq tier "premium") (get premium tier-pricing)
                 (if (is-eq tier "vip") (get vip tier-pricing) u0))))
  )
    (asserts! (get active museum-info) ERR-MUSEUM-INACTIVE)
    (asserts! (> tier-value u0) ERR-INVALID-TIER)
    (try! (stx-transfer? tier-value tx-sender museum))
    (map-set gift-vouchers voucher-id {
      giver: tx-sender,
      recipient: recipient,
      museum: museum,
      max-tier-value: tier-value,
      expiration: (+ stacks-block-height expiration-blocks),
      redeemed: false
    })
    (var-set voucher-id-nonce voucher-id)
    (ok voucher-id)
  )
)

(define-public (redeem-gift-voucher (voucher-id uint) (desired-tier (string-ascii 20)) (duration uint))
  (let (
    (voucher-info (unwrap! (map-get? gift-vouchers voucher-id) ERR-VOUCHER-NOT-FOUND))
    (museum (get museum voucher-info))
    (tier-pricing (unwrap! (map-get? tier-prices museum) ERR-NOT-FOUND))
    (desired-price (if (is-eq desired-tier "basic") (get basic tier-pricing)
                   (if (is-eq desired-tier "premium") (get premium tier-pricing)
                   (if (is-eq desired-tier "vip") (get vip tier-pricing) u0))))
    (token-id (+ (var-get token-id-nonce) u1))
  )
    (asserts! (is-eq tx-sender (get recipient voucher-info)) ERR-UNAUTHORIZED-RECIPIENT)
    (asserts! (not (get redeemed voucher-info)) ERR-VOUCHER-REDEEMED)
    (asserts! (>= (get expiration voucher-info) stacks-block-height) ERR-VOUCHER-EXPIRED)
    (asserts! (<= desired-price (get max-tier-value voucher-info)) ERR-TIER-EXCEEDS-VOUCHER)
    (asserts! (> desired-price u0) ERR-INVALID-TIER)
    (try! (nft-mint? museum-pass token-id tx-sender))
    (map-set passes token-id {
      museum: museum,
      tier: desired-tier,
      expiration: (+ stacks-block-height duration),
      resale-price: none,
      resaleable: true,
      used: false
    })
    (map-set gift-vouchers voucher-id (merge voucher-info {redeemed: true}))
    (var-set token-id-nonce token-id)
    (ok token-id)
  )
)

(define-read-only (get-gift-voucher-info (voucher-id uint))
  (map-get? gift-vouchers voucher-id)
)

(define-read-only (is-voucher-valid (voucher-id uint))
  (match (map-get? gift-vouchers voucher-id)
    voucher-info (and 
      (not (get redeemed voucher-info))
      (>= (get expiration voucher-info) stacks-block-height)
    )
    false
  )
)

(define-data-var exhibition-id-nonce uint u0)

(define-map exhibitions uint {
  museum: principal,
  title: (string-ascii 100),
  start-block: uint,
  end-block: uint,
  min-tier-required: (string-ascii 20),
  active: bool,
  visitor-count: uint
})

(define-map exhibition-visits {exhibition-id: uint, visitor: principal} {
  visit-block: uint,
  pass-id: uint
})

(define-constant ERR-EXHIBITION-NOT-FOUND (err u114))
(define-constant ERR-EXHIBITION-INACTIVE (err u115))
(define-constant ERR-EXHIBITION-NOT-STARTED (err u116))
(define-constant ERR-EXHIBITION-ENDED (err u117))
(define-constant ERR-INSUFFICIENT-TIER (err u118))

(define-private (tier-rank (tier (string-ascii 20)))
  (if (is-eq tier "vip") u3
    (if (is-eq tier "premium") u2
      (if (is-eq tier "basic") u1 u0))))

(define-public (create-exhibition (title (string-ascii 100)) (start-blocks uint) (duration uint) (min-tier (string-ascii 20)))
  (let ((exhibition-id (+ (var-get exhibition-id-nonce) u1))
        (museum-info (unwrap! (map-get? museums tx-sender) ERR-NOT-FOUND)))
    (asserts! (get active museum-info) ERR-MUSEUM-INACTIVE)
    (asserts! (> (tier-rank min-tier) u0) ERR-INVALID-TIER)
    (map-set exhibitions exhibition-id {
      museum: tx-sender,
      title: title,
      start-block: (+ stacks-block-height start-blocks),
      end-block: (+ stacks-block-height start-blocks duration),
      min-tier-required: min-tier,
      active: true,
      visitor-count: u0
    })
    (var-set exhibition-id-nonce exhibition-id)
    (ok exhibition-id)))

(define-public (visit-exhibition (exhibition-id uint) (pass-id uint))
  (let ((exhibition (unwrap! (map-get? exhibitions exhibition-id) ERR-EXHIBITION-NOT-FOUND))
        (pass-info (unwrap! (map-get? passes pass-id) ERR-NOT-FOUND))
        (pass-owner (unwrap! (nft-get-owner? museum-pass pass-id) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender pass-owner) ERR-OWNER-ONLY)
    (asserts! (get active exhibition) ERR-EXHIBITION-INACTIVE)
    (asserts! (>= stacks-block-height (get start-block exhibition)) ERR-EXHIBITION-NOT-STARTED)
    (asserts! (<= stacks-block-height (get end-block exhibition)) ERR-EXHIBITION-ENDED)
    (asserts! (is-eq (get museum pass-info) (get museum exhibition)) ERR-NOT-FOUND)
    (asserts! (is-pass-valid pass-id) ERR-EXPIRED)
    (asserts! (>= (tier-rank (get tier pass-info)) (tier-rank (get min-tier-required exhibition))) ERR-INSUFFICIENT-TIER)
    (map-set exhibition-visits {exhibition-id: exhibition-id, visitor: tx-sender} {
      visit-block: stacks-block-height,
      pass-id: pass-id
    })
    (map-set exhibitions exhibition-id (merge exhibition {visitor-count: (+ (get visitor-count exhibition) u1)}))
    (ok true)))

(define-public (toggle-exhibition-status (exhibition-id uint) (active bool))
  (let ((exhibition (unwrap! (map-get? exhibitions exhibition-id) ERR-EXHIBITION-NOT-FOUND)))
    (asserts! (is-eq tx-sender (get museum exhibition)) ERR-OWNER-ONLY)
    (map-set exhibitions exhibition-id (merge exhibition {active: active}))
    (ok true)))

(define-read-only (get-exhibition-info (exhibition-id uint))
  (map-get? exhibitions exhibition-id))

(define-read-only (get-exhibition-visit (exhibition-id uint) (visitor principal))
  (map-get? exhibition-visits {exhibition-id: exhibition-id, visitor: visitor}))

(define-read-only (can-access-exhibition (exhibition-id uint) (pass-id uint))
  (match (map-get? exhibitions exhibition-id)
    exhibition (match (map-get? passes pass-id)
      pass-info (ok (and
        (get active exhibition)
        (>= stacks-block-height (get start-block exhibition))
        (<= stacks-block-height (get end-block exhibition))
        (is-eq (get museum pass-info) (get museum exhibition))
        (is-pass-valid pass-id)
        (>= (tier-rank (get tier pass-info)) (tier-rank (get min-tier-required exhibition)))))
      (ok false))
    (ok false)))


(define-data-var auction-id-nonce uint u0)

(define-map auctions uint {
  museum: principal,
  title: (string-ascii 100),
  experience-tier: (string-ascii 20),
  start-block: uint,
  end-block: uint,
  min-bid: uint,
  highest-bid: uint,
  highest-bidder: (optional principal),
  settled: bool
})

(define-map auction-bids {auction-id: uint, bidder: principal} {
  bid-amount: uint,
  bid-block: uint
})

(define-constant ERR-AUCTION-NOT-FOUND (err u119))
(define-constant ERR-AUCTION-NOT-STARTED (err u120))
(define-constant ERR-AUCTION-ENDED (err u121))
(define-constant ERR-BID-TOO-LOW (err u122))
(define-constant ERR-AUCTION-NOT-ENDED (err u123))
(define-constant ERR-AUCTION-SETTLED (err u124))

(define-public (create-auction (title (string-ascii 100)) (tier (string-ascii 20)) (start-blocks uint) (duration uint) (min-bid uint))
  (let ((auction-id (+ (var-get auction-id-nonce) u1))
        (museum-info (unwrap! (map-get? museums tx-sender) ERR-NOT-FOUND)))
    (asserts! (get active museum-info) ERR-MUSEUM-INACTIVE)
    (asserts! (> (tier-rank tier) u0) ERR-INVALID-TIER)
    (map-set auctions auction-id {
      museum: tx-sender,
      title: title,
      experience-tier: tier,
      start-block: (+ stacks-block-height start-blocks),
      end-block: (+ stacks-block-height start-blocks duration),
      min-bid: min-bid,
      highest-bid: u0,
      highest-bidder: none,
      settled: false
    })
    (var-set auction-id-nonce auction-id)
    (ok auction-id)))

(define-public (place-bid (auction-id uint) (bid-amount uint))
  (let ((auction (unwrap! (map-get? auctions auction-id) ERR-AUCTION-NOT-FOUND))
        (previous-bid (map-get? auction-bids {auction-id: auction-id, bidder: tx-sender})))
    (asserts! (>= stacks-block-height (get start-block auction)) ERR-AUCTION-NOT-STARTED)
    (asserts! (< stacks-block-height (get end-block auction)) ERR-AUCTION-ENDED)
    (asserts! (not (get settled auction)) ERR-AUCTION-SETTLED)
    (asserts! (>= bid-amount (get min-bid auction)) ERR-BID-TOO-LOW)
    (asserts! (> bid-amount (get highest-bid auction)) ERR-BID-TOO-LOW)
    (try! (stx-transfer? bid-amount tx-sender (as-contract tx-sender)))
    (match previous-bid
      prev (try! (as-contract (stx-transfer? (get bid-amount prev) tx-sender tx-sender)))
      true)
    (map-set auction-bids {auction-id: auction-id, bidder: tx-sender} {bid-amount: bid-amount, bid-block: stacks-block-height})
    (map-set auctions auction-id (merge auction {highest-bid: bid-amount, highest-bidder: (some tx-sender)}))
    (ok true)))

(define-public (settle-auction (auction-id uint))
  (let ((auction (unwrap! (map-get? auctions auction-id) ERR-AUCTION-NOT-FOUND)))
    (asserts! (>= stacks-block-height (get end-block auction)) ERR-AUCTION-NOT-ENDED)
    (asserts! (not (get settled auction)) ERR-AUCTION-SETTLED)
    (match (get highest-bidder auction)
      winner (begin
        (try! (as-contract (stx-transfer? (get highest-bid auction) tx-sender (get museum auction))))
        (map-set auctions auction-id (merge auction {settled: true}))
        (ok (some winner)))
      (begin (map-set auctions auction-id (merge auction {settled: true})) (ok none)))))

(define-read-only (get-auction-info (auction-id uint))
  (map-get? auctions auction-id))

(define-read-only (get-bid-info (auction-id uint) (bidder principal))
  (map-get? auction-bids {auction-id: auction-id, bidder: bidder}))