;; title: musicRight
;; version: 1.0.0
;; summary: Tokenizes music IP as royalty-bearing NFT derivatives with automated distribution
;; description: This contract manages music IP tokenization, fractionalized ownership,
;;              and automated distribution of streaming fees and licensing proceeds.

;; traits
(define-trait sip009-nft-trait
  (
    (transfer (uint principal principal) (response bool uint))
    (get-owner (uint) (response (optional principal) uint))
    (get-last-token-id () (response uint uint))
  )
)

;; token definitions
(define-non-fungible-token music-rights uint)

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-amount (err u104))
(define-constant err-insufficient-balance (err u105))
(define-constant err-invalid-percentage (err u106))
(define-constant err-transfer-failed (err u107))
(define-constant err-no-royalties (err u108))

;; data vars
(define-data-var last-token-id uint u0)
(define-data-var platform-fee-percentage uint u250) ;; 2.5% (250 basis points)

;; data maps
;; Music IP metadata
(define-map music-ip-data
  { token-id: uint }
  {
    title: (string-ascii 100),
    artist: (string-ascii 100),
    isrc: (string-ascii 20), ;; International Standard Recording Code
    total-shares: uint,
    creator: principal,
    created-at: uint
  }
)

;; Fractional ownership shares
(define-map fractional-shares
  { token-id: uint, owner: principal }
  { shares: uint }
)

;; Total royalties accumulated per token
(define-map total-royalties
  { token-id: uint }
  { amount: uint }
)

;; Unclaimed royalties per shareholder
(define-map unclaimed-royalties
  { token-id: uint, shareholder: principal }
  { amount: uint }
)

;; Royalty distribution history
(define-map royalty-distributions
  { token-id: uint, distribution-id: uint }
  {
    amount: uint,
    source: (string-ascii 50), ;; "streaming", "licensing", etc.
    timestamp: uint
  }
)

(define-map distribution-counter
  { token-id: uint }
  { count: uint }
)

;; Platform accumulated fees
(define-data-var platform-fees-collected uint u0)

;; public functions

;; Mint a new music IP NFT with fractional shares
(define-public (mint-music-ip
    (title (string-ascii 100))
    (artist (string-ascii 100))
    (isrc (string-ascii 20))
    (total-shares uint))
  (let
    (
      (new-token-id (+ (var-get last-token-id) u1))
    )
    (asserts! (> total-shares u0) err-invalid-amount)

    ;; Mint the NFT to the contract itself
    (try! (nft-mint? music-rights new-token-id contract-owner))

    ;; Store music IP metadata
    (map-set music-ip-data
      { token-id: new-token-id }
      {
        title: title,
        artist: artist,
        isrc: isrc,
        total-shares: total-shares,
        creator: tx-sender,
        created-at: stacks-block-height
      }
    )

    ;; Assign all initial shares to creator
    (map-set fractional-shares
      { token-id: new-token-id, owner: tx-sender }
      { shares: total-shares }
    )

    ;; Initialize royalty tracking
    (map-set total-royalties
      { token-id: new-token-id }
      { amount: u0 }
    )

    (map-set distribution-counter
      { token-id: new-token-id }
      { count: u0 }
    )

    (var-set last-token-id new-token-id)
    (ok new-token-id)
  )
)

;; Transfer fractional shares to another owner
(define-public (transfer-shares
    (token-id uint)
    (shares-to-transfer uint)
    (recipient principal))
  (let
    (
      (sender-shares (default-to u0 (get shares (map-get? fractional-shares { token-id: token-id, owner: tx-sender }))))
      (recipient-shares (default-to u0 (get shares (map-get? fractional-shares { token-id: token-id, owner: recipient }))))
    )
    (asserts! (>= sender-shares shares-to-transfer) err-insufficient-balance)
    (asserts! (> shares-to-transfer u0) err-invalid-amount)

    ;; Deduct shares from sender
    (map-set fractional-shares
      { token-id: token-id, owner: tx-sender }
      { shares: (- sender-shares shares-to-transfer) }
    )

    ;; Add shares to recipient
    (map-set fractional-shares
      { token-id: token-id, owner: recipient }
      { shares: (+ recipient-shares shares-to-transfer) }
    )

    (ok true)
  )
)

;; Deposit royalties for a music IP token
(define-public (deposit-royalties
    (token-id uint)
    (amount uint)
    (source (string-ascii 50)))
  (let
    (
      (ip-data (unwrap! (map-get? music-ip-data { token-id: token-id }) err-not-found))
      (platform-fee (/ (* amount (var-get platform-fee-percentage)) u10000))
      (net-royalties (- amount platform-fee))
      (current-total (default-to u0 (get amount (map-get? total-royalties { token-id: token-id }))))
      (dist-count (default-to u0 (get count (map-get? distribution-counter { token-id: token-id }))))
    )
    (asserts! (> amount u0) err-invalid-amount)

    ;; Transfer royalties from sender to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Update platform fees
    (var-set platform-fees-collected (+ (var-get platform-fees-collected) platform-fee))

    ;; Update total royalties for this token
    (map-set total-royalties
      { token-id: token-id }
      { amount: (+ current-total net-royalties) }
    )

    ;; Record distribution
    (map-set royalty-distributions
      { token-id: token-id, distribution-id: dist-count }
      {
        amount: net-royalties,
        source: source,
        timestamp: stacks-block-height
      }
    )

    (map-set distribution-counter
      { token-id: token-id }
      { count: (+ dist-count u1) }
    )

    (ok net-royalties)
  )
)

;; Claim royalties for a shareholder
(define-public (claim-royalties (token-id uint))
  (let
    (
      (ip-data (unwrap! (map-get? music-ip-data { token-id: token-id }) err-not-found))
      (shareholder-shares (default-to u0 (get shares (map-get? fractional-shares { token-id: token-id, owner: tx-sender }))))
      (total-shares (get total-shares ip-data))
      (total-royalty-pool (default-to u0 (get amount (map-get? total-royalties { token-id: token-id }))))
      (already-claimed (default-to u0 (get amount (map-get? unclaimed-royalties { token-id: token-id, shareholder: tx-sender }))))
      (entitled-amount (/ (* total-royalty-pool shareholder-shares) total-shares))
      (claimable-amount (- entitled-amount already-claimed))
    )
    (asserts! (> shareholder-shares u0) err-unauthorized)
    (asserts! (> claimable-amount u0) err-no-royalties)

    ;; Transfer royalties to shareholder
    (try! (as-contract (stx-transfer? claimable-amount tx-sender tx-sender)))

    ;; Update claimed amount
    (map-set unclaimed-royalties
      { token-id: token-id, shareholder: tx-sender }
      { amount: entitled-amount }
    )

    (ok claimable-amount)
  )
)

;; Contract owner can withdraw platform fees
(define-public (withdraw-platform-fees (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get platform-fees-collected)) err-insufficient-balance)

    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set platform-fees-collected (- (var-get platform-fees-collected) amount))

    (ok amount)
  )
)

;; Update platform fee percentage (only contract owner)
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u1000) err-invalid-percentage) ;; Max 10%

    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

;; read only functions

;; Get music IP data
(define-read-only (get-music-ip-data (token-id uint))
  (map-get? music-ip-data { token-id: token-id })
)

;; Get shareholder's shares
(define-read-only (get-shares (token-id uint) (owner principal))
  (default-to u0 (get shares (map-get? fractional-shares { token-id: token-id, owner: owner })))
)

;; Get total royalties for a token
(define-read-only (get-total-royalties (token-id uint))
  (default-to u0 (get amount (map-get? total-royalties { token-id: token-id })))
)

;; Calculate claimable royalties for a shareholder
(define-read-only (get-claimable-royalties (token-id uint) (shareholder principal))
  (let
    (
      (ip-data (unwrap! (map-get? music-ip-data { token-id: token-id }) (err u0)))
      (shareholder-shares (default-to u0 (get shares (map-get? fractional-shares { token-id: token-id, owner: shareholder }))))
      (total-shares (get total-shares ip-data))
      (total-royalty-pool (default-to u0 (get amount (map-get? total-royalties { token-id: token-id }))))
      (already-claimed (default-to u0 (get amount (map-get? unclaimed-royalties { token-id: token-id, shareholder: shareholder }))))
      (entitled-amount (/ (* total-royalty-pool shareholder-shares) total-shares))
    )
    (ok (- entitled-amount already-claimed))
  )
)

;; Get royalty distribution details
(define-read-only (get-distribution (token-id uint) (distribution-id uint))
  (map-get? royalty-distributions { token-id: token-id, distribution-id: distribution-id })
)

;; Get total distribution count for a token
(define-read-only (get-distribution-count (token-id uint))
  (default-to u0 (get count (map-get? distribution-counter { token-id: token-id })))
)

;; Get last token ID
(define-read-only (get-last-token-id)
  (ok (var-get last-token-id))
)

;; Get platform fee percentage
(define-read-only (get-platform-fee-percentage)
  (ok (var-get platform-fee-percentage))
)

;; Get accumulated platform fees
(define-read-only (get-platform-fees-collected)
  (ok (var-get platform-fees-collected))
)

;; Get NFT owner (for SIP-009 compliance)
(define-read-only (get-owner (token-id uint))
  (ok (nft-get-owner? music-rights token-id))
)

;; Get contract owner
(define-read-only (get-contract-owner)
  (ok contract-owner)
)
