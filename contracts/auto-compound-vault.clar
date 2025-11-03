(define-constant ERR_UNAUTHORIZED (err u400))
(define-constant ERR_VAULT_NOT_FOUND (err u401))
(define-constant ERR_POOL_NOT_FOUND (err u402))
(define-constant ERR_ALREADY_ENABLED (err u403))
(define-constant ERR_NOT_ENABLED (err u404))
(define-constant ERR_MIN_COMPOUND_NOT_MET (err u405))

(define-constant MIN_COMPOUND_THRESHOLD u1000)
(define-constant COMPOUND_FEE_RATE u50)

(define-map user-vaults
  { user: principal, pool-id: uint }
  {
    auto-compound-enabled: bool,
    total-compounded: uint,
    last-compound-block: uint,
    compound-count: uint
  }
)

(define-map vault-stats
  { pool-id: uint }
  {
    total-vaults: uint,
    total-compounded: uint,
    total-compound-operations: uint
  }
)

(define-data-var total-vaults-active uint u0)

(define-public (enable-auto-compound (pool-id uint))
  (let (
    (vault (map-get? user-vaults { user: tx-sender, pool-id: pool-id }))
    (pool-stats (default-to 
      { total-vaults: u0, total-compounded: u0, total-compound-operations: u0 }
      (map-get? vault-stats { pool-id: pool-id })))
  )
    (asserts! (is-some (contract-call? .Yield-Farming-Dashboard-for-Stacks get-user-stake tx-sender pool-id)) ERR_POOL_NOT_FOUND)
    (asserts! (is-none vault) ERR_ALREADY_ENABLED)
    
    (map-set user-vaults
      { user: tx-sender, pool-id: pool-id }
      {
        auto-compound-enabled: true,
        total-compounded: u0,
        last-compound-block: stacks-block-height,
        compound-count: u0
      }
    )
    
    (map-set vault-stats
      { pool-id: pool-id }
      (merge pool-stats { total-vaults: (+ (get total-vaults pool-stats) u1) })
    )
    
    (var-set total-vaults-active (+ (var-get total-vaults-active) u1))
    (ok true)
  )
)

(define-public (disable-auto-compound (pool-id uint))
  (let (
    (vault (unwrap! (map-get? user-vaults { user: tx-sender, pool-id: pool-id }) ERR_VAULT_NOT_FOUND))
  )
    (asserts! (get auto-compound-enabled vault) ERR_NOT_ENABLED)
    (map-delete user-vaults { user: tx-sender, pool-id: pool-id })
    (var-set total-vaults-active (- (var-get total-vaults-active) u1))
    (ok true)
  )
)

(define-public (compound-vault (user principal) (pool-id uint))
  (let (
    (vault (unwrap! (map-get? user-vaults { user: user, pool-id: pool-id }) ERR_VAULT_NOT_FOUND))
    (pending-rewards (unwrap! (contract-call? .Yield-Farming-Dashboard-for-Stacks get-pending-rewards user pool-id) ERR_POOL_NOT_FOUND))
    (compound-fee (/ (* pending-rewards COMPOUND_FEE_RATE) u10000))
    (net-compound (- pending-rewards compound-fee))
    (pool-stats (default-to 
      { total-vaults: u0, total-compounded: u0, total-compound-operations: u0 }
      (map-get? vault-stats { pool-id: pool-id })))
  )
    (asserts! (get auto-compound-enabled vault) ERR_NOT_ENABLED)
    (asserts! (>= pending-rewards MIN_COMPOUND_THRESHOLD) ERR_MIN_COMPOUND_NOT_MET)
    
    (map-set user-vaults
      { user: user, pool-id: pool-id }
      (merge vault {
        total-compounded: (+ (get total-compounded vault) net-compound),
        last-compound-block: stacks-block-height,
        compound-count: (+ (get compound-count vault) u1)
      })
    )
    
    (map-set vault-stats
      { pool-id: pool-id }
      {
        total-vaults: (get total-vaults pool-stats),
        total-compounded: (+ (get total-compounded pool-stats) net-compound),
        total-compound-operations: (+ (get total-compound-operations pool-stats) u1)
      }
    )
    
    (ok { compounded-amount: net-compound, fee: compound-fee })
  )
)

(define-read-only (get-vault-info (user principal) (pool-id uint))
  (map-get? user-vaults { user: user, pool-id: pool-id })
)

(define-read-only (get-vault-pool-stats (pool-id uint))
  (map-get? vault-stats { pool-id: pool-id })
)

(define-read-only (get-total-active-vaults)
  (var-get total-vaults-active)
)

(define-read-only (calculate-compound-yield (user principal) (pool-id uint) (blocks uint))
  (match (map-get? user-vaults { user: user, pool-id: pool-id })
    vault
    (match (contract-call? .Yield-Farming-Dashboard-for-Stacks get-user-stake user pool-id)
      stake
      (let (
        (principal-amount (get amount stake))
        (compounded-amount (get total-compounded vault))
        (total-base (+ principal-amount compounded-amount))
      )
        (match (contract-call? .Yield-Farming-Dashboard-for-Stacks get-pool-info pool-id)
          pool
          (some (contract-call? .Yield-Farming-Dashboard-for-Stacks calculate-rewards total-base (get apy pool) blocks))
          none
        )
      )
      none
    )
    none
  )
)