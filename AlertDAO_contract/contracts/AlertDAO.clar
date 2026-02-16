;; title: AlertDAO
;; version: 1.0.0
;; summary: Rapid response governance contract for critical event decision-making
;; description: Enables swift decision-making during critical events through
;;              time-weighted voting and expedited execution for disaster coordination

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-proposal-not-found (err u102))
(define-constant err-proposal-expired (err u103))
(define-constant err-proposal-not-passed (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-proposal-already-executed (err u106))
(define-constant err-invalid-severity (err u107))
(define-constant err-not-member (err u108))
(define-constant err-proposal-active (err u109))

;; Severity levels for alerts (higher = more urgent)
(define-constant severity-low u1)
(define-constant severity-medium u2)
(define-constant severity-high u3)
(define-constant severity-critical u4)

;; Voting periods based on severity (in blocks)
(define-constant voting-period-low u1440)      ;; ~10 days
(define-constant voting-period-medium u720)     ;; ~5 days
(define-constant voting-period-high u144)       ;; ~1 day
(define-constant voting-period-critical u14)    ;; ~2 hours

;; Time weight multipliers (earlier votes have more weight)
(define-constant early-vote-multiplier u200)    ;; 2x weight (first 1/3 of period)
(define-constant mid-vote-multiplier u150)      ;; 1.5x weight (middle 1/3)
(define-constant late-vote-multiplier u100)     ;; 1x weight (last 1/3)

;; data vars
;;
(define-data-var proposal-count uint u0)
(define-data-var minimum-quorum uint u100) ;; Minimum total voting weight needed
(define-data-var pass-threshold uint u60)   ;; Percentage needed to pass (60%)

;; data maps
;;

;; Member registry with voting power
(define-map members
    principal
    {
        voting-power: uint,
        joined-at: uint,
        is-active: bool
    }
)

;; Proposals for rapid response
(define-map proposals
    uint
    {
        proposer: principal,
        title: (string-ascii 100),
        description: (string-utf8 500),
        severity: uint,
        created-at: uint,
        expires-at: uint,
        yes-votes: uint,
        no-votes: uint,
        executed: bool,
        execution-data: (optional (string-utf8 500))
    }
)

;; Track individual votes
(define-map votes
    {proposal-id: uint, voter: principal}
    {
        vote: bool,
        weight: uint,
        voted-at: uint
    }
)

;; public functions
;;

;; Initialize contract (should be called once by owner)
(define-public (initialize)
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (is-none (map-get? members contract-owner)) err-not-authorized)
        (ok (map-set members contract-owner {
            voting-power: u100,
            joined-at: stacks-block-height,
            is-active: true
        }))
    )
)

;; Register a new DAO member (owner only)
(define-public (register-member (member principal) (voting-power uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set members member {
            voting-power: voting-power,
            joined-at: stacks-block-height,
            is-active: true
        }))
    )
)

;; Update member status
(define-public (update-member (member principal) (voting-power uint) (is-active bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (map-set members member {
            voting-power: voting-power,
            joined-at: (default-to stacks-block-height (get joined-at (map-get? members member))),
            is-active: is-active
        }))
    )
)

;; Create a new alert/proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-utf8 500))
    (severity uint))
    (let
        (
            (proposal-id (+ (var-get proposal-count) u1))
            (voting-period (get-voting-period severity))
            (member-info (unwrap! (map-get? members tx-sender) err-not-member))
        )
        (asserts! (get is-active member-info) err-not-authorized)
        (asserts! (and (>= severity severity-low) (<= severity severity-critical)) err-invalid-severity)

        (map-set proposals proposal-id {
            proposer: tx-sender,
            title: title,
            description: description,
            severity: severity,
            created-at: stacks-block-height,
            expires-at: (+ stacks-block-height voting-period),
            yes-votes: u0,
            no-votes: u0,
            executed: false,
            execution-data: none
        })

        (var-set proposal-count proposal-id)
        (ok proposal-id)
    )
)

;; Cast a vote on a proposal (with time-weighted voting)
(define-public (cast-vote (proposal-id uint) (vote-yes bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
            (member-info (unwrap! (map-get? members tx-sender) err-not-member))
            (already-voted (map-get? votes {proposal-id: proposal-id, voter: tx-sender}))
            (base-weight (get voting-power member-info))
            (time-multiplier (calculate-time-weight proposal-id))
            (weighted-vote (* base-weight time-multiplier))
            (final-weight (/ weighted-vote u100))
        )
        ;; Validations
        (asserts! (get is-active member-info) err-not-authorized)
        (asserts! (is-none already-voted) err-already-voted)
        (asserts! (<= stacks-block-height (get expires-at proposal)) err-proposal-expired)

        ;; Record vote
        (map-set votes {proposal-id: proposal-id, voter: tx-sender} {
            vote: vote-yes,
            weight: final-weight,
            voted-at: stacks-block-height
        })

        ;; Update proposal vote counts
        (if vote-yes
            (map-set proposals proposal-id (merge proposal {
                yes-votes: (+ (get yes-votes proposal) final-weight)
            }))
            (map-set proposals proposal-id (merge proposal {
                no-votes: (+ (get no-votes proposal) final-weight)
            }))
        )

        (ok final-weight)
    )
)

;; Execute a passed proposal
(define-public (execute-proposal (proposal-id uint) (execution-data (string-utf8 500)))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
            (member-info (unwrap! (map-get? members tx-sender) err-not-member))
        )
        (asserts! (get is-active member-info) err-not-authorized)
        (asserts! (not (get executed proposal)) err-proposal-already-executed)
        (asserts! (> stacks-block-height (get expires-at proposal)) err-proposal-active)
        (asserts! (has-passed proposal-id) err-proposal-not-passed)

        (map-set proposals proposal-id (merge proposal {
            executed: true,
            execution-data: (some execution-data)
        }))

        (ok true)
    )
)

;; Emergency execution for critical proposals (can execute before expiry if threshold met)
(define-public (emergency-execute (proposal-id uint) (execution-data (string-utf8 500)))
    (let
        (
            (proposal (unwrap! (map-get? proposals proposal-id) err-proposal-not-found))
            (member-info (unwrap! (map-get? members tx-sender) err-not-member))
        )
        (asserts! (get is-active member-info) err-not-authorized)
        (asserts! (is-eq (get severity proposal) severity-critical) err-not-authorized)
        (asserts! (not (get executed proposal)) err-proposal-already-executed)
        (asserts! (<= stacks-block-height (get expires-at proposal)) err-proposal-expired)
        (asserts! (has-passed proposal-id) err-proposal-not-passed)

        (map-set proposals proposal-id (merge proposal {
            executed: true,
            execution-data: (some execution-data)
        }))

        (ok true)
    )
)

;; Update governance parameters
(define-public (update-quorum (new-quorum uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (ok (var-set minimum-quorum new-quorum))
    )
)

(define-public (update-threshold (new-threshold uint))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= new-threshold u100) err-not-authorized)
        (ok (var-set pass-threshold new-threshold))
    )
)

;; read only functions
;;

;; Get voting period based on severity
(define-read-only (get-voting-period (severity uint))
    (if (is-eq severity severity-critical)
        voting-period-critical
        (if (is-eq severity severity-high)
            voting-period-high
            (if (is-eq severity severity-medium)
                voting-period-medium
                voting-period-low
            )
        )
    )
)

;; Calculate time-based voting weight multiplier
(define-read-only (calculate-time-weight (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let
            (
                (created (get created-at proposal))
                (expires (get expires-at proposal))
                (current stacks-block-height)
                (total-period (- expires created))
                (elapsed (- current created))
                (period-third (/ total-period u3))
            )
            (if (<= elapsed period-third)
                early-vote-multiplier
                (if (<= elapsed (* period-third u2))
                    mid-vote-multiplier
                    late-vote-multiplier
                )
            )
        )
        u100
    )
)

;; Check if proposal has passed
(define-read-only (has-passed (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (let
            (
                (yes (get yes-votes proposal))
                (no (get no-votes proposal))
                (total (+ yes no))
                (threshold (var-get pass-threshold))
                (quorum (var-get minimum-quorum))
            )
            (and
                (>= total quorum)
                (>= (* yes u100) (* total threshold))
            )
        )
        false
    )
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (ok (map-get? proposals proposal-id))
)

;; Get vote details
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (ok (map-get? votes {proposal-id: proposal-id, voter: voter}))
)

;; Get member details
(define-read-only (get-member (member principal))
    (ok (map-get? members member))
)

;; Get current proposal count
(define-read-only (get-proposal-count)
    (ok (var-get proposal-count))
)

;; Get governance parameters
(define-read-only (get-governance-params)
    (ok {
        minimum-quorum: (var-get minimum-quorum),
        pass-threshold: (var-get pass-threshold)
    })
)

;; Get proposal status
(define-read-only (get-proposal-status (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal
        (ok {
            is-active: (<= stacks-block-height (get expires-at proposal)),
            is-passed: (has-passed proposal-id),
            is-executed: (get executed proposal),
            time-weight: (calculate-time-weight proposal-id)
        })
        err-proposal-not-found
    )
)

;; private functions
;;

