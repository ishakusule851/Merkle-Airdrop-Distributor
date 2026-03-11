(define-trait sip010-trait (
    (transfer
        (uint principal principal (optional (buff 34)))
        (response bool uint)
    )
    (get-balance
        (principal)
        (response uint uint)
    )
    (get-total-supply
        ()
        (response uint uint)
    )
))

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_AIRDROP_NOT_ACTIVE (err u101))
(define-constant ERR_ALREADY_CLAIMED (err u102))
(define-constant ERR_INVALID_PROOF (err u103))
(define-constant ERR_AIRDROP_ALREADY_INITIALIZED (err u104))
(define-constant ERR_INSUFFICIENT_BALANCE (err u105))
(define-constant ERR_TRANSFER_FAILED (err u106))
(define-constant ERR_AIRDROP_ENDED (err u107))
(define-constant ERR_INVALID_AMOUNT (err u108))
(define-constant ERR_NO_DELEGATE (err u109))
(define-constant ERR_INVALID_TOKEN (err u110))

(define-data-var merkle-root (buff 32) 0x0000000000000000000000000000000000000000000000000000000000000000)
(define-data-var token-contract principal 'SP000000000000000000002Q6VF78)
(define-data-var total-airdrop-amount uint u0)
(define-data-var claimed-amount uint u0)
(define-data-var airdrop-active bool false)
(define-data-var airdrop-end-block uint u0)
(define-data-var max-claims-per-address uint u1)
(define-data-var multiplier-enabled bool false)
(define-data-var base-multiplier uint u100)
(define-data-var multiplier-increment uint u10)

(define-map claimed-addresses
    principal
    uint
)
(define-map airdrop-amounts
    principal
    uint
)

(define-map claim-delegates
    principal
    principal
)

(define-read-only (get-merkle-root)
    (var-get merkle-root)
)

(define-read-only (get-token-contract)
    (var-get token-contract)
)

(define-read-only (get-total-airdrop-amount)
    (var-get total-airdrop-amount)
)

(define-read-only (get-claimed-amount)
    (var-get claimed-amount)
)

(define-read-only (is-airdrop-active)
    (var-get airdrop-active)
)

(define-read-only (get-airdrop-end-block)
    (var-get airdrop-end-block)
)

(define-read-only (has-claimed (address principal))
    (default-to u0 (map-get? claimed-addresses address))
)

(define-read-only (get-remaining-amount)
    (- (var-get total-airdrop-amount) (var-get claimed-amount))
)

(define-read-only (get-claim-status (address principal))
    {
        claimed-count: (has-claimed address),
        max-claims: (var-get max-claims-per-address),
        can-claim: (< (has-claimed address) (var-get max-claims-per-address)),
    }
)

(define-read-only (calculate-multiplier (claim-count uint))
    (let (
            (multiplier-value (+ (var-get base-multiplier) (* claim-count (var-get multiplier-increment))))
        )
        (if (var-get multiplier-enabled)
            multiplier-value
            u100
        )
    )
)

(define-read-only (apply-multiplier (amount uint) (multiplier uint))
    (/ (* amount multiplier) u100)
)

(define-private (combine-hashes
        (left (buff 32))
        (right (buff 32))
    )
    (keccak256 (concat left right))
)

(define-private (verify-merkle-proof-step
        (proof-element (buff 32))
        (current-hash (buff 32))
    )
    (if (<= current-hash proof-element)
        (combine-hashes current-hash proof-element)
        (combine-hashes proof-element current-hash)
    )
)

(define-private (verify-merkle-proof-internal
        (proof (list 20 (buff 32)))
        (leaf (buff 32))
    )
    (fold verify-merkle-proof-step proof leaf)
)

(define-read-only (create-leaf
        (recipient principal)
        (amount uint)
    )
    (sha256 (concat (unwrap-panic (to-consensus-buff? recipient))
        (unwrap-panic (to-consensus-buff? amount))
    ))
)

(define-read-only (verify-merkle-proof
        (proof (list 20 (buff 32)))
        (recipient principal)
        (amount uint)
    )
    (let (
            (leaf (create-leaf recipient amount))
            (computed-root (verify-merkle-proof-internal proof leaf))
            (stored-root (var-get merkle-root))
        )
        (is-eq computed-root stored-root)
    )
)

(define-public (initialize-airdrop
        (root (buff 32))
        (token-contract-address <sip010-trait>)
        (total-amount uint)
        (end-block uint)
        (max-claims uint)
        (enable-multiplier bool)
        (base-mult uint)
        (mult-increment uint)
    )
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (not (var-get airdrop-active)) ERR_AIRDROP_ALREADY_INITIALIZED)
        (asserts! (> total-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (> end-block burn-block-height) ERR_INVALID_AMOUNT)
        (asserts! (> max-claims u0) ERR_INVALID_AMOUNT)
        (asserts! (>= base-mult u100) ERR_INVALID_AMOUNT)

        (var-set merkle-root root)
        (var-set token-contract (contract-of token-contract-address))
        (var-set total-airdrop-amount total-amount)
        (var-set airdrop-end-block end-block)
        (var-set max-claims-per-address max-claims)
        (var-set multiplier-enabled enable-multiplier)
        (var-set base-multiplier base-mult)
        (var-set multiplier-increment mult-increment)
        (var-set airdrop-active true)

        (ok true)
    )
)

(define-public (claim-tokens
        (token <sip010-trait>)
        (proof (list 20 (buff 32)))
        (amount uint)
    )
    (let (
            (recipient tx-sender)
            (current-claims (has-claimed recipient))
            (max-claims (var-get max-claims-per-address))
            (multiplier (calculate-multiplier current-claims))
            (final-amount (apply-multiplier amount multiplier))
        )
        (asserts! (var-get airdrop-active) ERR_AIRDROP_NOT_ACTIVE)
        (asserts! (<= burn-block-height (var-get airdrop-end-block))
            ERR_AIRDROP_ENDED
        )
        (asserts! (< current-claims max-claims) ERR_ALREADY_CLAIMED)
        (asserts! (is-eq (contract-of token) (var-get token-contract))
            ERR_UNAUTHORIZED
        )
        (asserts! (verify-merkle-proof proof recipient amount) ERR_INVALID_PROOF)
        (asserts!
            (<= (+ (var-get claimed-amount) final-amount)
                (var-get total-airdrop-amount)
            )
            ERR_INSUFFICIENT_BALANCE
        )

        (map-set claimed-addresses recipient (+ current-claims u1))
        (var-set claimed-amount (+ (var-get claimed-amount) final-amount))

        (match (contract-call? token transfer final-amount (as-contract tx-sender) recipient
            none
        )
            success (ok final-amount)
            error
            ERR_TRANSFER_FAILED
        )
    )
)

(define-public (set-claim-delegate (delegate principal))
    (begin
        (map-set claim-delegates tx-sender delegate)
        (ok true)
    )
)

(define-public (clear-claim-delegate)
    (begin
        (map-delete claim-delegates tx-sender)
        (ok true)
    )
)

(define-public (recover-foreign-token (token <sip010-trait>) (recipient principal) (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (not (is-eq (contract-of token) (var-get token-contract))) ERR_INVALID_TOKEN)
        (match (contract-call? token transfer amount (as-contract tx-sender) recipient none)
            success (ok amount)
            error ERR_TRANSFER_FAILED
        )
    )
)

(define-read-only (get-claim-delegate (recipient principal))
    (map-get? claim-delegates recipient)
)

(define-public (claim-for
        (token <sip010-trait>)
        (proof (list 20 (buff 32)))
        (recipient principal)
        (amount uint)
    )
    (let (
            (current-claims (has-claimed recipient))
            (max-claims (var-get max-claims-per-address))
            (multiplier (calculate-multiplier current-claims))
            (final-amount (apply-multiplier amount multiplier))
            (dg (map-get? claim-delegates recipient))
        )
        (asserts! (not (is-eq dg none)) ERR_NO_DELEGATE)
        (asserts! (is-eq (unwrap-panic dg) tx-sender) ERR_UNAUTHORIZED)
        (asserts! (var-get airdrop-active) ERR_AIRDROP_NOT_ACTIVE)
        (asserts! (<= burn-block-height (var-get airdrop-end-block)) ERR_AIRDROP_ENDED)
        (asserts! (< current-claims max-claims) ERR_ALREADY_CLAIMED)
        (asserts! (is-eq (contract-of token) (var-get token-contract)) ERR_UNAUTHORIZED)
        (asserts! (verify-merkle-proof proof recipient amount) ERR_INVALID_PROOF)
        (asserts! (<= (+ (var-get claimed-amount) final-amount) (var-get total-airdrop-amount)) ERR_INSUFFICIENT_BALANCE)
        (map-set claimed-addresses recipient (+ current-claims u1))
        (var-set claimed-amount (+ (var-get claimed-amount) final-amount))
        (match (contract-call? token transfer final-amount (as-contract tx-sender) recipient none)
            success (ok final-amount)
            error ERR_TRANSFER_FAILED
        )
    )
)

(define-public (emergency-pause)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set airdrop-active false)
        (ok true)
    )
)

(define-public (emergency-resume)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= burn-block-height (var-get airdrop-end-block))
            ERR_AIRDROP_ENDED
        )
        (var-set airdrop-active true)
        (ok true)
    )
)

(define-public (extend-airdrop (new-end-block uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> new-end-block burn-block-height) ERR_INVALID_AMOUNT)
        (asserts! (> new-end-block (var-get airdrop-end-block))
            ERR_INVALID_AMOUNT
        )
        (var-set airdrop-end-block new-end-block)
        (ok true)
    )
)

(define-public (withdraw-unclaimed-tokens
        (token <sip010-trait>)
        (recipient principal)
    )
    (let ((remaining-amount (get-remaining-amount)))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> burn-block-height (var-get airdrop-end-block))
            ERR_AIRDROP_NOT_ACTIVE
        )
        (asserts! (> remaining-amount u0) ERR_INSUFFICIENT_BALANCE)
        (asserts! (is-eq (contract-of token) (var-get token-contract))
            ERR_UNAUTHORIZED
        )

        (var-set airdrop-active false)

        (match (contract-call? token transfer remaining-amount (as-contract tx-sender)
            recipient none
        )
            success (ok remaining-amount)
            error
            ERR_TRANSFER_FAILED
        )
    )
)

(define-public (update-max-claims (new-max-claims uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> new-max-claims u0) ERR_INVALID_AMOUNT)
        (var-set max-claims-per-address new-max-claims)
        (ok true)
    )
)

(define-public (update-multiplier-settings (enable-mult bool) (base-mult uint) (mult-inc uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (>= base-mult u100) ERR_INVALID_AMOUNT)
        (var-set multiplier-enabled enable-mult)
        (var-set base-multiplier base-mult)
        (var-set multiplier-increment mult-inc)
        (ok true)
    )
)

(define-read-only (get-multiplier-info)
    {
        enabled: (var-get multiplier-enabled),
        base-multiplier: (var-get base-multiplier),
        increment-per-claim: (var-get multiplier-increment),
    }
)

(define-read-only (get-airdrop-info)
    {
        merkle-root: (var-get merkle-root),
        token-contract: (var-get token-contract),
        total-amount: (var-get total-airdrop-amount),
        claimed-amount: (var-get claimed-amount),
        remaining-amount: (get-remaining-amount),
        is-active: (var-get airdrop-active),
        end-block: (var-get airdrop-end-block),
        max-claims-per-address: (var-get max-claims-per-address),
        blocks-remaining: (if (> (var-get airdrop-end-block) burn-block-height)
            (- (var-get airdrop-end-block) burn-block-height)
            u0
        ),
        multiplier-enabled: (var-get multiplier-enabled),
        base-multiplier: (var-get base-multiplier),
        multiplier-increment: (var-get multiplier-increment),
    }
)

(define-read-only (simulate-claim
        (proof (list 20 (buff 32)))
        (recipient principal)
        (amount uint)
    )
    {
        is-valid-proof: (verify-merkle-proof proof recipient amount),
        can-claim: (< (has-claimed recipient) (var-get max-claims-per-address)),
        sufficient-balance: (<= (+ (var-get claimed-amount) amount) (var-get total-airdrop-amount)),
        is-active: (var-get airdrop-active),
        not-expired: (<= burn-block-height (var-get airdrop-end-block)),
    }
)

(define-read-only (get-direct-allocation (recipient principal))
    (default-to u0 (map-get? airdrop-amounts recipient))
)

(define-public (set-direct-allocation (recipient principal) (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (map-set airdrop-amounts recipient amount)
        (ok true)
    )
)

(define-public (claim-direct (token <sip010-trait>))
    (let (
            (recipient tx-sender)
            (allowance (default-to u0 (map-get? airdrop-amounts recipient)))
            (current-claims (has-claimed recipient))
            (max-claims (var-get max-claims-per-address))
            (multiplier (calculate-multiplier current-claims))
            (final-amount (apply-multiplier allowance multiplier))
        )
        (asserts! (var-get airdrop-active) ERR_AIRDROP_NOT_ACTIVE)
        (asserts! (<= burn-block-height (var-get airdrop-end-block)) ERR_AIRDROP_ENDED)
        (asserts! (< current-claims max-claims) ERR_ALREADY_CLAIMED)
        (asserts! (is-eq (contract-of token) (var-get token-contract)) ERR_UNAUTHORIZED)
        (asserts! (> allowance u0) ERR_INVALID_AMOUNT)
        (asserts! (<= (+ (var-get claimed-amount) final-amount) (var-get total-airdrop-amount)) ERR_INSUFFICIENT_BALANCE)
        (map-delete airdrop-amounts recipient)
        (map-set claimed-addresses recipient (+ current-claims u1))
        (var-set claimed-amount (+ (var-get claimed-amount) final-amount))
        (match (contract-call? token transfer final-amount (as-contract tx-sender) recipient none)
            success (ok final-amount)
            error ERR_TRANSFER_FAILED
        )
    )
)

(define-read-only (get-account-overview (account principal))
    (let (
            (claimed-count (has-claimed account))
            (max-claims (var-get max-claims-per-address))
            (direct-allocation (default-to u0 (map-get? airdrop-amounts account)))
            (delegate (map-get? claim-delegates account))
            (remaining-claims (if (> max-claims claimed-count) (- max-claims claimed-count) u0))
            (multiplier (calculate-multiplier claimed-count))
        )
        {
            account: account,
            claimed-count: claimed-count,
            max-claims: max-claims,
            remaining-claims: remaining-claims,
            direct-allocation: direct-allocation,
            has-direct-allocation: (> direct-allocation u0),
            delegate: delegate,
            has-delegate: (not (is-eq delegate none)),
            is-active: (var-get airdrop-active),
            end-block: (var-get airdrop-end-block),
            blocks-remaining: (if (> (var-get airdrop-end-block) burn-block-height)
                (- (var-get airdrop-end-block) burn-block-height)
                u0
            ),
            multiplier: multiplier,
        }
    )
)
