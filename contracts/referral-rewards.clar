(define-constant ERR_UNAUTHORIZED (err u300))
(define-constant ERR_INVALID_CODE (err u301))
(define-constant ERR_SELF_REFERRAL (err u302))
(define-constant ERR_ALREADY_REFERRED (err u303))
(define-constant ERR_CODE_EXISTS (err u304))

(define-constant REFERRER_BONUS u500)
(define-constant REFEREE_BONUS u250)
(define-constant MIN_STAKE_FOR_REFERRAL u100000)

(define-map referral-codes
  { code: (string-ascii 10) }
  { 
    owner: principal,
    created-at: uint,
    total-referrals: uint,
    total-rewards: uint
  }
)

(define-map user-referrals
  { user: principal }
  { 
    referrer: principal,
    referred-at: uint,
    referral-rewards: uint
  }
)

(define-map code-to-owner
  { owner: principal }
  { code: (string-ascii 10) }
)

(define-data-var total-referral-rewards uint u0)

(define-public (create-referral-code (code (string-ascii 10)))
  (begin
    (asserts! (is-none (map-get? referral-codes { code: code })) ERR_CODE_EXISTS)
    (asserts! (is-none (map-get? code-to-owner { owner: tx-sender })) ERR_CODE_EXISTS)
    
    (begin
      (map-set referral-codes
        { code: code }
        {
          owner: tx-sender,
          created-at: stacks-block-height,
          total-referrals: u0,
          total-rewards: u0
        }
      )
      (map-set code-to-owner
        { owner: tx-sender }
        { code: code }
      )
      (ok code)
    )
  )
)

(define-public (use-referral-code (code (string-ascii 10)) (stake-amount uint))
  (let (
    (referral-info (unwrap! (map-get? referral-codes { code: code }) ERR_INVALID_CODE))
    (referrer (get owner referral-info))
    (referrer-reward (/ (* stake-amount REFERRER_BONUS) u10000))
    (referee-reward (/ (* stake-amount REFEREE_BONUS) u10000))
  )
    (asserts! (not (is-eq tx-sender referrer)) ERR_SELF_REFERRAL)
    (asserts! (>= stake-amount MIN_STAKE_FOR_REFERRAL) ERR_INVALID_CODE)
    (asserts! (is-none (map-get? user-referrals { user: tx-sender })) ERR_ALREADY_REFERRED)
    
    (map-set user-referrals
      { user: tx-sender }
      {
        referrer: referrer,
        referred-at: stacks-block-height,
        referral-rewards: referee-reward
      }
    )
    
    (map-set referral-codes
      { code: code }
      (merge referral-info {
        total-referrals: (+ (get total-referrals referral-info) u1),
        total-rewards: (+ (get total-rewards referral-info) referrer-reward)
      })
    )
    
    (var-set total-referral-rewards (+ (var-get total-referral-rewards) (+ referrer-reward referee-reward)))
    (ok { referrer-reward: referrer-reward, referee-reward: referee-reward })
  )
)

(define-read-only (get-referral-code (owner principal))
  (map-get? code-to-owner { owner: owner })
)

(define-read-only (get-code-info (code (string-ascii 10)))
  (map-get? referral-codes { code: code })
)

(define-read-only (get-user-referral-info (user principal))
  (map-get? user-referrals { user: user })
)

(define-read-only (get-referral-stats)
  {
    total-rewards-distributed: (var-get total-referral-rewards),
    referrer-bonus-rate: REFERRER_BONUS,
    referee-bonus-rate: REFEREE_BONUS,
    min-stake-required: MIN_STAKE_FOR_REFERRAL
  }
)