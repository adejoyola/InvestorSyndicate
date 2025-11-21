;; InvestorSyndicate - A Group Investment Smart Contract for Stacks
;; Allows users to form investment syndicates and pool capital for deals

;; Constants
(define-constant contract-manager tx-sender)
(define-constant err-manager-only (err u400))
(define-constant err-deal-missing (err u401))
(define-constant err-deal-duplicate (err u402))
(define-constant err-window-closed (err u403))
(define-constant err-window-open (err u404))
(define-constant err-target-not-reached (err u405))
(define-constant err-target-reached (err u406))
(define-constant err-invalid-investment (err u407))
(define-constant err-no-investment-found (err u408))
(define-constant err-payment-failed (err u409))
(define-constant err-parameter-error (err u410))

;; Data Variables
(define-data-var deal-sequence uint u0)

;; Data Maps
(define-map deals
  uint
  {
    lead-investor: principal,
    deal-name: (string-ascii 100),
    deal-memo: (string-ascii 500),
    capital-target: uint,
    investment-window: uint,
    total-committed: uint,
    executed: bool,
    live: bool
  }
)

(define-map commitments
  {deal-id: uint, investor: principal}
  uint
)

(define-map lead-deals
  principal
  (list 100 uint)
)

;; Read-Only Functions

(define-read-only (get-deal (deal-id uint))
  (map-get? deals deal-id)
)

(define-read-only (get-commitment (deal-id uint) (investor principal))
  (default-to u0 (map-get? commitments {deal-id: deal-id, investor: investor}))
)

(define-read-only (get-lead-deals (lead principal))
  (default-to (list) (map-get? lead-deals lead))
)

(define-read-only (get-deal-sequence)
  (var-get deal-sequence)
)

(define-read-only (is-window-closed (deal-id uint))
  (match (map-get? deals deal-id)
    deal (>= stacks-block-height (get investment-window deal))
    false
  )
)

(define-read-only (is-target-reached (deal-id uint))
  (match (map-get? deals deal-id)
    deal (>= (get total-committed deal) (get capital-target deal))
    false
  )
)

;; Public Functions

(define-public (launch-deal (deal-name (string-ascii 100)) (deal-memo (string-ascii 500)) (capital-target uint) (window-duration uint))
  (let
    (
      (deal-id (var-get deal-sequence))
      (investment-window (+ stacks-block-height window-duration))
    )
    (asserts! (> capital-target u0) err-parameter-error)
    (asserts! (> window-duration u0) err-parameter-error)
    
    (map-set deals
      deal-id
      {
        lead-investor: tx-sender,
        deal-name: deal-name,
        deal-memo: deal-memo,
        capital-target: capital-target,
        investment-window: investment-window,
        total-committed: u0,
        executed: false,
        live: true
      }
    )
    
    (map-set lead-deals
      tx-sender
      (unwrap-panic (as-max-len? (append (get-lead-deals tx-sender) deal-id) u100))
    )
    
    (var-set deal-sequence (+ deal-id u1))
    (ok deal-id)
  )
)

(define-public (commit-capital (deal-id uint) (investment-amount uint))
  (let
    (
      (deal (unwrap! (map-get? deals deal-id) err-deal-missing))
      (prior-commitment (get-commitment deal-id tx-sender))
    )
    (asserts! (get live deal) err-deal-missing)
    (asserts! (< stacks-block-height (get investment-window deal)) err-window-closed)
    (asserts! (> investment-amount u0) err-invalid-investment)
    
    (try! (stx-transfer? investment-amount tx-sender (as-contract tx-sender)))
    
    (map-set commitments
      {deal-id: deal-id, investor: tx-sender}
      (+ prior-commitment investment-amount)
    )
    
    (map-set deals
      deal-id
      (merge deal {total-committed: (+ (get total-committed deal) investment-amount)})
    )
    
    (ok true)
  )
)

(define-public (execute-deal (deal-id uint))
  (let
    (
      (deal (unwrap! (map-get? deals deal-id) err-deal-missing))
    )
    (asserts! (is-eq tx-sender (get lead-investor deal)) err-manager-only)
    (asserts! (get live deal) err-deal-missing)
    (asserts! (>= stacks-block-height (get investment-window deal)) err-window-open)
    (asserts! (>= (get total-committed deal) (get capital-target deal)) err-target-not-reached)
    (asserts! (not (get executed deal)) err-target-reached)
    
    (try! (as-contract (stx-transfer? (get total-committed deal) tx-sender (get lead-investor deal))))
    
    (map-set deals
      deal-id
      (merge deal {executed: true, live: false})
    )
    
    (ok true)
  )
)

(define-public (withdraw-commitment (deal-id uint))
  (let
    (
      (deal (unwrap! (map-get? deals deal-id) err-deal-missing))
      (my-commitment (get-commitment deal-id tx-sender))
    )
    (asserts! (get live deal) err-deal-missing)
    (asserts! (>= stacks-block-height (get investment-window deal)) err-window-open)
    (asserts! (< (get total-committed deal) (get capital-target deal)) err-target-reached)
    (asserts! (> my-commitment u0) err-no-investment-found)
    
    (try! (as-contract (stx-transfer? my-commitment tx-sender tx-sender)))
    
    (map-set commitments
      {deal-id: deal-id, investor: tx-sender}
      u0
    )
    
    (map-set deals
      deal-id
      (merge deal {total-committed: (- (get total-committed deal) my-commitment)})
    )
    
    (ok true)
  )
)

(define-public (terminate-deal (deal-id uint))
  (let
    (
      (deal (unwrap! (map-get? deals deal-id) err-deal-missing))
    )
    (asserts! (is-eq tx-sender (get lead-investor deal)) err-manager-only)
    (asserts! (get live deal) err-deal-missing)
    (asserts! (is-eq (get total-committed deal) u0) err-parameter-error)
    
    (map-set deals
      deal-id
      (merge deal {live: false})
    )
    
    (ok true)
  )
)