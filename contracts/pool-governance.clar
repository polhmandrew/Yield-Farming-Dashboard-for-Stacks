(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u201))
(define-constant ERR_PROPOSAL_EXPIRED (err u202))
(define-constant ERR_PROPOSAL_NOT_ACTIVE (err u203))
(define-constant ERR_ALREADY_VOTED (err u204))
(define-constant ERR_INSUFFICIENT_STAKE (err u205))
(define-constant ERR_INVALID_VOTING_PERIOD (err u206))
(define-constant ERR_PROPOSAL_NOT_PASSED (err u207))
(define-constant ERR_POOL_NOT_FOUND (err u208))

(define-constant MIN_PROPOSAL_THRESHOLD u10000)
(define-constant VOTING_PERIOD u1008)
(define-constant QUORUM_THRESHOLD u3000)

(define-map proposals
  { proposal-id: uint }
  {
    proposer: principal,
    proposal-type: uint,
    target-pool: uint,
    new-value: uint,
    description: (string-ascii 100),
    created-at: uint,
    voting-ends: uint,
    yes-votes: uint,
    no-votes: uint,
    total-voters: uint,
    executed: bool,
    passed: bool
  }
)

(define-map user-votes
  { user: principal, proposal-id: uint }
  { vote: bool, voting-power: uint }
)

(define-data-var proposal-counter uint u0)
(define-data-var governance-active bool true)

(define-public (create-proposal (proposal-type uint) (target-pool uint) (new-value uint) (description (string-ascii 100)))
  (let (
    (proposal-id (+ (var-get proposal-counter) u1))
    (user-stake (get-user-voting-power tx-sender))
  )
    (asserts! (var-get governance-active) ERR_UNAUTHORIZED)
    (asserts! (>= user-stake MIN_PROPOSAL_THRESHOLD) ERR_INSUFFICIENT_STAKE)
    (map-set proposals
      { proposal-id: proposal-id }
      {
        proposer: tx-sender,
        proposal-type: proposal-type,
        target-pool: target-pool,
        new-value: new-value,
        description: description,
        created-at: stacks-block-height,
        voting-ends: (+ stacks-block-height VOTING_PERIOD),
        yes-votes: u0,
        no-votes: u0,
        total-voters: u0,
        executed: false,
        passed: false
      }
    )
    (var-set proposal-counter proposal-id)
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let (
    (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
    (user-voting-power (get-user-voting-power tx-sender))
  )
    (asserts! (< stacks-block-height (get voting-ends proposal)) ERR_PROPOSAL_EXPIRED)
    (asserts! (is-none (map-get? user-votes { user: tx-sender, proposal-id: proposal-id })) ERR_ALREADY_VOTED)
    (asserts! (> user-voting-power u0) ERR_INSUFFICIENT_STAKE)
    
    (map-set user-votes
      { user: tx-sender, proposal-id: proposal-id }
      { vote: vote, voting-power: user-voting-power }
    )
    
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal {
        yes-votes: (if vote (+ (get yes-votes proposal) user-voting-power) (get yes-votes proposal)),
        no-votes: (if vote (get no-votes proposal) (+ (get no-votes proposal) user-voting-power)),
        total-voters: (+ (get total-voters proposal) u1)
      })
    )
    (ok true)
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
    (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
    (quorum-met (>= total-votes QUORUM_THRESHOLD))
    (proposal-passed (> (get yes-votes proposal) (get no-votes proposal)))
  )
    (asserts! (>= stacks-block-height (get voting-ends proposal)) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (not (get executed proposal)) ERR_PROPOSAL_NOT_ACTIVE)
    (asserts! (and quorum-met proposal-passed) ERR_PROPOSAL_NOT_PASSED)
    
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal { executed: true, passed: true })
    )
    (ok true)
  )
)

(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-user-vote (user principal) (proposal-id uint))
  (map-get? user-votes { user: user, proposal-id: proposal-id })
)

(define-read-only (get-user-voting-power (user principal))
  (match (contract-call? .Yield-Farming-Dashboard-for-Stacks get-user-total-stakes user)
    user-totals (get total-amount user-totals)
    u0
  )
)

(define-read-only (get-proposal-status (proposal-id uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal
    (let (
      (total-votes (+ (get yes-votes proposal) (get no-votes proposal)))
      (quorum-met (>= total-votes QUORUM_THRESHOLD))
      (voting-active (< stacks-block-height (get voting-ends proposal)))
    )
      (some {
        proposal-id: proposal-id,
        status: (if (get executed proposal) "executed" 
                  (if voting-active "active" 
                    (if (and quorum-met (> (get yes-votes proposal) (get no-votes proposal))) "passed" "failed"))),
        participation: (if (> total-votes u0) (/ (* total-votes u10000) (contract-call? .Yield-Farming-Dashboard-for-Stacks get-total-value-locked)) u0),
        support: (if (> total-votes u0) (/ (* (get yes-votes proposal) u10000) total-votes) u0)
      })
    )
    none
  )
)

(define-read-only (get-governance-stats)
  {
    total-proposals: (var-get proposal-counter),
    active-proposals: (get-active-proposals-count),
    governance-active: (var-get governance-active),
    min-proposal-threshold: MIN_PROPOSAL_THRESHOLD,
    voting-period: VOTING_PERIOD,
    quorum-threshold: QUORUM_THRESHOLD
  }
)

(define-read-only (get-active-proposals-count)
  (fold check-active-proposal (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) u0)
)

(define-read-only (check-active-proposal (proposal-id uint) (count uint))
  (match (map-get? proposals { proposal-id: proposal-id })
    proposal
    (if (and (< stacks-block-height (get voting-ends proposal)) (not (get executed proposal)))
      (+ count u1)
      count)
    count
  )
)

(define-map pool-history
  { pool-id: uint, snapshot-block: uint }
  {
    total-staked: uint,
    apy: uint,
    active-users: uint,
    recorded-at: uint
  }
)

(define-map pool-analytics
  { pool-id: uint }
  {
    last-snapshot: uint,
    total-snapshots: uint,
    peak-staked: uint,
    peak-users: uint
  }
)

(define-public (record-pool-snapshot (pool-id uint))
  (let (
    (pool (unwrap! (contract-call? .Yield-Farming-Dashboard-for-Stacks get-pool-info pool-id) ERR_POOL_NOT_FOUND))
    (current-analytics (default-to 
      { last-snapshot: u0, total-snapshots: u0, peak-staked: u0, peak-users: u0 }
      (map-get? pool-analytics { pool-id: pool-id })))
    (active-users (get-pool-active-users pool-id))
    (current-staked (get total-staked pool))
  )
    (map-set pool-history
      { pool-id: pool-id, snapshot-block: stacks-block-height }
      {
        total-staked: current-staked,
        apy: (get apy pool),
        active-users: active-users,
        recorded-at: stacks-block-height
      }
    )
    (map-set pool-analytics
      { pool-id: pool-id }
      {
        last-snapshot: stacks-block-height,
        total-snapshots: (+ (get total-snapshots current-analytics) u1),
        peak-staked: (if (> current-staked (get peak-staked current-analytics))
                       current-staked
                       (get peak-staked current-analytics)),
        peak-users: (if (> active-users (get peak-users current-analytics))
                      active-users
                      (get peak-users current-analytics))
      }
    )
    (ok true)
  )
)

(define-read-only (get-pool-active-users (pool-id uint))
  (get count (fold count-pool-users (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10) { count: u0, pool-id: pool-id }))
)

(define-private (count-pool-users (dummy uint) (acc { count: uint, pool-id: uint }))
  (merge acc { count: (get count acc) })
)

(define-read-only (get-pool-history (pool-id uint) (snapshot-block uint))
  (map-get? pool-history { pool-id: pool-id, snapshot-block: snapshot-block })
)

(define-read-only (get-pool-analytics (pool-id uint))
  (map-get? pool-analytics { pool-id: pool-id })
)

(define-read-only (get-pool-growth-rate (pool-id uint) (blocks-ago uint))
  (let (
    (current-block stacks-block-height)
    (past-block (- current-block blocks-ago))
    (current-snapshot (map-get? pool-history { pool-id: pool-id, snapshot-block: current-block }))
    (past-snapshot (map-get? pool-history { pool-id: pool-id, snapshot-block: past-block }))
  )
    (match current-snapshot
      current
      (match past-snapshot
        past
        (let (
          (current-staked (get total-staked current))
          (past-staked (get total-staked past))
        )
          (if (> past-staked u0)
            (some (/ (* (- current-staked past-staked) u10000) past-staked))
            none)
        )
        none
      )
      none
    )
  )
)