(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_POOL_NOT_FOUND (err u101))
(define-constant ERR_INVALID_AMOUNT (err u102))
(define-constant ERR_INSUFFICIENT_BALANCE (err u103))
(define-constant ERR_POOL_EXISTS (err u104))
(define-constant ERR_INVALID_APY (err u105))
(define-constant ERR_POOL_INACTIVE (err u106))

(define-map yield-pools
  { pool-id: uint }
  {
    name: (string-ascii 50),
    token-contract: principal,
    total-staked: uint,
    apy: uint,
    active: bool,
    created-at: uint
  }
)

(define-map user-stakes
  { user: principal, pool-id: uint }
  {
    amount: uint,
    staked-at: uint,
    last-claim: uint
  }
)

(define-map user-total-stakes
  { user: principal }
  { total-amount: uint, active-pools: uint }
)

(define-data-var pool-counter uint u0)
(define-data-var total-value-locked uint u0)
(define-data-var platform-fee uint u250)

(define-public (create-yield-pool (name (string-ascii 50)) (token-contract principal) (apy uint))
  (let ((pool-id (+ (var-get pool-counter) u1)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> apy u0) ERR_INVALID_APY)
    (asserts! (<= apy u10000) ERR_INVALID_APY)
    (map-set yield-pools
      { pool-id: pool-id }
      {
        name: name,
        token-contract: token-contract,
        total-staked: u0,
        apy: apy,
        active: true,
        created-at: stacks-block-height
      }
    )
    (var-set pool-counter pool-id)
    (ok pool-id)
  )
)

(define-public (stake-tokens (pool-id uint) (amount uint))
  (let (
    (pool (unwrap! (map-get? yield-pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
    (current-stake (default-to { amount: u0, staked-at: u0, last-claim: u0 }
                    (map-get? user-stakes { user: tx-sender, pool-id: pool-id })))
    (user-totals (default-to { total-amount: u0, active-pools: u0 }
                  (map-get? user-total-stakes { user: tx-sender })))
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (get active pool) ERR_POOL_INACTIVE)
    
    (map-set yield-pools
      { pool-id: pool-id }
      (merge pool { total-staked: (+ (get total-staked pool) amount) })
    )
    
    (map-set user-stakes
      { user: tx-sender, pool-id: pool-id }
      {
        amount: (+ (get amount current-stake) amount),
        staked-at: (if (is-eq (get amount current-stake) u0) stacks-block-height (get staked-at current-stake)),
        last-claim: stacks-block-height
      }
    )
    
    (map-set user-total-stakes
      { user: tx-sender }
      {
        total-amount: (+ (get total-amount user-totals) amount),
        active-pools: (if (is-eq (get amount current-stake) u0) 
                        (+ (get active-pools user-totals) u1)
                        (get active-pools user-totals))
      }
    )
    
    (var-set total-value-locked (+ (var-get total-value-locked) amount))
    (ok true)
  )
)

(define-public (unstake-tokens (pool-id uint) (amount uint))
  (let (
    (pool (unwrap! (map-get? yield-pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
    (current-stake (unwrap! (map-get? user-stakes { user: tx-sender, pool-id: pool-id }) ERR_POOL_NOT_FOUND))
    (user-totals (unwrap! (map-get? user-total-stakes { user: tx-sender }) ERR_POOL_NOT_FOUND))
  )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (>= (get amount current-stake) amount) ERR_INSUFFICIENT_BALANCE)
    
    (map-set yield-pools
      { pool-id: pool-id }
      (merge pool { total-staked: (- (get total-staked pool) amount) })
    )
    
    (let ((new-amount (- (get amount current-stake) amount)))
      (if (is-eq new-amount u0)
        (begin
          (map-delete user-stakes { user: tx-sender, pool-id: pool-id })
          (map-set user-total-stakes
            { user: tx-sender }
            {
              total-amount: (- (get total-amount user-totals) amount),
              active-pools: (- (get active-pools user-totals) u1)
            }
          )
        )
        (begin
          (map-set user-stakes
            { user: tx-sender, pool-id: pool-id }
            (merge current-stake { amount: new-amount })
          )
          (map-set user-total-stakes
            { user: tx-sender }
            (merge user-totals { total-amount: (- (get total-amount user-totals) amount) })
          )
        )
      )
    )
    
    (var-set total-value-locked (- (var-get total-value-locked) amount))
    (ok true)
  )
)

(define-public (claim-rewards (pool-id uint))
  (let (
    (pool (unwrap! (map-get? yield-pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND))
    (user-stake (unwrap! (map-get? user-stakes { user: tx-sender, pool-id: pool-id }) ERR_POOL_NOT_FOUND))
    (blocks-since-claim (- stacks-block-height (get last-claim user-stake)))
    (rewards (calculate-rewards (get amount user-stake) (get apy pool) blocks-since-claim))
  )
    (map-set user-stakes
      { user: tx-sender, pool-id: pool-id }
      (merge user-stake { last-claim: stacks-block-height })
    )
    (ok rewards)
  )
)

(define-public (update-pool-apy (pool-id uint) (new-apy uint))
  (let ((pool (unwrap! (map-get? yield-pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> new-apy u0) ERR_INVALID_APY)
    (asserts! (<= new-apy u10000) ERR_INVALID_APY)
    (map-set yield-pools
      { pool-id: pool-id }
      (merge pool { apy: new-apy })
    )
    (ok true)
  )
)

(define-public (toggle-pool-status (pool-id uint))
  (let ((pool (unwrap! (map-get? yield-pools { pool-id: pool-id }) ERR_POOL_NOT_FOUND)))
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (map-set yield-pools
      { pool-id: pool-id }
      (merge pool { active: (not (get active pool)) })
    )
    (ok (not (get active pool)))
  )
)

(define-read-only (get-pool-info (pool-id uint))
  (map-get? yield-pools { pool-id: pool-id })
)

(define-read-only (get-user-stake (user principal) (pool-id uint))
  (map-get? user-stakes { user: user, pool-id: pool-id })
)

(define-read-only (get-user-total-stakes (user principal))
  (map-get? user-total-stakes { user: user })
)

(define-read-only (get-total-pools)
  (var-get pool-counter)
)

(define-read-only (get-total-value-locked)
  (var-get total-value-locked)
)

(define-read-only (get-platform-fee)
  (var-get platform-fee)
)

(define-read-only (calculate-rewards (amount uint) (apy uint) (blocks uint))
  (let (
    (annual-reward (/ (* amount apy) u10000))
    (blocks-per-year u52560)
    (reward (/ (* annual-reward blocks) blocks-per-year))
    (fee (/ (* reward (var-get platform-fee)) u10000))
  )
    (- reward fee)
  )
)

(define-read-only (get-pending-rewards (user principal) (pool-id uint))
  (match (map-get? user-stakes { user: user, pool-id: pool-id })
    user-stake
    (match (map-get? yield-pools { pool-id: pool-id })
      pool
      (let (
        (blocks-since-claim (- stacks-block-height (get last-claim user-stake)))
      )
        (some (calculate-rewards (get amount user-stake) (get apy pool) blocks-since-claim))
      )
      none
    )
    none
  )
)

(define-read-only (get-pool-performance (pool-id uint))
  (match (map-get? yield-pools { pool-id: pool-id })
    pool
    (some {
      pool-id: pool-id,
      total-staked: (get total-staked pool),
      apy: (get apy pool),
      active: (get active pool),
      utilization: (if (> (var-get total-value-locked) u0)
                     (/ (* (get total-staked pool) u10000) (var-get total-value-locked))
                     u0)
    })
    none
  )
)

(define-read-only (get-user-dashboard (user principal))
  (match (map-get? user-total-stakes { user: user })
    user-totals
    (some {
      total-staked: (get total-amount user-totals),
      active-pools: (get active-pools user-totals),
      portfolio-share: (if (> (var-get total-value-locked) u0)
                        (/ (* (get total-amount user-totals) u10000) (var-get total-value-locked))
                        u0)
    })
    none
  )
)
