;; Decentralized Green Bond Issuance Smart Contract
;; This contract enables the creation, management, and trading of green bonds for eco-projects
;; Features: bond issuance, investment tracking, environmental impact verification, and automated payouts

;; Error constants
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-BOND-NOT-FOUND (err u101))
(define-constant ERR-BOND-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-BOND-NOT-ACTIVE (err u104))
(define-constant ERR-BOND-ALREADY-MATURED (err u105))
(define-constant ERR-INVESTMENT-TOO-SMALL (err u106))
(define-constant ERR-PROJECT-NOT-VERIFIED (err u107))
(define-constant ERR-INVALID-MATURITY-DATE (err u108))
(define-constant ERR-BOND-OVERSUBSCRIBED (err u109))
(define-constant ERR-IMPACT-ALREADY-REPORTED (err u110))
(define-constant ERR-INVALID-IMPACT-DATA (err u111))
(define-constant ERR-COUPON-ALREADY-PAID (err u112))
(define-constant ERR-INVALID-INPUT (err u113))
(define-constant ERR-INVALID-BOND-ID (err u114))

;; Validation constants
(define-constant MIN-INVESTMENT-AMOUNT u1000000) ;; 1 STX minimum investment
(define-constant MAX-BOND-DURATION u31536000) ;; 1 year in seconds
(define-constant MIN-BOND-DURATION u2592000) ;; 30 days in seconds
(define-constant COUPON-PAYMENT-INTERVAL u7776000) ;; 90 days in seconds
(define-constant MAX-TARGET-AMOUNT u1000000000000) ;; 1 million STX max
(define-constant MAX-INTEREST-RATE u2000) ;; 20% max interest rate
(define-constant MAX-PLATFORM-FEE u1000) ;; 10% max platform fee

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data structures
(define-map green-bonds
  { bond-id: uint }
  {
    issuer: principal,
    project-name: (string-utf8 100),
    project-description: (string-utf8 500),
    target-amount: uint,
    current-amount: uint,
    interest-rate: uint, ;; basis points (e.g., 500 = 5%)
    maturity-date: uint,
    issue-date: uint,
    bond-status: (string-ascii 20),
    project-category: (string-ascii 50),
    environmental-impact-target: uint,
    is-verified: bool
  }
)

;; Track investor positions in each bond
(define-map bond-investments
  { bond-id: uint, investor: principal }
  {
    investment-amount: uint,
    investment-date: uint,
    last-coupon-claim: uint
  }
)

;; Track environmental impact reports
(define-map impact-reports
  { bond-id: uint, report-period: uint }
  {
    reporter: principal,
    co2-reduction: uint, ;; in tons
    energy-saved: uint, ;; in kWh
    water-saved: uint, ;; in liters
    report-date: uint,
    verification-status: bool
  }
)

;; Track coupon payments
(define-map coupon-payments
  { bond-id: uint, payment-period: uint }
  {
    payment-date: uint,
    amount-per-unit: uint,
    total-paid: uint
  }
)

;; Global counters and settings
(define-data-var bond-counter uint u0)
(define-data-var platform-fee-rate uint u50) ;; 0.5% in basis points
(define-data-var total-bonds-issued uint u0)
(define-data-var total-green-investment uint u0)

;; Authorization maps
(define-map authorized-verifiers principal bool)
(define-map authorized-issuers principal bool)

;; Initialize contract with owner as first authorized issuer and verifier
(map-set authorized-issuers CONTRACT-OWNER true)
(map-set authorized-verifiers CONTRACT-OWNER true)

;; Input validation functions

;; Validate bond ID
(define-private (is-valid-bond-id (bond-id uint))
  (and 
    (> bond-id u0) 
    (<= bond-id (var-get bond-counter))
  )
)

;; Validate string inputs are not empty
(define-private (is-valid-string-utf8 (str (string-utf8 500)))
  (> (len str) u0)
)

(define-private (is-valid-string-ascii (str (string-ascii 50)))
  (> (len str) u0)
)

;; Validate principal is not contract address
(define-private (is-valid-principal (user principal))
  (not (is-eq user (as-contract tx-sender)))
)

;; Validate amounts are within reasonable bounds
(define-private (is-valid-amount (amount uint))
  (and 
    (> amount u0)
    (<= amount MAX-TARGET-AMOUNT)
  )
)

;; Read-only functions

;; Get bond details by ID
(define-read-only (get-bond-details (bond-id uint))
  (if (is-valid-bond-id bond-id)
    (map-get? green-bonds { bond-id: bond-id })
    none
  )
)

;; Get investor's position in a specific bond
(define-read-only (get-investment-details (bond-id uint) (investor principal))
  (if (and (is-valid-bond-id bond-id) (is-valid-principal investor))
    (map-get? bond-investments { bond-id: bond-id, investor: investor })
    none
  )
)

;; Get environmental impact report for a bond and period
(define-read-only (get-impact-report (bond-id uint) (report-period uint))
  (if (is-valid-bond-id bond-id)
    (map-get? impact-reports { bond-id: bond-id, report-period: report-period })
    none
  )
)

;; Get coupon payment details
(define-read-only (get-coupon-payment (bond-id uint) (payment-period uint))
  (if (is-valid-bond-id bond-id)
    (map-get? coupon-payments { bond-id: bond-id, payment-period: payment-period })
    none
  )
)

;; Calculate current coupon amount for an investor
(define-read-only (calculate-coupon-amount (bond-id uint) (investor principal))
  (let (
    (bond-opt (get-bond-details bond-id))
    (investment-opt (get-investment-details bond-id investor))
  )
    (match bond-opt
      bond-data
      (match investment-opt
        investment-data
        (let (
          (investment-amount (get investment-amount investment-data))
          (interest-rate (get interest-rate bond-data))
          (coupon-amount (/ (* investment-amount interest-rate) u40000)) ;; Quarterly payment (10000 basis points / 4 quarters)
        )
          (ok coupon-amount)
        )
        ERR-BOND-NOT-FOUND
      )
      ERR-BOND-NOT-FOUND
    )
  )
)

;; Check if user is authorized issuer
(define-read-only (is-authorized-issuer (user principal))
  (default-to false (map-get? authorized-issuers user))
)

;; Check if user is authorized verifier
(define-read-only (is-authorized-verifier (user principal))
  (default-to false (map-get? authorized-verifiers user))
)

;; Get platform statistics
(define-read-only (get-platform-stats)
  {
    total-bonds: (var-get total-bonds-issued),
    total-investment: (var-get total-green-investment),
    current-bond-counter: (var-get bond-counter),
    platform-fee-rate: (var-get platform-fee-rate)
  }
)

;; Public functions

;; Add authorized issuer (only contract owner)
(define-public (add-authorized-issuer (issuer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal issuer) ERR-INVALID-INPUT)
    (ok (map-set authorized-issuers issuer true))
  )
)

;; Add authorized verifier (only contract owner)
(define-public (add-authorized-verifier (verifier principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-principal verifier) ERR-INVALID-INPUT)
    (ok (map-set authorized-verifiers verifier true))
  )
)

;; Issue a new green bond
(define-public (issue-green-bond 
  (project-name (string-utf8 100))
  (project-description (string-utf8 500))
  (target-amount uint)
  (interest-rate uint)
  (duration-seconds uint)
  (project-category (string-ascii 50))
  (environmental-impact-target uint))
  (let (
    (new-bond-id (+ (var-get bond-counter) u1))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    (maturity-date (+ current-time duration-seconds))
  )
    ;; Validate inputs
    (asserts! (is-authorized-issuer tx-sender) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-string-utf8 project-name) ERR-INVALID-INPUT)
    (asserts! (is-valid-string-utf8 project-description) ERR-INVALID-INPUT)
    (asserts! (is-valid-string-ascii project-category) ERR-INVALID-INPUT)
    (asserts! (is-valid-amount target-amount) ERR-INVALID-INPUT)
    (asserts! (is-valid-amount environmental-impact-target) ERR-INVALID-INPUT)
    (asserts! (>= duration-seconds MIN-BOND-DURATION) ERR-INVALID-MATURITY-DATE)
    (asserts! (<= duration-seconds MAX-BOND-DURATION) ERR-INVALID-MATURITY-DATE)
    (asserts! (<= interest-rate MAX-INTEREST-RATE) ERR-INVALID-IMPACT-DATA) ;; Max 20% interest rate
    
    ;; Create the bond
    (map-set green-bonds
      { bond-id: new-bond-id }
      {
        issuer: tx-sender,
        project-name: project-name,
        project-description: project-description,
        target-amount: target-amount,
        current-amount: u0,
        interest-rate: interest-rate,
        maturity-date: maturity-date,
        issue-date: current-time,
        bond-status: "active",
        project-category: project-category,
        environmental-impact-target: environmental-impact-target,
        is-verified: false
      }
    )
    
    ;; Update counters
    (var-set bond-counter new-bond-id)
    (var-set total-bonds-issued (+ (var-get total-bonds-issued) u1))
    
    (ok new-bond-id)
  )
)

;; Invest in a green bond
(define-public (invest-in-bond (bond-id uint) (investment-amount uint))
  (let (
    (bond-opt (get-bond-details bond-id))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    (platform-fee (/ (* investment-amount (var-get platform-fee-rate)) u10000))
    (net-investment (- investment-amount platform-fee))
  )
    ;; Validate inputs
    (asserts! (is-valid-bond-id bond-id) ERR-INVALID-BOND-ID)
    (asserts! (is-valid-amount investment-amount) ERR-INVALID-INPUT)
    
    (match bond-opt
      bond-data
      (begin
        ;; Validate investment
        (asserts! (>= investment-amount MIN-INVESTMENT-AMOUNT) ERR-INVESTMENT-TOO-SMALL)
        (asserts! (is-eq (get bond-status bond-data) "active") ERR-BOND-NOT-ACTIVE)
        (asserts! (< current-time (get maturity-date bond-data)) ERR-BOND-ALREADY-MATURED)
        (asserts! (<= (+ (get current-amount bond-data) net-investment) (get target-amount bond-data)) ERR-BOND-OVERSUBSCRIBED)
        
        ;; Transfer funds from investor
        (try! (stx-transfer? investment-amount tx-sender (as-contract tx-sender)))
        
        ;; Update or create investment record
        (let (
          (existing-investment-opt (get-investment-details bond-id tx-sender))
        )
          (match existing-investment-opt
            existing-investment
            ;; Update existing investment
            (map-set bond-investments
              { bond-id: bond-id, investor: tx-sender }
              {
                investment-amount: (+ (get investment-amount existing-investment) net-investment),
                investment-date: (get investment-date existing-investment),
                last-coupon-claim: (get last-coupon-claim existing-investment)
              }
            )
            ;; Create new investment record
            (map-set bond-investments
              { bond-id: bond-id, investor: tx-sender }
              {
                investment-amount: net-investment,
                investment-date: current-time,
                last-coupon-claim: current-time
              }
            )
          )
        )
        
        ;; Update bond current amount
        (map-set green-bonds
          { bond-id: bond-id }
          (merge bond-data { current-amount: (+ (get current-amount bond-data) net-investment) })
        )
        
        ;; Update global investment counter
        (var-set total-green-investment (+ (var-get total-green-investment) net-investment))
        
        (ok net-investment)
      )
      ERR-BOND-NOT-FOUND
    )
  )
)

;; Verify a green project (only authorized verifiers)
(define-public (verify-project (bond-id uint))
  (let (
    (bond-opt (get-bond-details bond-id))
  )
    ;; Validate inputs
    (asserts! (is-valid-bond-id bond-id) ERR-INVALID-BOND-ID)
    
    (match bond-opt
      bond-data
      (begin
        (asserts! (is-authorized-verifier tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (not (get is-verified bond-data)) ERR-IMPACT-ALREADY-REPORTED)
        
        ;; Mark project as verified
        (map-set green-bonds
          { bond-id: bond-id }
          (merge bond-data { is-verified: true })
        )
        
        (ok true)
      )
      ERR-BOND-NOT-FOUND
    )
  )
)

;; Submit environmental impact report
(define-public (submit-impact-report 
  (bond-id uint) 
  (report-period uint)
  (co2-reduction uint)
  (energy-saved uint)
  (water-saved uint))
  (let (
    (bond-opt (get-bond-details bond-id))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
    (existing-report-opt (get-impact-report bond-id report-period))
  )
    ;; Validate inputs
    (asserts! (is-valid-bond-id bond-id) ERR-INVALID-BOND-ID)
    (asserts! (> report-period u0) ERR-INVALID-INPUT)
    
    (match bond-opt
      bond-data
      (begin
        ;; Only bond issuer can submit impact reports
        (asserts! (is-eq tx-sender (get issuer bond-data)) ERR-UNAUTHORIZED-ACCESS)
        ;; Check if report already exists
        (asserts! (is-none existing-report-opt) ERR-IMPACT-ALREADY-REPORTED)
        ;; Validate impact data
        (asserts! (or (> co2-reduction u0) (> energy-saved u0) (> water-saved u0)) ERR-INVALID-IMPACT-DATA)
        
        ;; Create impact report
        (map-set impact-reports
          { bond-id: bond-id, report-period: report-period }
          {
            reporter: tx-sender,
            co2-reduction: co2-reduction,
            energy-saved: energy-saved,
            water-saved: water-saved,
            report-date: current-time,
            verification-status: false
          }
        )
        
        (ok true)
      )
      ERR-BOND-NOT-FOUND
    )
  )
)

;; Verify impact report (only authorized verifiers)
(define-public (verify-impact-report (bond-id uint) (report-period uint))
  (let (
    (report-opt (get-impact-report bond-id report-period))
  )
    ;; Validate inputs
    (asserts! (is-valid-bond-id bond-id) ERR-INVALID-BOND-ID)
    (asserts! (> report-period u0) ERR-INVALID-INPUT)
    
    (match report-opt
      report-data
      (begin
        (asserts! (is-authorized-verifier tx-sender) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (not (get verification-status report-data)) ERR-IMPACT-ALREADY-REPORTED)
        
        ;; Mark report as verified
        (map-set impact-reports
          { bond-id: bond-id, report-period: report-period }
          (merge report-data { verification-status: true })
        )
        
        (ok true)
      )
      ERR-BOND-NOT-FOUND
    )
  )
)

;; Claim coupon payment
(define-public (claim-coupon (bond-id uint))
  (let (
    (bond-opt (get-bond-details bond-id))
    (investment-opt (get-investment-details bond-id tx-sender))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Validate inputs
    (asserts! (is-valid-bond-id bond-id) ERR-INVALID-BOND-ID)
    
    (match bond-opt
      bond-data
      (match investment-opt
        investment-data
        (let (
          (last-claim (get last-coupon-claim investment-data))
          (time-since-last-claim (- current-time last-claim))
        )
          ;; Check if enough time has passed since last claim
          (asserts! (>= time-since-last-claim COUPON-PAYMENT-INTERVAL) ERR-COUPON-ALREADY-PAID)
          ;; Ensure bond is still active or mature
          (asserts! (or (is-eq (get bond-status bond-data) "active") (is-eq (get bond-status bond-data) "mature")) ERR-BOND-NOT-ACTIVE)
          
          ;; Calculate coupon amount directly here
          (let (
            (investment-amount (get investment-amount investment-data))
            (interest-rate (get interest-rate bond-data))
            (coupon-amount (/ (* investment-amount interest-rate) u40000)) ;; Quarterly payment
          )
            ;; Transfer coupon payment to investor
            (try! (as-contract (stx-transfer? coupon-amount tx-sender tx-sender)))
            
            ;; Update last coupon claim time
            (map-set bond-investments
              { bond-id: bond-id, investor: tx-sender }
              (merge investment-data { last-coupon-claim: current-time })
            )
            
            (ok coupon-amount)
          )
        )
        ERR-BOND-NOT-FOUND
      )
      ERR-BOND-NOT-FOUND
    )
  )
)

;; Mature bond and enable principal repayment
(define-public (mature-bond (bond-id uint))
  (let (
    (bond-opt (get-bond-details bond-id))
    (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
  )
    ;; Validate inputs
    (asserts! (is-valid-bond-id bond-id) ERR-INVALID-BOND-ID)
    
    (match bond-opt
      bond-data
      (begin
        ;; Only bond issuer can mature the bond
        (asserts! (is-eq tx-sender (get issuer bond-data)) ERR-UNAUTHORIZED-ACCESS)
        ;; Check if maturity date has passed
        (asserts! (>= current-time (get maturity-date bond-data)) ERR-BOND-NOT-ACTIVE)
        ;; Check if bond is currently active
        (asserts! (is-eq (get bond-status bond-data) "active") ERR-BOND-ALREADY-MATURED)
        
        ;; Update bond status to mature
        (map-set green-bonds
          { bond-id: bond-id }
          (merge bond-data { bond-status: "mature" })
        )
        
        (ok true)
      )
      ERR-BOND-NOT-FOUND
    )
  )
)

;; Redeem principal at maturity
(define-public (redeem-principal (bond-id uint))
  (let (
    (bond-opt (get-bond-details bond-id))
    (investment-opt (get-investment-details bond-id tx-sender))
  )
    ;; Validate inputs
    (asserts! (is-valid-bond-id bond-id) ERR-INVALID-BOND-ID)
    
    (match bond-opt
      bond-data
      (match investment-opt
        investment-data
        (begin
          ;; Check if bond is mature
          (asserts! (is-eq (get bond-status bond-data) "mature") ERR-BOND-NOT-ACTIVE)
          
          (let (
            (principal-amount (get investment-amount investment-data))
          )
            ;; Transfer principal back to investor
            (try! (as-contract (stx-transfer? principal-amount tx-sender tx-sender)))
            
            ;; Remove investment record (or mark as redeemed)
            (map-delete bond-investments { bond-id: bond-id, investor: tx-sender })
            
            (ok principal-amount)
          )
        )
        ERR-BOND-NOT-FOUND
      )
      ERR-BOND-NOT-FOUND
    )
  )
)

;; Update platform fee rate (only contract owner)
(define-public (update-platform-fee-rate (new-rate uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (<= new-rate MAX-PLATFORM-FEE) ERR-INVALID-IMPACT-DATA) ;; Max 10% fee
    (ok (var-set platform-fee-rate new-rate))
  )
)