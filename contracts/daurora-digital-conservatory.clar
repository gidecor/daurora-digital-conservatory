;; The Daurora Digital Conservatory Protocol
;; Decentralized ecosystem for creative content management with collaborative curation features
;; Built on Clarity for transparent and secure digital asset stewardship

(define-constant PROTOCOL_MASTER tx-sender)

;; Error response definitions for system operations
(define-constant ERR_INVALID_CREDENTIALS (err u305))
(define-constant ERR_INSUFFICIENT_AUTHORITY (err u307))
(define-constant ERR_UNAUTHORIZED_ACCESS (err u306))
(define-constant ERR_ENTRY_EXISTS (err u302))
(define-constant ERR_ENTRY_NOT_FOUND (err u301))
(define-constant ERR_INVALID_FORMAT (err u303))
(define-constant ERR_SIZE_LIMIT_EXCEEDED (err u304))
(define-constant ERR_OPERATION_FORBIDDEN (err u308))

;; Global sequence trackers for unique identifiers
(define-data-var master-content-sequence uint u0)
(define-data-var thematic-exhibition-sequence uint u0)

;; Primary content registry with comprehensive metadata
(define-map content-registry
    {content-hash: uint}
    {
        content-label: (string-ascii 64),
        originator-name: (string-ascii 32),
        steward: principal,
        playback-duration: uint,
        genesis-timestamp: uint,
        category-tag: (string-ascii 32),
        descriptor-tags: (list 8 (string-ascii 24))
    }
)

;; User authorization matrix for content access control
(define-map stewardship-permissions
    {content-hash: uint, authorized-user: principal}
    {permission-granted: bool}
)

;; Curation workspace asset organization
(define-map workspace-inventory
    {workspace-owner: principal, workspace-sequence: uint, content-hash: uint}
    {
        timestamp-added: uint,
        arrangement-index: uint
    }
)

;; Permission delegation audit trail
(define-map delegation-records
    {content-hash: uint, permission-grantor: principal, permission-recipient: principal}
    {
        authorization-timestamp: uint,
        revocation-timestamp: uint,
        delegation-status: bool
    }
)

;; Community feedback and evaluation system
(define-map community-evaluations
    {content-hash: uint, evaluator: principal}
    {
        quality-score: uint,
        feedback-text: (optional (string-ascii 256)),
        evaluation-timestamp: uint,
        initial-evaluation-timestamp: uint
    }
)

;; Aggregated evaluation statistics
(define-map evaluation-statistics
    {content-hash: uint}
    {
        evaluation-count: uint,
        recent-evaluation-timestamp: uint
    }
)

;; Personal workspace management
(define-map workspace-registry
    {workspace-owner: principal, workspace-sequence: uint}
    {
        workspace-title: (string-ascii 64),
        workspace-summary: (string-ascii 128),
        establishment-timestamp: uint,
        modification-timestamp: uint,
        inventory-size: uint,
        visibility-public: bool
    }
)

;; User workspace counters
(define-map workspace-sequences
    {workspace-owner: principal}
    {current-sequence: uint}
)

;; Thematic exhibition registry
(define-map exhibition-catalog
    {exhibition-hash: uint}
    {
        exhibition-title: (string-ascii 64),
        exhibition-description: (string-ascii 256),
        exhibition-curator: principal,
        thematic-focus: (string-ascii 32),
        creation-timestamp: uint,
        revision-timestamp: uint,
        featured-content-count: uint,
        community-participation: bool
    }
)

;; Exhibition membership tracking
(define-map exhibition-members
    {exhibition-hash: uint, member: principal}
    {
        membership-active: bool,
        enrollment-timestamp: uint,
        curator-privileges: bool
    }
)

;; Content featured in exhibitions
(define-map exhibition-content
    {exhibition-hash: uint, content-hash: uint}
    {
        content-contributor: principal,
        featured-timestamp: uint
    }
)

;; Verification utilities for data integrity

(define-private (verify-content-exists (content-hash uint))
    (is-some (map-get? content-registry {content-hash: content-hash}))
)

(define-private (confirm-content-stewardship (content-hash uint) (user principal))
    (match (map-get? content-registry {content-hash: content-hash})
        content-info (is-eq (get steward content-info) user)
        false
    )
)

(define-private (extract-content-duration (content-hash uint))
    (default-to u0 
        (get playback-duration 
            (map-get? content-registry {content-hash: content-hash})
        )
    )
)

(define-private (validate-descriptor-format (descriptor (string-ascii 24)))
    (and 
        (> (len descriptor) u0)
        (< (len descriptor) u25)
    )
)

(define-private (validate-all-descriptors (descriptors (list 8 (string-ascii 24))))
    (and
        (> (len descriptors) u0)
        (<= (len descriptors) u8)
        (is-eq (len (filter validate-descriptor-format descriptors)) (len descriptors))
    )
)

(define-private (retrieve-workspace-sequence (workspace-owner principal))
    (get current-sequence (default-to {current-sequence: u0} 
        (map-get? workspace-sequences {workspace-owner: workspace-owner})))
)

(define-private (format-content-reference (content-hash uint))
    {content-hash: content-hash}
)

(define-private (include-content-in-exhibition (content-data {content-hash: uint}))
    (let
        ((content-hash (get content-hash content-data)))
        (and 
            (verify-content-exists content-hash)
            (map-insert exhibition-content
                {exhibition-hash: (var-get thematic-exhibition-sequence), content-hash: content-hash}
                {
                    content-contributor: tx-sender,
                    featured-timestamp: block-height
                }
            )
        )
    )
)

;; Core protocol functions for content and workspace management

(define-public (register-creative-content 
        (content-label (string-ascii 64))
        (originator-name (string-ascii 32))
        (playback-duration uint)
        (category-tag (string-ascii 32))
        (descriptor-tags (list 8 (string-ascii 24)))
    )
    (let
        ((new-content-hash (+ (var-get master-content-sequence) u1)))

        (asserts! (and (> (len content-label) u0) (< (len content-label) u65)) ERR_INVALID_FORMAT)
        (asserts! (and (> (len originator-name) u0) (< (len originator-name) u33)) ERR_INVALID_FORMAT)
        (asserts! (and (> playback-duration u0) (< playback-duration u10000)) ERR_SIZE_LIMIT_EXCEEDED)
        (asserts! (and (> (len category-tag) u0) (< (len category-tag) u33)) ERR_INVALID_FORMAT)
        (asserts! (validate-all-descriptors descriptor-tags) ERR_INVALID_FORMAT)

        (map-insert content-registry
            {content-hash: new-content-hash}
            {
                content-label: content-label,
                originator-name: originator-name,
                steward: tx-sender,
                playback-duration: playback-duration,
                genesis-timestamp: block-height,
                category-tag: category-tag,
                descriptor-tags: descriptor-tags
            }
        )

        (map-insert stewardship-permissions
            {content-hash: new-content-hash, authorized-user: tx-sender}
            {permission-granted: true}
        )

        (var-set master-content-sequence new-content-hash)
        (ok new-content-hash)
    )
)

(define-public (delegate-content-stewardship (content-hash uint) (successor principal))
    (let
        ((content-info (unwrap! (map-get? content-registry {content-hash: content-hash}) ERR_ENTRY_NOT_FOUND)))

        (asserts! (verify-content-exists content-hash) ERR_ENTRY_NOT_FOUND)
        (asserts! (is-eq (get steward content-info) tx-sender) ERR_INVALID_CREDENTIALS)

        (map-set content-registry
            {content-hash: content-hash}
            (merge content-info {steward: successor})
        )
        (ok true)
    )
)

(define-public (revise-content-metadata 
        (content-hash uint) 
        (updated-label (string-ascii 64)) 
        (updated-duration uint) 
        (updated-category (string-ascii 32)) 
        (updated-descriptors (list 8 (string-ascii 24)))
    )
    (let
        ((content-info (unwrap! (map-get? content-registry {content-hash: content-hash}) ERR_ENTRY_NOT_FOUND)))

        (asserts! (verify-content-exists content-hash) ERR_ENTRY_NOT_FOUND)
        (asserts! (is-eq (get steward content-info) tx-sender) ERR_INVALID_CREDENTIALS)
        (asserts! (and (> (len updated-label) u0) (< (len updated-label) u65)) ERR_INVALID_FORMAT)
        (asserts! (and (> updated-duration u0) (< updated-duration u10000)) ERR_SIZE_LIMIT_EXCEEDED)
        (asserts! (and (> (len updated-category) u0) (< (len updated-category) u33)) ERR_INVALID_FORMAT)
        (asserts! (validate-all-descriptors updated-descriptors) ERR_INVALID_FORMAT)

        (map-set content-registry
            {content-hash: content-hash}
            (merge content-info {
                content-label: updated-label,
                playback-duration: updated-duration,
                category-tag: updated-category,
                descriptor-tags: updated-descriptors
            })
        )
        (ok true)
    )
)

(define-public (establish-creative-workspace 
        (workspace-title (string-ascii 64))
        (workspace-summary (string-ascii 128))
        (visibility-public bool)
    )
    (let
        ((current-seq (retrieve-workspace-sequence tx-sender))
         (new-sequence (+ current-seq u1)))

        (asserts! (and (> (len workspace-title) u0) (< (len workspace-title) u65)) ERR_INVALID_FORMAT)
        (asserts! (and (> (len workspace-summary) u0) (< (len workspace-summary) u129)) ERR_INVALID_FORMAT)

        (map-set workspace-sequences
            {workspace-owner: tx-sender}
            {current-sequence: new-sequence}
        )
        (ok new-sequence)
    )
)

(define-public (curate-workspace-content 
        (workspace-sequence uint)
        (content-hash uint)
    )
    (let
        ((workspace-info (unwrap! (map-get? workspace-registry {workspace-owner: tx-sender, workspace-sequence: workspace-sequence}) ERR_ENTRY_NOT_FOUND))
         (content-info (unwrap! (map-get? content-registry {content-hash: content-hash}) ERR_ENTRY_NOT_FOUND))
         (user-authorization (default-to {permission-granted: false} (map-get? stewardship-permissions {content-hash: content-hash, authorized-user: tx-sender}))))

        (asserts! (verify-content-exists content-hash) ERR_ENTRY_NOT_FOUND)
        (asserts! (or 
                    (is-eq (get steward content-info) tx-sender)
                    (get permission-granted user-authorization)
                  ) 
                ERR_UNAUTHORIZED_ACCESS)

        (asserts! (is-none (map-get? workspace-inventory {workspace-owner: tx-sender, workspace-sequence: workspace-sequence, content-hash: content-hash})) 
                 ERR_ENTRY_EXISTS)
        (ok true)
    )
)

(define-public (authorize-content-access 
        (content-hash uint)
        (recipient principal)
    )
    (let
        ((content-info (unwrap! (map-get? content-registry {content-hash: content-hash}) ERR_ENTRY_NOT_FOUND)))

        (asserts! (verify-content-exists content-hash) ERR_ENTRY_NOT_FOUND)
        (asserts! (is-eq (get steward content-info) tx-sender) ERR_INVALID_CREDENTIALS)
        (asserts! (not (is-eq tx-sender recipient)) ERR_INVALID_FORMAT)

        (asserts! (is-none (map-get? stewardship-permissions {content-hash: content-hash, authorized-user: recipient})) 
                 ERR_ENTRY_EXISTS)

        (map-insert stewardship-permissions
            {content-hash: content-hash, authorized-user: recipient}
            {permission-granted: true}
        )

        (map-insert delegation-records
            {content-hash: content-hash, permission-grantor: tx-sender, permission-recipient: recipient}
            {
                authorization-timestamp: block-height,
                revocation-timestamp: u0,
                delegation-status: true
            }
        )

        (ok true)
    )
)

(define-public (withdraw-content-access 
        (content-hash uint)
        (recipient principal)
    )
    (let
        ((content-info (unwrap! (map-get? content-registry {content-hash: content-hash}) ERR_ENTRY_NOT_FOUND))
         (delegation-record (unwrap! (map-get? delegation-records {content-hash: content-hash, permission-grantor: tx-sender, permission-recipient: recipient}) ERR_ENTRY_NOT_FOUND)))

        (asserts! (verify-content-exists content-hash) ERR_ENTRY_NOT_FOUND)
        (asserts! (is-eq (get steward content-info) tx-sender) ERR_INVALID_CREDENTIALS)
        (asserts! (get delegation-status delegation-record) ERR_UNAUTHORIZED_ACCESS)
        (ok true)
    )
)

(define-public (contribute-content-evaluation 
        (content-hash uint)
        (quality-score uint)
        (feedback-text (optional (string-ascii 256)))
    )
    (let
        ((content-info (unwrap! (map-get? content-registry {content-hash: content-hash}) ERR_ENTRY_NOT_FOUND))
         (user-authorization (default-to {permission-granted: false} (map-get? stewardship-permissions {content-hash: content-hash, authorized-user: tx-sender})))
         (prior-evaluation (map-get? community-evaluations {content-hash: content-hash, evaluator: tx-sender})))

        (asserts! (verify-content-exists content-hash) ERR_ENTRY_NOT_FOUND)
        (asserts! (or 
                    (is-eq (get steward content-info) tx-sender)
                    (get permission-granted user-authorization)
                  ) 
                ERR_UNAUTHORIZED_ACCESS)
        (asserts! (and (>= quality-score u1) (<= quality-score u5)) ERR_INVALID_FORMAT)

        (if (is-some feedback-text)
            (asserts! (and 
                        (> (len (default-to "" feedback-text)) u0) 
                        (< (len (default-to "" feedback-text)) u257)
                      ) 
                    ERR_INVALID_FORMAT)
            true
        )

        (if (is-some prior-evaluation)
            (map-set community-evaluations
                {content-hash: content-hash, evaluator: tx-sender}
                {
                    quality-score: quality-score,
                    feedback-text: feedback-text,
                    evaluation-timestamp: block-height,
                    initial-evaluation-timestamp: (get initial-evaluation-timestamp (unwrap! prior-evaluation ERR_ENTRY_NOT_FOUND))
                }
            )
            (map-insert community-evaluations
                {content-hash: content-hash, evaluator: tx-sender}
                {
                    quality-score: quality-score,
                    feedback-text: feedback-text,
                    evaluation-timestamp: block-height,
                    initial-evaluation-timestamp: block-height
                }
            )
        )

        (match (map-get? evaluation-statistics {content-hash: content-hash})
            existing-stats (map-set evaluation-statistics
                {content-hash: content-hash}
                (merge existing-stats {
                    evaluation-count: (if (is-some prior-evaluation) 
                                      (get evaluation-count existing-stats) 
                                      (+ (get evaluation-count existing-stats) u1)),
                    recent-evaluation-timestamp: block-height
                })
            )
            (map-insert evaluation-statistics
                {content-hash: content-hash}
                {
                    evaluation-count: u1,
                    recent-evaluation-timestamp: block-height
                }
            )
        )

        (ok true)
    )
)


