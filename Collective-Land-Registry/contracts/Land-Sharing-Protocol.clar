;; Decentralized Community Land Trust Smart Contract
;; This contract manages shared ownership of community land through a tokenized system
;; where community members can own shares, participate in governance, and manage land usage

;; Error constants - using ERR prefix with ALL-UPPERCASE and hyphens format
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INSUFFICIENT-SHARES (err u101))
(define-constant ERR-LAND-NOT-FOUND (err u102))
(define-constant ERR-LAND-ALREADY-EXISTS (err u103))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u104))
(define-constant ERR-PROPOSAL-EXPIRED (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-INVALID-AMOUNT (err u107))
(define-constant ERR-TRANSFER-FAILED (err u108))
(define-constant ERR-MINIMUM-SHARES-REQUIRED (err u109))
(define-constant ERR-LAND-OCCUPIED (err u110))
(define-constant ERR-INVALID-DURATION (err u111))
(define-constant ERR-INVALID-INPUT (err u112))

;; Contract constants defining system parameters
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MINIMUM-SHARES u100) ;; Minimum shares required for governance participation
(define-constant PROPOSAL-DURATION u144) ;; Proposal voting period in blocks (~24 hours)
(define-constant TOTAL-LAND-SHARES u1000000) ;; Total shares representing all land ownership

;; Data variables tracking contract state
(define-data-var total-shares-issued uint u0) ;; Total shares currently issued to members
(define-data-var next-land-id uint u1) ;; Counter for assigning unique land parcel IDs
(define-data-var next-proposal-id uint u1) ;; Counter for assigning unique proposal IDs
(define-data-var governance-enabled bool true) ;; Toggle for enabling/disabling governance system

;; Maps for storing land parcel information
;; Each land parcel has metadata and occupancy status
(define-map land-parcels
    uint ;; land-id
    {
        location: (string-ascii 100), ;; Description of land location
        size: uint, ;; Size of land parcel in square meters
        land-type: (string-ascii 50), ;; Type of land (residential, agricultural, etc.)
        occupied: bool, ;; Whether land is currently occupied
        occupant: (optional principal), ;; Who is currently using the land
        occupation-end: (optional uint) ;; Block height when occupation ends
    }
)

;; Maps for tracking individual member ownership
;; Members own shares which represent fractional ownership of the entire land trust
(define-map member-shares principal uint) ;; How many shares each member owns
(define-map member-voting-power principal uint) ;; Voting power based on share ownership

;; Maps for governance proposal system
;; Proposals allow community members to vote on land trust decisions
(define-map proposals
    uint ;; proposal-id
    {
        title: (string-ascii 100), ;; Short title describing the proposal
        description: (string-ascii 500), ;; Detailed description of what's being proposed
        proposer: principal, ;; Who submitted the proposal
        votes-for: uint, ;; Total voting power supporting the proposal
        votes-against: uint, ;; Total voting power opposing the proposal
        created-at: uint, ;; Block height when proposal was created
        expires-at: uint, ;; Block height when voting ends
        executed: bool ;; Whether the proposal has been executed
    }
)

;; Track which members have voted on which proposals to prevent double-voting
(define-map proposal-votes {proposal-id: uint, voter: principal} bool)

;; Maps for land usage requests and permissions
;; Members can request to use specific land parcels for defined periods
(define-map land-usage-requests
    {land-id: uint, requester: principal}
    {
        requested-at: uint, ;; When the request was made
        duration: uint, ;; Requested usage duration in blocks
        purpose: (string-ascii 200), ;; Intended use of the land
        approved: bool ;; Whether request has been approved
    }
)

;; Helper function to validate string input
(define-private (is-valid-string (str (string-ascii 500)))
    (and (> (len str) u0) (<= (len str) u500))
)

;; Helper function to validate location string
(define-private (is-valid-location (location (string-ascii 100)))
    (and (> (len location) u0) (<= (len location) u100))
)

;; Helper function to validate land type string
(define-private (is-valid-land-type (land-type (string-ascii 50)))
    (and (> (len land-type) u0) (<= (len land-type) u50))
)

;; Helper function to validate purpose string
(define-private (is-valid-purpose (purpose (string-ascii 200)))
    (and (> (len purpose) u0) (<= (len purpose) u200))
)

;; Helper function to validate title string
(define-private (is-valid-title (title (string-ascii 100)))
    (and (> (len title) u0) (<= (len title) u100))
)

;; Helper function to validate description string
(define-private (is-valid-description (description (string-ascii 500)))
    (and (> (len description) u0) (<= (len description) u500))
)

;; Helper function to validate principal (basic check)
(define-private (is-valid-principal (user principal))
    (not (is-eq user 'SP000000000000000000002Q6VF78))
)

;; Public function to purchase shares in the land trust
;; Members buy shares to gain ownership stake and governance rights
(define-public (purchase-shares (amount uint))
    (let (
        (current-shares (default-to u0 (map-get? member-shares tx-sender)))
        (new-total (+ (var-get total-shares-issued) amount))
    )
        ;; Validate that purchase amount is positive and doesn't exceed total available
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= new-total TOTAL-LAND-SHARES) ERR-INSUFFICIENT-SHARES)
        
        ;; Update member's share balance
        (map-set member-shares tx-sender (+ current-shares amount))
        
        ;; Update total shares issued
        (var-set total-shares-issued new-total)
        
        ;; Update voting power (currently 1:1 with shares, could be modified)
        (map-set member-voting-power tx-sender (+ current-shares amount))
        
        (ok amount)
    )
)

;; Public function to transfer shares between members
;; Allows members to sell or gift their ownership stake to others
(define-public (transfer-shares (recipient principal) (amount uint))
    (let (
        (sender-shares (default-to u0 (map-get? member-shares tx-sender)))
        (recipient-shares (default-to u0 (map-get? member-shares recipient)))
    )
        ;; Validate input parameters
        (asserts! (is-valid-principal recipient) ERR-INVALID-INPUT)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (not (is-eq tx-sender recipient)) ERR-INVALID-INPUT)
        
        ;; Validate sender has sufficient shares to transfer
        (asserts! (>= sender-shares amount) ERR-INSUFFICIENT-SHARES)
        
        ;; Update sender's balance
        (map-set member-shares tx-sender (- sender-shares amount))
        (map-set member-voting-power tx-sender (- sender-shares amount))
        
        ;; Update recipient's balance
        (map-set member-shares recipient (+ recipient-shares amount))
        (map-set member-voting-power recipient (+ recipient-shares amount))
        
        (ok true)
    )
)

;; Administrative function to register new land parcels
;; Only contract owner can add new land to the trust
(define-public (register-land (location (string-ascii 100)) (size uint) (land-type (string-ascii 50)))
    (let (
        (land-id (var-get next-land-id))
    )
        ;; Only contract owner can register new land
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate input parameters
        (asserts! (is-valid-location location) ERR-INVALID-INPUT)
        (asserts! (is-valid-land-type land-type) ERR-INVALID-INPUT)
        (asserts! (> size u0) ERR-INVALID-AMOUNT)
        
        ;; Create new land parcel record
        (map-set land-parcels land-id {
            location: location,
            size: size,
            land-type: land-type,
            occupied: false,
            occupant: none,
            occupation-end: none
        })
        
        ;; Increment land ID counter for next registration
        (var-set next-land-id (+ land-id u1))
        
        (ok land-id)
    )
)

;; Public function for members to request usage of specific land parcels
;; Members must own minimum shares to request land usage
(define-public (request-land-usage (land-id uint) (duration uint) (purpose (string-ascii 200)))
    (let (
        (member-shares-balance (default-to u0 (map-get? member-shares tx-sender)))
        (land-info (unwrap! (map-get? land-parcels land-id) ERR-LAND-NOT-FOUND))
    )
        ;; Validate input parameters
        (asserts! (> land-id u0) ERR-INVALID-INPUT)
        (asserts! (is-valid-purpose purpose) ERR-INVALID-INPUT)
        (asserts! (> duration u0) ERR-INVALID-DURATION)
        
        ;; Validate requester meets minimum share requirement
        (asserts! (>= member-shares-balance MINIMUM-SHARES) ERR-MINIMUM-SHARES-REQUIRED)
        
        ;; Validate land exists and is not currently occupied
        (asserts! (not (get occupied land-info)) ERR-LAND-OCCUPIED)
        
        ;; Create land usage request
        (map-set land-usage-requests {land-id: land-id, requester: tx-sender} {
            requested-at: block-height,
            duration: duration,
            purpose: purpose,
            approved: false
        })
        
        (ok true)
    )
)

;; Administrative function to approve land usage requests
;; Contract owner reviews and approves land usage applications
(define-public (approve-land-usage (land-id uint) (requester principal))
    (let (
        (request-info (unwrap! (map-get? land-usage-requests {land-id: land-id, requester: requester}) ERR-PROPOSAL-NOT-FOUND))
        (land-info (unwrap! (map-get? land-parcels land-id) ERR-LAND-NOT-FOUND))
        (occupation-end (+ block-height (get duration request-info)))
    )
        ;; Only contract owner can approve requests
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Validate input parameters
        (asserts! (is-valid-principal requester) ERR-INVALID-INPUT)
        (asserts! (> land-id u0) ERR-INVALID-INPUT)
        
        ;; Validate land is still available
        (asserts! (not (get occupied land-info)) ERR-LAND-OCCUPIED)
        
        ;; Update land parcel to mark as occupied
        (map-set land-parcels land-id (merge land-info {
            occupied: true,
            occupant: (some requester),
            occupation-end: (some occupation-end)
        }))
        
        ;; Mark request as approved
        (map-set land-usage-requests {land-id: land-id, requester: requester}
            (merge request-info {approved: true}))
        
        (ok true)
    )
)

;; Public function to release land when usage period ends
;; Allows land to become available for new usage requests
(define-public (release-land (land-id uint))
    (let (
        (land-info (unwrap! (map-get? land-parcels land-id) ERR-LAND-NOT-FOUND))
        (occupant (unwrap! (get occupant land-info) ERR-UNAUTHORIZED-ACCESS))
        (occupation-end (unwrap! (get occupation-end land-info) ERR-UNAUTHORIZED-ACCESS))
    )
        ;; Validate input parameters
        (asserts! (> land-id u0) ERR-INVALID-INPUT)
        
        ;; Only current occupant or contract owner can release land
        (asserts! (or (is-eq tx-sender occupant) (is-eq tx-sender CONTRACT-OWNER)) ERR-UNAUTHORIZED-ACCESS)
        
        ;; Check if occupation period has ended (optional, allows early release)
        ;; (asserts! (>= block-height occupation-end) ERR-INVALID-DURATION)
        
        ;; Update land parcel to mark as available
        (map-set land-parcels land-id (merge land-info {
            occupied: false,
            occupant: none,
            occupation-end: none
        }))
        
        (ok true)
    )
)

;; Public function to create governance proposals
;; Members with minimum shares can propose changes to land trust management
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)))
    (let (
        (proposal-id (var-get next-proposal-id))
        (member-shares-balance (default-to u0 (map-get? member-shares tx-sender)))
    )
        ;; Validate governance is enabled and member meets minimum requirement
        (asserts! (var-get governance-enabled) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (>= member-shares-balance MINIMUM-SHARES) ERR-MINIMUM-SHARES-REQUIRED)
        
        ;; Validate input parameters
        (asserts! (is-valid-title title) ERR-INVALID-INPUT)
        (asserts! (is-valid-description description) ERR-INVALID-INPUT)
        
        ;; Create new proposal
        (map-set proposals proposal-id {
            title: title,
            description: description,
            proposer: tx-sender,
            votes-for: u0,
            votes-against: u0,
            created-at: block-height,
            expires-at: (+ block-height PROPOSAL-DURATION),
            executed: false
        })
        
        ;; Increment proposal ID counter
        (var-set next-proposal-id (+ proposal-id u1))
        
        (ok proposal-id)
    )
)

;; Public function to vote on governance proposals
;; Members vote using their share-based voting power
(define-public (vote-on-proposal (proposal-id uint) (vote-for bool))
    (let (
        (proposal-info (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
        (voter-power (default-to u0 (map-get? member-voting-power tx-sender)))
        (vote-key {proposal-id: proposal-id, voter: tx-sender})
    )
        ;; Validate input parameters
        (asserts! (> proposal-id u0) ERR-INVALID-INPUT)
        
        ;; Validate voter hasn't already voted and has voting power
        (asserts! (is-none (map-get? proposal-votes vote-key)) ERR-ALREADY-VOTED)
        (asserts! (>= voter-power MINIMUM-SHARES) ERR-MINIMUM-SHARES-REQUIRED)
        
        ;; Validate proposal is still active
        (asserts! (< block-height (get expires-at proposal-info)) ERR-PROPOSAL-EXPIRED)
        
        ;; Record the vote
        (map-set proposal-votes vote-key true)
        
        ;; Update vote tallies based on vote direction
        (if vote-for
            (map-set proposals proposal-id (merge proposal-info {
                votes-for: (+ (get votes-for proposal-info) voter-power)
            }))
            (map-set proposals proposal-id (merge proposal-info {
                votes-against: (+ (get votes-against proposal-info) voter-power)
            }))
        )
        
        (ok true)
    )
)

;; Read-only function to get member's share balance
;; Returns how many shares a specific member owns
(define-read-only (get-member-shares (member principal))
    (default-to u0 (map-get? member-shares member))
)

;; Read-only function to get member's voting power
;; Returns voting power (typically equal to shares) for governance
(define-read-only (get-member-voting-power (member principal))
    (default-to u0 (map-get? member-voting-power member))
)

;; Read-only function to get land parcel information
;; Returns all details about a specific land parcel
(define-read-only (get-land-info (land-id uint))
    (map-get? land-parcels land-id)
)

;; Read-only function to get proposal information
;; Returns all details about a specific governance proposal
(define-read-only (get-proposal-info (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Read-only function to check if member has voted on a proposal
;; Prevents double-voting by checking vote history
(define-read-only (has-voted (proposal-id uint) (voter principal))
    (is-some (map-get? proposal-votes {proposal-id: proposal-id, voter: voter}))
)

;; Read-only function to get land usage request information
;; Returns details about a specific land usage request
(define-read-only (get-land-usage-request (land-id uint) (requester principal))
    (map-get? land-usage-requests {land-id: land-id, requester: requester})
)

;; Read-only function to get total shares issued in the system
;; Returns how many shares are currently owned by all members
(define-read-only (get-total-shares-issued)
    (var-get total-shares-issued)
)

;; Read-only function to get available shares for purchase
;; Returns how many shares are still available for new members
(define-read-only (get-available-shares)
    (- TOTAL-LAND-SHARES (var-get total-shares-issued))
)

;; Read-only function to check if land is currently available for use
;; Returns true if land exists and is not occupied
(define-read-only (is-land-available (land-id uint))
    (match (map-get? land-parcels land-id)
        land-info (not (get occupied land-info))
        false
    )
)

;; Administrative function to toggle governance system
;; Allows contract owner to enable/disable proposal creation and voting
(define-public (toggle-governance)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED-ACCESS)
        (var-set governance-enabled (not (var-get governance-enabled)))
        (ok (var-get governance-enabled))
    )
)