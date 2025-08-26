;; Digital Identity Vault - A secure blockchain-based identity management system
;; Store and manage digital identities with encrypted data storage

;; Define the contract owner
(define-constant contract-owner tx-sender)

;; Error constants
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-identity-exists (err u102))
(define-constant err-identity-not-found (err u103))
(define-constant err-invalid-data (err u104))

;; Data structure for storing identity information
(define-map identities 
  principal 
  {
    identity-hash: (buff 32),
    metadata: (string-ascii 256),
    created-at: uint,
    last-updated: uint,
    is-verified: bool
  })

;; Map to track verification status by authorized verifiers
(define-map authorized-verifiers principal bool)

;; Contract initialization - set owner as first verifier
(map-set authorized-verifiers contract-owner true)

;; Function 1: Store Digital Identity
;; Allows users to store their encrypted identity data on the blockchain
(define-public (store-identity (identity-hash (buff 32)) (metadata (string-ascii 256)))
  (let 
    (
      (existing-identity (map-get? identities tx-sender))
    )
    (begin
      ;; Validate input data
      (asserts! (> (len identity-hash) u0) err-invalid-data)
      (asserts! (> (len metadata) u0) err-invalid-data)
      
      ;; Check if identity already exists (optional - can be updated)
      (match existing-identity
        identity-data 
          ;; Update existing identity
          (begin
            (map-set identities tx-sender
              {
                identity-hash: identity-hash,
                metadata: metadata,
                created-at: (get created-at identity-data),
                last-updated: stacks-block-height,
                is-verified: (get is-verified identity-data)
              })
            (print {action: "identity-updated", user: tx-sender, block: stacks-block-height})
            (ok "Identity updated successfully"))
        ;; Create new identity
        (begin
          (map-set identities tx-sender
            {
              identity-hash: identity-hash,
              metadata: metadata,
              created-at: stacks-block-height,
              last-updated: stacks-block-height,
              is-verified: false
            })
          (print {action: "identity-created", user: tx-sender, block: stacks-block-height})
          (ok "Identity stored successfully")))
    )
  )
)

;; Function 2: Verify Identity
;; Allows authorized verifiers to verify user identities
(define-public (verify-identity (user-principal principal))
  (let 
    (
      (identity-data (map-get? identities user-principal))
      (is-verifier (default-to false (map-get? authorized-verifiers tx-sender)))
    )
    (begin
      ;; Check if caller is authorized verifier
      (asserts! is-verifier err-not-authorized)
      
      ;; Check if identity exists
      (asserts! (is-some identity-data) err-identity-not-found)
      
      ;; Update verification status
      (match identity-data
        existing-data
          (begin
            (map-set identities user-principal
              (merge existing-data {is-verified: true, last-updated: stacks-block-height}))
            (print {action: "identity-verified", user: user-principal, verifier: tx-sender, block: stacks-block-height})
            (ok "Identity verified successfully"))
        err-identity-not-found)
    )
  )
)

;; Read-only function: Get Identity Information
(define-read-only (get-identity (user-principal principal))
  (match (map-get? identities user-principal)
    identity-data (ok identity-data)
    (err err-identity-not-found)))

;; Read-only function: Check if user has verified identity
(define-read-only (is-identity-verified (user-principal principal))
  (match (map-get? identities user-principal)
    identity-data (ok (get is-verified identity-data))
    (ok false)))

;; Owner-only function: Add authorized verifier
(define-public (add-verifier (verifier-principal principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set authorized-verifiers verifier-principal true)
    (print {action: "verifier-added", verifier: verifier-principal, by: tx-sender})
    (ok "Verifier added successfully")))

;; Owner-only function: Remove authorized verifier  
(define-public (remove-verifier (verifier-principal principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-delete authorized-verifiers verifier-principal)
    (print {action: "verifier-removed", verifier: verifier-principal, by: tx-sender})
    (ok "Verifier removed successfully")))

;; Read-only function: Check if principal is authorized verifier
(define-read-only (is-authorized-verifier (verifier-principal principal))
  (ok (default-to false (map-get? authorized-verifiers verifier-principal))))