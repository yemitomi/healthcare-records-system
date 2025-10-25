;; Records Vault Contract
;; Patient-controlled medical records with secure provider access management

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-access (err u103))
(define-constant err-access-expired (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-emergency-only (err u106))
(define-constant err-invalid-duration (err u107))
(define-constant err-patient-only (err u108))

;; Access level constants
(define-constant access-level-none u0)
(define-constant access-level-read u1)
(define-constant access-level-write u2)
(define-constant access-level-emergency u3)

;; Data Variables
(define-data-var record-nonce uint u0)
(define-data-var access-log-nonce uint u0)
(define-data-var emergency-access-window uint u144) ;; ~24 hours in blocks

;; Data Maps

;; Medical Records
(define-map medical-records
    { record-id: uint }
    {
        patient: principal,
        encrypted-data-hash: (string-ascii 64),
        record-type: (string-ascii 50),
        created-at: uint,
        last-updated: uint,
        is-active: bool,
        encryption-version: uint
    }
)

;; Provider Access Permissions
(define-map provider-access
    { record-id: uint, provider: principal }
    {
        access-level: uint,
        granted-at: uint,
        expires-at: uint,
        granted-by: principal,
        is-active: bool,
        access-reason: (string-ascii 256)
    }
)

;; Emergency Access Designations
(define-map emergency-contacts
    { patient: principal, contact: principal }
    {
        is-active: bool,
        added-at: uint,
        relationship: (string-ascii 50)
    }
)

;; Access Audit Log
(define-map access-logs
    { log-id: uint }
    {
        record-id: uint,
        accessor: principal,
        access-type: (string-ascii 20),
        access-level: uint,
        timestamp: uint,
        was-emergency: bool
    }
)

;; Patient Record Index
(define-map patient-records
    { patient: principal, index: uint }
    { record-id: uint }
)

(define-map patient-record-count
    { patient: principal }
    { count: uint }
)

;; Provider Registration
(define-map registered-providers
    { provider: principal }
    {
        is-registered: bool,
        registered-at: uint,
        provider-type: (string-ascii 50),
        license-hash: (string-ascii 64)
    }
)

;; Emergency Access Tracking
(define-map emergency-access-log
    { record-id: uint, provider: principal, timestamp: uint }
    {
        access-reason: (string-ascii 256),
        was-notified: bool
    }
)

;; Private Functions

(define-private (increment-record-count (patient principal))
    (let
        (
            (current-count (default-to u0 (get count (map-get? patient-record-count { patient: patient }))))
        )
        (map-set patient-record-count
            { patient: patient }
            { count: (+ current-count u1) }
        )
        current-count
    )
)

(define-private (log-access (record-id uint) (accessor principal) (access-type (string-ascii 20)) (level uint) (emergency bool))
    (let
        (
            (log-id (+ (var-get access-log-nonce) u1))
        )
        (map-set access-logs
            { log-id: log-id }
            {
                record-id: record-id,
                accessor: accessor,
                access-type: access-type,
                access-level: level,
                timestamp: stacks-block-height,
                was-emergency: emergency
            }
        )
        (var-set access-log-nonce log-id)
        (ok true)
    )
)

;; Read-Only Functions

(define-read-only (get-record (record-id uint))
    (map-get? medical-records { record-id: record-id })
)

(define-read-only (get-provider-access (record-id uint) (provider principal))
    (map-get? provider-access { record-id: record-id, provider: provider })
)

(define-read-only (get-emergency-contact (patient principal) (contact principal))
    (map-get? emergency-contacts { patient: patient, contact: contact })
)

(define-read-only (get-access-log (log-id uint))
    (map-get? access-logs { log-id: log-id })
)

(define-read-only (get-patient-record-count (patient principal))
    (default-to { count: u0 }
        (map-get? patient-record-count { patient: patient })
    )
)

(define-read-only (get-patient-record-by-index (patient principal) (index uint))
    (map-get? patient-records { patient: patient, index: index })
)

(define-read-only (is-provider-registered (provider principal))
    (default-to false
        (get is-registered (map-get? registered-providers { provider: provider }))
    )
)

(define-read-only (has-valid-access (record-id uint) (provider principal))
    (let
        (
            (access-info (get-provider-access record-id provider))
        )
        (match access-info
            access-data
                (and
                    (get is-active access-data)
                    (> (get expires-at access-data) stacks-block-height)
                )
            false
        )
    )
)

;; Public Functions

;; Register a healthcare provider
(define-public (register-provider (provider-type (string-ascii 50)) (license-hash (string-ascii 64)))
    (begin
        (asserts! (is-none (map-get? registered-providers { provider: tx-sender })) err-already-exists)
        (ok (map-set registered-providers
            { provider: tx-sender }
            {
                is-registered: true,
                registered-at: stacks-block-height,
                provider-type: provider-type,
                license-hash: license-hash
            }
        ))
    )
)

;; Create a new medical record
(define-public (create-record 
    (encrypted-data-hash (string-ascii 64))
    (record-type (string-ascii 50))
    (encryption-version uint)
)
    (let
        (
            (record-id (+ (var-get record-nonce) u1))
            (record-index (increment-record-count tx-sender))
        )
        (map-set medical-records
            { record-id: record-id }
            {
                patient: tx-sender,
                encrypted-data-hash: encrypted-data-hash,
                record-type: record-type,
                created-at: stacks-block-height,
                last-updated: stacks-block-height,
                is-active: true,
                encryption-version: encryption-version
            }
        )
        
        (map-set patient-records
            { patient: tx-sender, index: record-index }
            { record-id: record-id }
        )
        
        (var-set record-nonce record-id)
        (unwrap-panic (log-access record-id tx-sender "create" access-level-write false))
        (ok record-id)
    )
)

;; Update an existing medical record
(define-public (update-record (record-id uint) (new-encrypted-data-hash (string-ascii 64)))
    (let
        (
            (record (unwrap! (get-record record-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get patient record)) err-patient-only)
        (asserts! (get is-active record) err-invalid-access)
        
        (ok (map-set medical-records
            { record-id: record-id }
            (merge record {
                encrypted-data-hash: new-encrypted-data-hash,
                last-updated: stacks-block-height
            })
        ))
    )
)

;; Grant provider access to a record
(define-public (grant-access
    (record-id uint)
    (provider principal)
    (access-level uint)
    (duration uint)
    (reason (string-ascii 256))
)
    (let
        (
            (record (unwrap! (get-record record-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get patient record)) err-patient-only)
        (asserts! (is-provider-registered provider) err-unauthorized)
        (asserts! (> duration u0) err-invalid-duration)
        (asserts! (<= access-level access-level-write) err-invalid-access)
        
        (ok (map-set provider-access
            { record-id: record-id, provider: provider }
            {
                access-level: access-level,
                granted-at: stacks-block-height,
                expires-at: (+ stacks-block-height duration),
                granted-by: tx-sender,
                is-active: true,
                access-reason: reason
            }
        ))
    )
)

;; Revoke provider access
(define-public (revoke-access (record-id uint) (provider principal))
    (let
        (
            (record (unwrap! (get-record record-id) err-not-found))
            (access-info (unwrap! (get-provider-access record-id provider) err-not-found))
        )
        (asserts! (is-eq tx-sender (get patient record)) err-patient-only)
        
        (ok (map-set provider-access
            { record-id: record-id, provider: provider }
            (merge access-info { is-active: false })
        ))
    )
)

;; Access a record (with permission check)
(define-public (access-record (record-id uint))
    (let
        (
            (record (unwrap! (get-record record-id) err-not-found))
            (patient (get patient record))
        )
        (if (is-eq tx-sender patient)
            (begin
                (unwrap-panic (log-access record-id tx-sender "read" access-level-read false))
                (ok record)
            )
            (let
                (
                    (access-info (unwrap! (get-provider-access record-id tx-sender) err-unauthorized))
                )
                (asserts! (get is-active access-info) err-invalid-access)
                (asserts! (> (get expires-at access-info) stacks-block-height) err-access-expired)
                (unwrap-panic (log-access record-id tx-sender "read" (get access-level access-info) false))
                (ok record)
            )
        )
    )
)

;; Add emergency contact
(define-public (add-emergency-contact (contact principal) (relationship (string-ascii 50)))
    (ok (map-set emergency-contacts
        { patient: tx-sender, contact: contact }
        {
            is-active: true,
            added-at: stacks-block-height,
            relationship: relationship
        }
    ))
)

;; Remove emergency contact
(define-public (remove-emergency-contact (contact principal))
    (let
        (
            (emergency-info (unwrap! (get-emergency-contact tx-sender contact) err-not-found))
        )
        (ok (map-set emergency-contacts
            { patient: tx-sender, contact: contact }
            (merge emergency-info { is-active: false })
        ))
    )
)

;; Emergency access (break-glass)
(define-public (emergency-access (record-id uint) (reason (string-ascii 256)))
    (let
        (
            (record (unwrap! (get-record record-id) err-not-found))
        )
        (asserts! (is-provider-registered tx-sender) err-unauthorized)
        
        (map-set emergency-access-log
            { record-id: record-id, provider: tx-sender, timestamp: stacks-block-height }
            {
                access-reason: reason,
                was-notified: false
            }
        )
        
        (unwrap-panic (log-access record-id tx-sender "emergency" access-level-emergency true))
        (ok record)
    )
)

;; Deactivate a record
(define-public (deactivate-record (record-id uint))
    (let
        (
            (record (unwrap! (get-record record-id) err-not-found))
        )
        (asserts! (is-eq tx-sender (get patient record)) err-patient-only)
        
        (ok (map-set medical-records
            { record-id: record-id }
            (merge record { is-active: false })
        ))
    )
)

