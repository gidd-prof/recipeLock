;; title: recipeLock
;; version: 1.0.0
;; summary: Encrypted, token-gated vault for proprietary culinary recipe hashes
;; description: Provides secure storage for recipe hashes with conditional commercial licensing on-chain

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-price (err u104))
(define-constant err-payment-failed (err u105))
(define-constant err-not-licensed (err u106))

;; data vars
(define-data-var recipe-nonce uint u0)

;; data maps

;; Recipe vault - stores encrypted recipe hashes
(define-map recipes
    { recipe-id: uint }
    {
        owner: principal,
        recipe-hash: (buff 32),
        encrypted-data: (string-ascii 256),
        created-at: uint,
        is-active: bool
    }
)

;; Access control - token-gated access tokens
(define-map access-tokens
    { holder: principal, recipe-id: uint }
    {
        granted-at: uint,
        expires-at: (optional uint),
        access-level: (string-ascii 20)
    }
)

;; Commercial licenses - conditional licensing
(define-map commercial-licenses
    { recipe-id: uint }
    {
        is-available: bool,
        license-price: uint,
        license-terms: (string-ascii 256),
        royalty-percentage: uint
    }
)

;; License holders - track who has licensed what
(define-map license-holders
    { licensee: principal, recipe-id: uint }
    {
        licensed-at: uint,
        amount-paid: uint,
        is-active: bool
    }
)

;; Revenue tracking
(define-map recipe-revenue
    { recipe-id: uint }
    { total-earned: uint }
)

;; public functions

;; Store a new recipe hash in the vault
(define-public (store-recipe (recipe-hash (buff 32)) (encrypted-data (string-ascii 256)))
    (let
        (
            (recipe-id (var-get recipe-nonce))
        )
        (asserts! (is-none (map-get? recipes { recipe-id: recipe-id })) err-already-exists)

        ;; Store recipe
        (map-set recipes
            { recipe-id: recipe-id }
            {
                owner: tx-sender,
                recipe-hash: recipe-hash,
                encrypted-data: encrypted-data,
                created-at: stacks-block-height,
                is-active: true
            }
        )

        ;; Grant owner full access
        (map-set access-tokens
            { holder: tx-sender, recipe-id: recipe-id }
            {
                granted-at: stacks-block-height,
                expires-at: none,
                access-level: "owner"
            }
        )

        ;; Increment nonce
        (var-set recipe-nonce (+ recipe-id u1))

        (ok recipe-id)
    )
)

;; Grant access token to a user
(define-public (grant-access (recipe-id uint) (holder principal) (access-level (string-ascii 20)) (expires-at (optional uint)))
    (let
        (
            (recipe (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
        )
        (asserts! (is-eq (get owner recipe) tx-sender) err-unauthorized)

        (map-set access-tokens
            { holder: holder, recipe-id: recipe-id }
            {
                granted-at: stacks-block-height,
                expires-at: expires-at,
                access-level: access-level
            }
        )

        (ok true)
    )
)

;; Revoke access token
(define-public (revoke-access (recipe-id uint) (holder principal))
    (let
        (
            (recipe (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
        )
        (asserts! (is-eq (get owner recipe) tx-sender) err-unauthorized)
        (asserts! (not (is-eq holder tx-sender)) err-unauthorized) ;; Cannot revoke own access

        (map-delete access-tokens { holder: holder, recipe-id: recipe-id })

        (ok true)
    )
)

;; Set commercial license terms
(define-public (set-license-terms (recipe-id uint) (is-available bool) (license-price uint) (license-terms (string-ascii 256)) (royalty-percentage uint))
    (let
        (
            (recipe (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
        )
        (asserts! (is-eq (get owner recipe) tx-sender) err-unauthorized)
        (asserts! (<= royalty-percentage u100) err-invalid-price) ;; Max 100% royalty

        (map-set commercial-licenses
            { recipe-id: recipe-id }
            {
                is-available: is-available,
                license-price: license-price,
                license-terms: license-terms,
                royalty-percentage: royalty-percentage
            }
        )

        (ok true)
    )
)

;; Purchase commercial license
(define-public (purchase-license (recipe-id uint))
    (let
        (
            (recipe (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
            (license (unwrap! (map-get? commercial-licenses { recipe-id: recipe-id }) err-not-found))
            (license-price (get license-price license))
            (recipe-owner (get owner recipe))
        )
        (asserts! (get is-available license) err-unauthorized)
        (asserts! (> license-price u0) err-invalid-price)

        ;; Transfer payment to recipe owner
        (unwrap! (stx-transfer? license-price tx-sender recipe-owner) err-payment-failed)

        ;; Grant license
        (map-set license-holders
            { licensee: tx-sender, recipe-id: recipe-id }
            {
                licensed-at: stacks-block-height,
                amount-paid: license-price,
                is-active: true
            }
        )

        ;; Track revenue
        (map-set recipe-revenue
            { recipe-id: recipe-id }
            {
                total-earned: (+
                    license-price
                    (default-to u0 (get total-earned (map-get? recipe-revenue { recipe-id: recipe-id })))
                )
            }
        )

        (ok true)
    )
)

;; Revoke a commercial license
(define-public (revoke-license (recipe-id uint) (licensee principal))
    (let
        (
            (recipe (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
            (license-holder (unwrap! (map-get? license-holders { licensee: licensee, recipe-id: recipe-id }) err-not-found))
        )
        (asserts! (is-eq (get owner recipe) tx-sender) err-unauthorized)

        (map-set license-holders
            { licensee: licensee, recipe-id: recipe-id }
            (merge license-holder { is-active: false })
        )

        (ok true)
    )
)

;; Deactivate a recipe
(define-public (deactivate-recipe (recipe-id uint))
    (let
        (
            (recipe (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
        )
        (asserts! (is-eq (get owner recipe) tx-sender) err-unauthorized)

        (map-set recipes
            { recipe-id: recipe-id }
            (merge recipe { is-active: false })
        )

        (ok true)
    )
)

;; read only functions

;; Get recipe details (only for authorized users)
(define-read-only (get-recipe (recipe-id uint) (caller principal))
    (let
        (
            (recipe (unwrap! (map-get? recipes { recipe-id: recipe-id }) err-not-found))
            (has-access (is-some (map-get? access-tokens { holder: caller, recipe-id: recipe-id })))
            (has-license (is-some (map-get? license-holders { licensee: caller, recipe-id: recipe-id })))
        )
        (asserts! (or has-access has-license) err-unauthorized)
        (ok recipe)
    )
)

;; Check if user has access to a recipe
(define-read-only (has-access (recipe-id uint) (holder principal))
    (let
        (
            (access (map-get? access-tokens { holder: holder, recipe-id: recipe-id }))
        )
        (match access
            token-data
                (match (get expires-at token-data)
                    expiry (ok (<= stacks-block-height expiry))
                    (ok true)
                )
            (ok false)
        )
    )
)

;; Check if user has valid commercial license
(define-read-only (has-license (recipe-id uint) (licensee principal))
    (match (map-get? license-holders { licensee: licensee, recipe-id: recipe-id })
        license-data (ok (get is-active license-data))
        (ok false)
    )
)

;; Get license terms for a recipe
(define-read-only (get-license-terms (recipe-id uint))
    (ok (map-get? commercial-licenses { recipe-id: recipe-id }))
)

;; Get recipe revenue
(define-read-only (get-recipe-revenue (recipe-id uint))
    (ok (map-get? recipe-revenue { recipe-id: recipe-id }))
)

;; Get recipe owner
(define-read-only (get-recipe-owner (recipe-id uint))
    (match (map-get? recipes { recipe-id: recipe-id })
        recipe (ok (get owner recipe))
        err-not-found
    )
)

;; Get current recipe count
(define-read-only (get-recipe-count)
    (ok (var-get recipe-nonce))
)

;; Get access token details
(define-read-only (get-access-token (holder principal) (recipe-id uint))
    (ok (map-get? access-tokens { holder: holder, recipe-id: recipe-id }))
)

;; Get license holder details
(define-read-only (get-license-holder (licensee principal) (recipe-id uint))
    (ok (map-get? license-holders { licensee: licensee, recipe-id: recipe-id }))
)
