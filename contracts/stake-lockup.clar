(define-constant ERR_UNAUTHORIZED (err u500))
(define-constant ERR_LOCKUP_NOT_FOUND (err u501))
(define-constant ERR_LOCKUP_ACTIVE (err u502))
(define-constant ERR_INVALID_PERIOD (err u503))
(define-constant ERR_NO_STAKE (err u504))
(define-constant ERR_ALREADY_LOCKED (err u505))

(define-constant LOCK_PERIOD_WEEK u1008)
(define-constant LOCK_PERIOD_MONTH u4320)
(define-constant LOCK_PERIOD_QUARTER u12960)
(define-constant LOCK_PERIOD_HALF_YEAR u25920)

(define-constant MULTIPLIER_WEEK u11000)
(define-constant MULTIPLIER_MONTH u13000)
(define-constant MULTIPLIER_QUARTER u17000)
(define-constant MULTIPLIER_HALF_YEAR u25000)

(define-map stake-lockups
  { user: principal, pool-id: uint }
  {
    locked-amount: uint,
    lock-period: uint,
    locked-at: uint,
    unlock-at: uint,
    multiplier: uint,
    bonus-earned: uint
  }
)

(define-map lockup-stats
  { pool-id: uint }
  {
    total-locked: uint,
    total-lockups: uint,
    total-bonus-distributed: uint
  }
)

(define-data-var total-locked-value uint u0)

(define-public (create-lockup (pool-id uint) (lock-period uint))
  (let (
    (user-stake (unwrap! (contract-call? .Yield-Farming-Dashboard-for-Stacks get-user-stake tx-sender pool-id) ERR_NO_STAKE))
    (stake-amount (get amount user-stake))
    (multiplier (get-period-multiplier lock-period))
    (unlock-block (+ stacks-block-height lock-period))
    (pool-stats (default-to 
      { total-locked: u0, total-lockups: u0, total-bonus-distributed: u0 }
      (map-get? lockup-stats { pool-id: pool-id })))
  )
    (asserts! (> multiplier u0) ERR_INVALID_PERIOD)
    (asserts! (> stake-amount u0) ERR_NO_STAKE)
    (asserts! (is-none (map-get? stake-lockups { user: tx-sender, pool-id: pool-id })) ERR_ALREADY_LOCKED)
    
    (map-set stake-lockups
      { user: tx-sender, pool-id: pool-id }
      {
        locked-amount: stake-amount,
        lock-period: lock-period,
        locked-at: stacks-block-height,
        unlock-at: unlock-block,
        multiplier: multiplier,
        bonus-earned: u0
      }
    )
    
    (map-set lockup-stats
      { pool-id: pool-id }
      {
        total-locked: (+ (get total-locked pool-stats) stake-amount),
        total-lockups: (+ (get total-lockups pool-stats) u1),
        total-bonus-distributed: (get total-bonus-distributed pool-stats)
      }
    )
    
    (var-set total-locked-value (+ (var-get total-locked-value) stake-amount))
    (ok unlock-block)
  )
)

(define-public (unlock-stake (pool-id uint))
  (let (
    (lockup (unwrap! (map-get? stake-lockups { user: tx-sender, pool-id: pool-id }) ERR_LOCKUP_NOT_FOUND))
    (pool-stats (unwrap! (map-get? lockup-stats { pool-id: pool-id }) ERR_LOCKUP_NOT_FOUND))
  )
    (asserts! (>= stacks-block-height (get unlock-at lockup)) ERR_LOCKUP_ACTIVE)
    
    (map-delete stake-lockups { user: tx-sender, pool-id: pool-id })
    
    (map-set lockup-stats
      { pool-id: pool-id }
      (merge pool-stats { 
        total-locked: (- (get total-locked pool-stats) (get locked-amount lockup))
      })
    )
    
    (var-set total-locked-value (- (var-get total-locked-value) (get locked-amount lockup)))
    (ok (get bonus-earned lockup))
  )
)

(define-read-only (get-lockup-info (user principal) (pool-id uint))
  (map-get? stake-lockups { user: user, pool-id: pool-id })
)

(define-read-only (get-lockup-pool-stats (pool-id uint))
  (map-get? lockup-stats { pool-id: pool-id })
)

(define-read-only (get-total-locked)
  (var-get total-locked-value)
)

(define-read-only (is-locked (user principal) (pool-id uint))
  (match (map-get? stake-lockups { user: user, pool-id: pool-id })
    lockup (< stacks-block-height (get unlock-at lockup))
    false
  )
)

(define-read-only (get-period-multiplier (period uint))
  (if (is-eq period LOCK_PERIOD_WEEK) MULTIPLIER_WEEK
    (if (is-eq period LOCK_PERIOD_MONTH) MULTIPLIER_MONTH
      (if (is-eq period LOCK_PERIOD_QUARTER) MULTIPLIER_QUARTER
        (if (is-eq period LOCK_PERIOD_HALF_YEAR) MULTIPLIER_HALF_YEAR
          u0))))
)

(define-read-only (calculate-lockup-bonus (user principal) (pool-id uint))
  (match (map-get? stake-lockups { user: user, pool-id: pool-id })
    lockup
    (match (contract-call? .Yield-Farming-Dashboard-for-Stacks get-pending-rewards user pool-id)
      base-rewards
      (some (/ (* base-rewards (- (get multiplier lockup) u10000)) u10000))
      none
    )
    none
  )
)
