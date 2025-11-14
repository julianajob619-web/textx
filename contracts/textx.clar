;; TextX - Decentralized Textbook Exchange Platform
;; A peer-to-peer marketplace for students to exchange textbooks and course materials

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-price (err u104))
(define-constant err-invalid-condition (err u105))
(define-constant err-listing-inactive (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-exchange-not-found (err u108))
(define-constant err-invalid-status (err u109))
(define-constant err-not-participant (err u110))
(define-constant err-already-confirmed (err u111))
(define-constant err-transfer-failed (err u112))
(define-constant err-invalid-rating (err u113))
(define-constant err-exchange-incomplete (err u114))
(define-constant err-timeout-not-reached (err u115))

;; Data Variables
(define-data-var listing-counter uint u0)
(define-data-var exchange-counter uint u0)
(define-data-var platform-fee-percentage uint u2) ;; 2% platform fee
(define-data-var min-timeout-blocks uint u144) ;; ~24 hours

;; Data Maps

;; Textbook Listings
(define-map textbook-listings
  { listing-id: uint }
  {
    seller: principal,
    title: (string-ascii 100),
    author: (string-ascii 100),
    course-code: (string-ascii 20),
    condition: uint, ;; 1-10 scale
    price: uint, ;; in micro-STX
    description: (string-utf8 500),
    is-active: bool,
    created-at: uint,
    updated-at: uint
  }
)

;; Exchange Transactions
(define-map exchange-escrows
  { exchange-id: uint }
  {
    listing-id: uint,
    seller: principal,
    buyer: principal,
    amount: uint,
    status: (string-ascii 20), ;; pending, completed, disputed, cancelled, refunded
    seller-confirmed: bool,
    buyer-confirmed: bool,
    created-at: uint,
    timeout-block: uint
  }
)

;; User Profiles
(define-map user-profiles
  { user: principal }
  {
    total-sales: uint,
    total-purchases: uint,
    successful-exchanges: uint,
    disputed-exchanges: uint,
    average-rating: uint, ;; out of 100
    total-ratings: uint,
    joined-at: uint
  }
)

;; Exchange Ratings
(define-map exchange-ratings
  { exchange-id: uint, rater: principal }
  {
    rating: uint, ;; 1-5 scale
    comment: (string-utf8 200),
    created-at: uint
  }
)

;; Listing Index by Seller
(define-map seller-listings
  { seller: principal, index: uint }
  { listing-id: uint }
)

(define-map seller-listing-count
  { seller: principal }
  { count: uint }
)

;; Read-only functions

;; Get listing details
(define-read-only (get-listing (listing-id uint))
  (map-get? textbook-listings { listing-id: listing-id })
)

;; Get exchange details
(define-read-only (get-exchange (exchange-id uint))
  (map-get? exchange-escrows { exchange-id: exchange-id })
)

;; Get user profile
(define-read-only (get-user-profile (user principal))
  (match (map-get? user-profiles { user: user })
    profile (ok profile)
    (ok {
      total-sales: u0,
      total-purchases: u0,
      successful-exchanges: u0,
      disputed-exchanges: u0,
      average-rating: u0,
      total-ratings: u0,
      joined-at: u0
    })
  )
)

;; Get rating for an exchange
(define-read-only (get-rating (exchange-id uint) (rater principal))
  (map-get? exchange-ratings { exchange-id: exchange-id, rater: rater })
)

;; Get current listing counter
(define-read-only (get-listing-counter)
  (ok (var-get listing-counter))
)

;; Get current exchange counter
(define-read-only (get-exchange-counter)
  (ok (var-get exchange-counter))
)

;; Get platform fee percentage
(define-read-only (get-platform-fee-percentage)
  (ok (var-get platform-fee-percentage))
)

;; Calculate platform fee
(define-read-only (calculate-platform-fee (amount uint))
  (ok (/ (* amount (var-get platform-fee-percentage)) u100))
)

;; Get seller listing count
(define-read-only (get-seller-listing-count (seller principal))
  (default-to { count: u0 } (map-get? seller-listing-count { seller: seller }))
)

;; Private functions

;; Initialize or update user profile
(define-private (ensure-user-profile (user principal))
  (match (map-get? user-profiles { user: user })
    profile true
    (map-set user-profiles
      { user: user }
      {
        total-sales: u0,
        total-purchases: u0,
        successful-exchanges: u0,
        disputed-exchanges: u0,
        average-rating: u0,
        total-ratings: u0,
        joined-at: stacks-block-height
      }
    )
  )
)

;; Update user rating
(define-private (update-user-rating (user principal) (new-rating uint))
  (let
    (
      (profile (unwrap! (get-user-profile user) false))
      (current-total (get total-ratings profile))
      (current-avg (get average-rating profile))
      (new-total (+ current-total u1))
      (new-avg (/ (+ (* current-avg current-total) new-rating) new-total))
    )
    (map-set user-profiles
      { user: user }
      (merge profile { 
        average-rating: new-avg,
        total-ratings: new-total
      })
    )
  )
)

;; Public functions

;; List a new textbook
(define-public (list-textbook 
  (title (string-ascii 100))
  (author (string-ascii 100))
  (course-code (string-ascii 20))
  (condition uint)
  (price uint)
  (description (string-utf8 500)))
  (let
    (
      (listing-id (+ (var-get listing-counter) u1))
    )
    ;; Validate inputs
    (asserts! (> price u0) err-invalid-price)
    (asserts! (and (>= condition u1) (<= condition u10)) err-invalid-condition)
    
    ;; Ensure user profile exists
    (ensure-user-profile tx-sender)
    
    ;; Create listing
    (map-set textbook-listings
      { listing-id: listing-id }
      {
        seller: tx-sender,
        title: title,
        author: author,
        course-code: course-code,
        condition: condition,
        price: price,
        description: description,
        is-active: true,
        created-at: stacks-block-height,
        updated-at: stacks-block-height
      }
    )
    
    ;; Update seller listing index
    (let
      (
        (seller-count (get count (get-seller-listing-count tx-sender)))
      )
      (map-set seller-listings
        { seller: tx-sender, index: seller-count }
        { listing-id: listing-id }
      )
      (map-set seller-listing-count
        { seller: tx-sender }
        { count: (+ seller-count u1) }
      )
    )
    
    ;; Increment counter
    (var-set listing-counter listing-id)
    (ok listing-id)
  )
)

;; Update listing price
(define-public (update-listing-price (listing-id uint) (new-price uint))
  (let
    (
      (listing (unwrap! (get-listing listing-id) err-not-found))
    )
    ;; Verify ownership and status
    (asserts! (is-eq (get seller listing) tx-sender) err-unauthorized)
    (asserts! (get is-active listing) err-listing-inactive)
    (asserts! (> new-price u0) err-invalid-price)
    
    ;; Update listing
    (map-set textbook-listings
      { listing-id: listing-id }
      (merge listing {
        price: new-price,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Deactivate listing
(define-public (deactivate-listing (listing-id uint))
  (let
    (
      (listing (unwrap! (get-listing listing-id) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq (get seller listing) tx-sender) err-unauthorized)
    (asserts! (get is-active listing) err-listing-inactive)
    
    ;; Deactivate
    (map-set textbook-listings
      { listing-id: listing-id }
      (merge listing {
        is-active: false,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Reactivate listing
(define-public (reactivate-listing (listing-id uint))
  (let
    (
      (listing (unwrap! (get-listing listing-id) err-not-found))
    )
    ;; Verify ownership
    (asserts! (is-eq (get seller listing) tx-sender) err-unauthorized)
    (asserts! (not (get is-active listing)) err-invalid-status)
    
    ;; Reactivate
    (map-set textbook-listings
      { listing-id: listing-id }
      (merge listing {
        is-active: true,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Make an offer and initiate exchange
(define-public (make-offer (listing-id uint) (offer-amount uint))
  (let
    (
      (listing (unwrap! (get-listing listing-id) err-not-found))
      (exchange-id (+ (var-get exchange-counter) u1))
      (platform-fee (unwrap! (calculate-platform-fee offer-amount) err-invalid-price))
      (total-amount (+ offer-amount platform-fee))
    )
    ;; Validate
    (asserts! (get is-active listing) err-listing-inactive)
    (asserts! (> offer-amount u0) err-invalid-price)
    (asserts! (not (is-eq tx-sender (get seller listing))) err-unauthorized)
    
    ;; Ensure both users have profiles
    (ensure-user-profile tx-sender)
    (ensure-user-profile (get seller listing))
    
    ;; Transfer funds to escrow (contract)
    (unwrap! (stx-transfer? total-amount tx-sender (as-contract tx-sender)) err-transfer-failed)
    
    ;; Create exchange
    (map-set exchange-escrows
      { exchange-id: exchange-id }
      {
        listing-id: listing-id,
        seller: (get seller listing),
        buyer: tx-sender,
        amount: offer-amount,
        status: "pending",
        seller-confirmed: false,
        buyer-confirmed: false,
        created-at: stacks-block-height,
        timeout-block: (+ stacks-block-height (var-get min-timeout-blocks))
      }
    )
    
    ;; Increment counter
    (var-set exchange-counter exchange-id)
    (ok exchange-id)
  )
)

;; Confirm exchange (both parties must confirm)
(define-public (confirm-exchange (exchange-id uint) (is-seller bool))
  (let
    (
      (exchange (unwrap! (get-exchange exchange-id) err-exchange-not-found))
    )
    ;; Validate status
    (asserts! (is-eq (get status exchange) "pending") err-invalid-status)
    
    ;; Check if caller is participant
    (if is-seller
      (begin
        (asserts! (is-eq tx-sender (get seller exchange)) err-not-participant)
        (asserts! (not (get seller-confirmed exchange)) err-already-confirmed)
        
        ;; Mark seller confirmed
        (map-set exchange-escrows
          { exchange-id: exchange-id }
          (merge exchange { seller-confirmed: true })
        )
        
        ;; Check if both confirmed
        (if (get buyer-confirmed exchange)
          (finalize-exchange exchange-id)
          (ok true)
        )
      )
      (begin
        (asserts! (is-eq tx-sender (get buyer exchange)) err-not-participant)
        (asserts! (not (get buyer-confirmed exchange)) err-already-confirmed)
        
        ;; Mark buyer confirmed
        (map-set exchange-escrows
          { exchange-id: exchange-id }
          (merge exchange { buyer-confirmed: true })
        )
        
        ;; Check if both confirmed
        (if (get seller-confirmed exchange)
          (finalize-exchange exchange-id)
          (ok true)
        )
      )
    )
  )
)

;; Finalize exchange and release funds
(define-private (finalize-exchange (exchange-id uint))
  (let
    (
      (exchange (unwrap! (get-exchange exchange-id) err-exchange-not-found))
      (seller (get seller exchange))
      (buyer (get buyer exchange))
      (amount (get amount exchange))
      (seller-profile (unwrap! (get-user-profile seller) err-not-found))
      (buyer-profile (unwrap! (get-user-profile buyer) err-not-found))
    )
    ;; Transfer funds from contract to seller
    (unwrap! (as-contract (stx-transfer? amount tx-sender seller)) err-transfer-failed)
    
    ;; Update exchange status
    (map-set exchange-escrows
      { exchange-id: exchange-id }
      (merge exchange { status: "completed" })
    )
    
    ;; Update seller profile
    (map-set user-profiles
      { user: seller }
      (merge seller-profile {
        total-sales: (+ (get total-sales seller-profile) u1),
        successful-exchanges: (+ (get successful-exchanges seller-profile) u1)
      })
    )
    
    ;; Update buyer profile
    (map-set user-profiles
      { user: buyer }
      (merge buyer-profile {
        total-purchases: (+ (get total-purchases buyer-profile) u1),
        successful-exchanges: (+ (get successful-exchanges buyer-profile) u1)
      })
    )
    
    ;; Deactivate listing
    (let
      (
        (listing (unwrap! (get-listing (get listing-id exchange)) err-not-found))
      )
      (map-set textbook-listings
        { listing-id: (get listing-id exchange) }
        (merge listing { is-active: false })
      )
    )
    
    (ok true)
  )
)

;; Cancel exchange (before both parties confirm)
(define-public (cancel-exchange (exchange-id uint))
  (let
    (
      (exchange (unwrap! (get-exchange exchange-id) err-exchange-not-found))
      (platform-fee (unwrap! (calculate-platform-fee (get amount exchange)) err-invalid-price))
      (total-refund (+ (get amount exchange) platform-fee))
    )
    ;; Only buyer can cancel, and only if pending
    (asserts! (is-eq tx-sender (get buyer exchange)) err-unauthorized)
    (asserts! (is-eq (get status exchange) "pending") err-invalid-status)
    
    ;; Refund buyer from contract
    (unwrap! (as-contract (stx-transfer? total-refund tx-sender (get buyer exchange))) err-transfer-failed)
    
    ;; Update status
    (map-set exchange-escrows
      { exchange-id: exchange-id }
      (merge exchange { status: "cancelled" })
    )
    (ok true)
  )
)

;; Request refund after timeout
(define-public (request-timeout-refund (exchange-id uint))
  (let
    (
      (exchange (unwrap! (get-exchange exchange-id) err-exchange-not-found))
      (platform-fee (unwrap! (calculate-platform-fee (get amount exchange)) err-invalid-price))
      (total-refund (+ (get amount exchange) platform-fee))
    )
    ;; Check timeout reached
    (asserts! (>= stacks-block-height (get timeout-block exchange)) err-timeout-not-reached)
    (asserts! (is-eq (get status exchange) "pending") err-invalid-status)
    (asserts! (is-eq tx-sender (get buyer exchange)) err-unauthorized)
    
    ;; Refund buyer
    (unwrap! (as-contract (stx-transfer? total-refund tx-sender (get buyer exchange))) err-transfer-failed)
    
    ;; Update status
    (map-set exchange-escrows
      { exchange-id: exchange-id }
      (merge exchange { status: "refunded" })
    )
    (ok true)
  )
)

;; Rate exchange participant
(define-public (rate-exchange 
  (exchange-id uint)
  (rating uint)
  (comment (string-utf8 200)))
  (let
    (
      (exchange (unwrap! (get-exchange exchange-id) err-exchange-not-found))
      (is-seller (is-eq tx-sender (get seller exchange)))
      (is-buyer (is-eq tx-sender (get buyer exchange)))
      (rated-user (if is-seller (get buyer exchange) (get seller exchange)))
    )
    ;; Validate
    (asserts! (is-eq (get status exchange) "completed") err-exchange-incomplete)
    (asserts! (or is-seller is-buyer) err-not-participant)
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-rating)
    
    ;; Check if already rated
    (asserts! (is-none (get-rating exchange-id tx-sender)) err-already-exists)
    
    ;; Create rating
    (map-set exchange-ratings
      { exchange-id: exchange-id, rater: tx-sender }
      {
        rating: rating,
        comment: comment,
        created-at: stacks-block-height
      }
    )
    
    ;; Update rated user's average rating (scale to 100)
    (update-user-rating rated-user (* rating u20))
    (ok true)
  )
)

;; Admin functions

;; Update platform fee (owner only)
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-price) ;; Max 10%
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)

;; Update timeout blocks (owner only)
(define-public (set-min-timeout-blocks (new-timeout uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (>= new-timeout u144) err-invalid-status) ;; Min 24 hours
    (var-set min-timeout-blocks new-timeout)
    (ok true)
  )
)

