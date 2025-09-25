;; Expert Link - Expertise Verification with Outcome-Based Payments
;; A smart contract for connecting clients with verified experts and handling payments based on outcomes

;; Contract Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-state (err u103))
(define-constant err-insufficient-payment (err u104))
(define-constant err-already-exists (err u105))

;; Data Variables
(define-data-var next-expert-id uint u1)
(define-data-var next-project-id uint u1)
(define-data-var platform-fee-percentage uint u500) ;; 5% = 500 basis points

;; Expert verification levels
(define-constant verification-none u0)
(define-constant verification-basic u1)
(define-constant verification-verified u2)
(define-constant verification-premium u3)

;; Project states
(define-constant project-open u0)
(define-constant project-in-progress u1)
(define-constant project-completed u2)
(define-constant project-disputed u3)
(define-constant project-cancelled u4)

;; Data Maps
(define-map experts
  { expert-id: uint }
  {
    wallet: principal,
    name: (string-ascii 50),
    expertise-area: (string-ascii 100),
    verification-level: uint,
    rating: uint, ;; Out of 1000 (10.00 = 1000)
    total-projects: uint,
    created-at: uint
  }
)

(define-map expert-wallets
  { wallet: principal }
  { expert-id: uint }
)

(define-map projects
  { project-id: uint }
  {
    client: principal,
    expert-id: uint,
    title: (string-ascii 100),
    description: (string-ascii 500),
    payment-amount: uint,
    milestone-count: uint,
    completed-milestones: uint,
    state: uint,
    created-at: uint,
    deadline: uint
  }
)

(define-map project-milestones
  { project-id: uint, milestone-id: uint }
  {
    description: (string-ascii 200),
    payment-percentage: uint, ;; Basis points (10000 = 100%)
    completed: bool,
    approved-by-client: bool
  }
)

(define-map project-escrow
  { project-id: uint }
  { amount: uint }
)

;; Read-only functions
(define-read-only (get-expert (expert-id uint))
  (map-get? experts { expert-id: expert-id })
)

(define-read-only (get-expert-by-wallet (wallet principal))
  (match (map-get? expert-wallets { wallet: wallet })
    expert-data (get-expert (get expert-id expert-data))
    none
  )
)

(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-milestone (project-id uint) (milestone-id uint))
  (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })
)

(define-read-only (get-escrow-amount (project-id uint))
  (default-to u0 (get amount (map-get? project-escrow { project-id: project-id })))
)

(define-read-only (get-platform-fee-percentage)
  (var-get platform-fee-percentage)
)

;; Private functions
(define-private (calculate-platform-fee (amount uint))
  (/ (* amount (var-get platform-fee-percentage)) u10000)
)

;; Public functions

;; Register as an expert
(define-public (register-expert (name (string-ascii 50)) (expertise-area (string-ascii 100)))
  (let
    (
      (expert-id (var-get next-expert-id))
      (current-block burn-block-height)
    )
    (asserts! (is-none (map-get? expert-wallets { wallet: tx-sender })) err-already-exists)
    
    (map-set experts
      { expert-id: expert-id }
      {
        wallet: tx-sender,
        name: name,
        expertise-area: expertise-area,
        verification-level: verification-none,
        rating: u0,
        total-projects: u0,
        created-at: current-block
      }
    )
    
    (map-set expert-wallets
      { wallet: tx-sender }
      { expert-id: expert-id }
    )
    
    (var-set next-expert-id (+ expert-id u1))
    (ok expert-id)
  )
)

;; Verify expert (only contract owner)
(define-public (verify-expert (expert-id uint) (verification-level uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (match (map-get? experts { expert-id: expert-id })
      expert-data
      (begin
        (map-set experts
          { expert-id: expert-id }
          (merge expert-data { verification-level: verification-level })
        )
        (ok true)
      )
      err-not-found
    )
  )
)

;; Create a new project
(define-public (create-project 
  (expert-id uint)
  (title (string-ascii 100))
  (description (string-ascii 500))
  (payment-amount uint)
  (deadline uint)
)
  (let
    (
      (project-id (var-get next-project-id))
      (current-block burn-block-height)
    )
    (asserts! (is-some (map-get? experts { expert-id: expert-id })) err-not-found)
    (asserts! (> payment-amount u0) err-insufficient-payment)
    
    ;; Transfer payment to escrow
    (try! (stx-transfer? payment-amount tx-sender (as-contract tx-sender)))
    
    (map-set projects
      { project-id: project-id }
      {
        client: tx-sender,
        expert-id: expert-id,
        title: title,
        description: description,
        payment-amount: payment-amount,
        milestone-count: u0,
        completed-milestones: u0,
        state: project-open,
        created-at: current-block,
        deadline: deadline
      }
    )
    
    (map-set project-escrow
      { project-id: project-id }
      { amount: payment-amount }
    )
    
    (var-set next-project-id (+ project-id u1))
    (ok project-id)
  )
)

;; Add milestone to project
(define-public (add-milestone 
  (project-id uint)
  (description (string-ascii 200))
  (payment-percentage uint)
)
  (match (map-get? projects { project-id: project-id })
    project-data
    (begin
      (asserts! (is-eq (get client project-data) tx-sender) err-unauthorized)
      (asserts! (is-eq (get state project-data) project-open) err-invalid-state)
      
      (let ((milestone-id (get milestone-count project-data)))
        (map-set project-milestones
          { project-id: project-id, milestone-id: milestone-id }
          {
            description: description,
            payment-percentage: payment-percentage,
            completed: false,
            approved-by-client: false
          }
        )
        
        (map-set projects
          { project-id: project-id }
          (merge project-data { milestone-count: (+ milestone-id u1) })
        )
        (ok milestone-id)
      )
    )
    err-not-found
  )
)

;; Start project (expert accepts)
(define-public (start-project (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project-data
    (match (map-get? expert-wallets { wallet: tx-sender })
      expert-wallet-data
      (begin
        (asserts! (is-eq (get expert-id expert-wallet-data) (get expert-id project-data)) err-unauthorized)
        (asserts! (is-eq (get state project-data) project-open) err-invalid-state)
        
        (map-set projects
          { project-id: project-id }
          (merge project-data { state: project-in-progress })
        )
        (ok true)
      )
      err-unauthorized
    )
    err-not-found
  )
)

;; Complete milestone (expert)
(define-public (complete-milestone (project-id uint) (milestone-id uint))
  (match (map-get? projects { project-id: project-id })
    project-data
    (match (map-get? expert-wallets { wallet: tx-sender })
      expert-wallet-data
      (match (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })
        milestone-data
        (begin
          (asserts! (is-eq (get expert-id expert-wallet-data) (get expert-id project-data)) err-unauthorized)
          (asserts! (is-eq (get state project-data) project-in-progress) err-invalid-state)
          (asserts! (not (get completed milestone-data)) err-invalid-state)
          
          (map-set project-milestones
            { project-id: project-id, milestone-id: milestone-id }
            (merge milestone-data { completed: true })
          )
          (ok true)
        )
        err-not-found
      )
      err-unauthorized
    )
    err-not-found
  )
)

;; Approve milestone and release payment (client)
(define-public (approve-milestone (project-id uint) (milestone-id uint))
  (match (map-get? projects { project-id: project-id })
    project-data
    (match (map-get? project-milestones { project-id: project-id, milestone-id: milestone-id })
      milestone-data
      (match (map-get? experts { expert-id: (get expert-id project-data) })
        expert-data
        (begin
          (asserts! (is-eq (get client project-data) tx-sender) err-unauthorized)
          (asserts! (get completed milestone-data) err-invalid-state)
          (asserts! (not (get approved-by-client milestone-data)) err-invalid-state)
          
          (let
            (
              (payment-amount (get payment-amount project-data))
              (milestone-payment (/ (* payment-amount (get payment-percentage milestone-data)) u10000))
              (platform-fee (calculate-platform-fee milestone-payment))
              (expert-payment (- milestone-payment platform-fee))
              (expert-wallet (get wallet expert-data))
            )
            
            ;; Transfer payment to expert
            (try! (as-contract (stx-transfer? expert-payment tx-sender expert-wallet)))
            
            ;; Transfer platform fee to contract owner
            (try! (as-contract (stx-transfer? platform-fee tx-sender contract-owner)))
            
            ;; Update milestone status
            (map-set project-milestones
              { project-id: project-id, milestone-id: milestone-id }
              (merge milestone-data { approved-by-client: true })
            )
            
            ;; Update project completed milestones
            (map-set projects
              { project-id: project-id }
              (merge project-data { completed-milestones: (+ (get completed-milestones project-data) u1) })
            )
            
            ;; Update escrow amount
            (let ((current-escrow (get-escrow-amount project-id)))
              (map-set project-escrow
                { project-id: project-id }
                { amount: (- current-escrow milestone-payment) }
              )
            )
            
            (ok true)
          )
        )
        err-not-found
      )
      err-not-found
    )
    err-not-found
  )
)

;; Complete project
(define-public (complete-project (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project-data
    (begin
      (asserts! (is-eq (get client project-data) tx-sender) err-unauthorized)
      (asserts! (is-eq (get state project-data) project-in-progress) err-invalid-state)
      
      (map-set projects
        { project-id: project-id }
        (merge project-data { state: project-completed })
      )
      
      ;; Update expert stats
      (match (map-get? experts { expert-id: (get expert-id project-data) })
        expert-data
        (map-set experts
          { expert-id: (get expert-id project-data) }
          (merge expert-data { total-projects: (+ (get total-projects expert-data) u1) })
        )
        false
      )
      
      (ok true)
    )
    err-not-found
  )
)

;; Cancel project (refund remaining escrow to client)
(define-public (cancel-project (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project-data
    (begin
      (asserts! (is-eq (get client project-data) tx-sender) err-unauthorized)
      (asserts! (or (is-eq (get state project-data) project-open) 
                    (is-eq (get state project-data) project-in-progress)) err-invalid-state)
      
      (let ((remaining-escrow (get-escrow-amount project-id)))
        (if (> remaining-escrow u0)
          (try! (as-contract (stx-transfer? remaining-escrow tx-sender (get client project-data))))
          true
        )
      )
      
      (map-set projects
        { project-id: project-id }
        (merge project-data { state: project-cancelled })
      )
      
      (map-set project-escrow
        { project-id: project-id }
        { amount: u0 }
      )
      
      (ok true)
    )
    err-not-found
  )
)

;; Update platform fee (owner only)
(define-public (set-platform-fee-percentage (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u2000) (err u106)) ;; Max 20%
    (var-set platform-fee-percentage new-fee)
    (ok true)
  )
)