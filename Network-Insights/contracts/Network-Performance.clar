;; Decentralized Telecom Infrastructure Analytics Platform Contract
;; This smart contract provides a comprehensive decentralized system for managing
;; telecommunications network infrastructure. It enables transparent tracking of
;; network nodes, performance metrics, service quality assessments, customer billing,
;; and aggregated network analytics. The platform supports multiple stakeholders
;; including network operators, service providers, and authorized data reporters
;; while maintaining data integrity and access control through blockchain technology.

;; Contract owner is set at deployment and has administrative privileges
(define-constant contract-owner tx-sender)

;; Error codes for various failure scenarios
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-INVALID-INPUT-DATA (err u101))
(define-constant ERR-RESOURCE-NOT-FOUND (err u102))
(define-constant ERR-RESOURCE-ALREADY-EXISTS (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))

;; Validation boundaries for input data
(define-constant max-string-length u256)
(define-constant max-uint-value u340282366920938463463374607431768211455)
(define-constant min-positive-value u1)

;; Node operational status constants
(define-constant status-active "active")
(define-constant status-pending "pending")
(define-constant status-inactive "inactive")
(define-constant status-maintenance "maint")
(define-constant status-error "error")

;; Infrastructure node type classifications
(define-constant node-type-base-station "base-stat")
(define-constant node-type-cell-tower "cell-tower")
(define-constant node-type-access-point "access-pt")
(define-constant node-type-relay "relay")
(define-constant node-type-gateway "gateway")
(define-constant node-type-other "other")

;; Global contract state tracking
(define-data-var is-system-operational bool true)
(define-data-var total-nodes-registered uint u0)
(define-data-var total-metrics-submitted uint u0)

;; Registry of all network infrastructure nodes with their operational details
(define-map network-nodes
  { node-id: (string-ascii 64) }
  {
    operator: principal,
    location: (string-ascii 100),
    node-type: (string-ascii 20),
    status: (string-ascii 10),
    registered-at: uint,
    updated-at: uint
  }
)

;; Performance metrics collected from network nodes including signal quality and throughput
(define-map performance-metrics
  { metric-id: uint }
  {
    node-id: (string-ascii 64),
    timestamp: uint,
    signal-strength: uint,
    throughput: uint,
    latency: uint,
    packet-loss: uint,
    uptime: uint,
    reporter: principal
  }
)

;; Quality of service assessments for telecommunications services
(define-map quality-assessments
  { assessment-id: uint }
  {
    node-id: (string-ascii 64),
    service-type: (string-ascii 30),
    availability: uint,
    reliability: uint,
    response-time: uint,
    satisfaction: uint,
    assessed-at: uint,
    assessor: principal
  }
)

;; Billing records tracking customer usage and charges
(define-map billing-records
  { transaction-id: uint }
  {
    customer: principal,
    node-id: (string-ascii 64),
    period: uint,
    data-usage: uint,
    voice-minutes: uint,
    total-cost: uint,
    payment-status: (string-ascii 10),
    created-at: uint
  }
)

;; Aggregated network-wide analytics for reporting periods
(define-map analytics-summaries
  { period-id: uint }
  {
    total-traffic: uint,
    avg-latency: uint,
    utilization: uint,
    revenue: uint,
    subscribers: uint,
    incidents: uint,
    updated-at: uint
  }
)

;; Access control list for authorized data reporters
(define-map authorized-reporters principal bool)

;; Validates that string length is within acceptable bounds
(define-private (is-valid-string-length (str-length uint) (max-length uint))
  (and (> str-length u0) (<= str-length max-length))
)

;; Ensures percentage values are within 0-100 range
(define-private (is-valid-percentage (value uint))
  (and (>= value u0) (<= value u100))
)

;; Validates numeric values fall within specified min and max bounds
(define-private (is-valid-numeric-range (value uint) (min-val uint) (max-val uint))
  (and (>= value min-val) (<= value max-val))
)

;; Checks if provided infrastructure type matches allowed types
(define-private (is-valid-node-type (node-type (string-ascii 20)))
  (or 
    (is-eq node-type "base-station")
    (is-eq node-type "cell-tower")
    (is-eq node-type "access-point")
    (is-eq node-type "relay")
    (is-eq node-type "gateway")
    (is-eq node-type "other")
  )
)

;; Validates operational status against allowed status values
(define-private (is-valid-status (status (string-ascii 10)))
  (or 
    (is-eq status "active")
    (is-eq status "inactive")
    (is-eq status "maintenance")
    (is-eq status "error")
  )
)

;; Converts user-friendly infrastructure type to internal abbreviated format
(define-private (normalize-node-type (raw-type (string-ascii 20)))
  (if (is-eq raw-type "base-station") node-type-base-station
    (if (is-eq raw-type "cell-tower") node-type-cell-tower
      (if (is-eq raw-type "access-point") node-type-access-point
        (if (is-eq raw-type "relay") node-type-relay
          (if (is-eq raw-type "gateway") node-type-gateway node-type-other)))))
)

;; Converts user-friendly status to internal abbreviated format
(define-private (normalize-status (raw-status (string-ascii 10)))
  (if (is-eq raw-status "active") status-active
    (if (is-eq raw-status "inactive") status-inactive
      (if (is-eq raw-status "maintenance") status-maintenance status-error)))
)

;; Initializes the analytics system and sets contract owner as authorized reporter
(define-public (initialize-system)
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (var-get is-system-operational) ERR-UNAUTHORIZED-ACCESS)
    (map-set authorized-reporters contract-owner true)
    (ok true)
  )
)

;; Registers a new network infrastructure node with location and type information
(define-public (register-node 
  (node-id (string-ascii 64))
  (location (string-ascii 100))
  (node-type (string-ascii 20)))
  (let 
    (
      (current-height block-height)
      (existing-node (map-get? network-nodes { node-id: node-id }))
    )
    (asserts! (var-get is-system-operational) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-none existing-node) ERR-RESOURCE-ALREADY-EXISTS)
    (asserts! (is-valid-string-length (len node-id) u64) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-string-length (len location) u100) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-node-type node-type) ERR-INVALID-INPUT-DATA)
    
    (map-set network-nodes
      { node-id: node-id }
      {
        operator: tx-sender,
        location: location,
        node-type: (normalize-node-type node-type),
        status: status-active,
        registered-at: current-height,
        updated-at: current-height
      }
    )
    (var-set total-nodes-registered (+ (var-get total-nodes-registered) u1))
    (ok true)
  )
)

;; Updates the operational status of an existing network node
(define-public (update-node-status 
  (node-id (string-ascii 64))
  (new-status (string-ascii 10)))
  (let 
    (
      (node-data (unwrap! (map-get? network-nodes { node-id: node-id }) ERR-RESOURCE-NOT-FOUND))
      (current-height block-height)
    )
    (asserts! (var-get is-system-operational) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq tx-sender (get operator node-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-string-length (len node-id) u64) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-status new-status) ERR-INVALID-INPUT-DATA)
    
    (map-set network-nodes
      { node-id: node-id }
      (merge node-data { 
        status: (normalize-status new-status),
        updated-at: current-height
      })
    )
    (ok true)
  )
)

;; Submits performance metrics for a network node including signal strength and latency
(define-public (submit-performance-metrics
  (node-id (string-ascii 64))
  (signal-strength uint)
  (throughput uint)
  (latency uint)
  (packet-loss uint)
  (uptime uint))
  (let 
    (
      (next-id (+ (var-get total-metrics-submitted) u1))
      (current-height block-height)
      (node-exists (map-get? network-nodes { node-id: node-id }))
    )
    (asserts! (var-get is-system-operational) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (default-to false (map-get? authorized-reporters tx-sender)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some node-exists) ERR-RESOURCE-NOT-FOUND)
    (asserts! (is-valid-string-length (len node-id) u64) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-percentage signal-strength) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range throughput u0 max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range latency u0 max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-percentage packet-loss) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-percentage uptime) ERR-INVALID-INPUT-DATA)
    
    (map-set performance-metrics
      { metric-id: next-id }
      {
        node-id: node-id,
        timestamp: current-height,
        signal-strength: signal-strength,
        throughput: throughput,
        latency: latency,
        packet-loss: packet-loss,
        uptime: uptime,
        reporter: tx-sender
      }
    )
    (var-set total-metrics-submitted next-id)
    (ok next-id)
  )
)

;; Records a quality of service assessment for telecommunications services
(define-public (submit-quality-assessment
  (node-id (string-ascii 64))
  (service-type (string-ascii 30))
  (availability uint)
  (reliability uint)
  (response-time uint)
  (satisfaction uint))
  (let 
    (
      (assessment-id (+ (var-get total-metrics-submitted) u1000000))
      (current-height block-height)
      (node-exists (map-get? network-nodes { node-id: node-id }))
    )
    (asserts! (var-get is-system-operational) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (default-to false (map-get? authorized-reporters tx-sender)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-some node-exists) ERR-RESOURCE-NOT-FOUND)
    (asserts! (is-valid-string-length (len node-id) u64) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-string-length (len service-type) u30) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-percentage availability) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-percentage reliability) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range response-time u0 max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-percentage satisfaction) ERR-INVALID-INPUT-DATA)
    
    (map-set quality-assessments
      { assessment-id: assessment-id }
      {
        node-id: node-id,
        service-type: service-type,
        availability: availability,
        reliability: reliability,
        response-time: response-time,
        satisfaction: satisfaction,
        assessed-at: current-height,
        assessor: tx-sender
      }
    )
    (ok assessment-id)
  )
)

;; Creates a billing record for customer usage on a specific network node
(define-public (record-billing
  (customer principal)
  (node-id (string-ascii 64))
  (period uint)
  (data-usage uint)
  (voice-minutes uint)
  (total-cost uint))
  (let 
    (
      (transaction-id (+ (var-get total-metrics-submitted) u2000000))
      (current-height block-height)
      (node-data (unwrap! (map-get? network-nodes { node-id: node-id }) ERR-RESOURCE-NOT-FOUND))
    )
    (asserts! (var-get is-system-operational) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-eq tx-sender (get operator node-data)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (is-eq customer contract-owner)) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-string-length (len node-id) u64) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range period min-positive-value max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range data-usage u0 max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range voice-minutes u0 max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range total-cost min-positive-value max-uint-value) ERR-INVALID-INPUT-DATA)
    
    (map-set billing-records
      { transaction-id: transaction-id }
      {
        customer: customer,
        node-id: node-id,
        period: period,
        data-usage: data-usage,
        voice-minutes: voice-minutes,
        total-cost: total-cost,
        payment-status: status-pending,
        created-at: current-height
      }
    )
    (ok transaction-id)
  )
)

;; Updates network-wide analytics summary for a reporting period
(define-public (update-analytics-summary
  (period-id uint)
  (total-traffic uint)
  (avg-latency uint)
  (utilization uint)
  (revenue uint)
  (subscribers uint)
  (incidents uint))
  (let 
    (
      (current-height block-height)
    )
    (asserts! (var-get is-system-operational) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (default-to false (map-get? authorized-reporters tx-sender)) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (is-valid-numeric-range period-id min-positive-value max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range total-traffic u0 max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range avg-latency u0 max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-percentage utilization) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range revenue u0 max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range subscribers u0 max-uint-value) ERR-INVALID-INPUT-DATA)
    (asserts! (is-valid-numeric-range incidents u0 max-uint-value) ERR-INVALID-INPUT-DATA)
    
    (map-set analytics-summaries
      { period-id: period-id }
      {
        total-traffic: total-traffic,
        avg-latency: avg-latency,
        utilization: utilization,
        revenue: revenue,
        subscribers: subscribers,
        incidents: incidents,
        updated-at: current-height
      }
    )
    (ok true)
  )
)

;; Grants authorization to a principal to submit data to the system
(define-public (grant-reporter-access (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (var-get is-system-operational) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (is-eq reporter contract-owner)) ERR-INVALID-INPUT-DATA)
    (map-set authorized-reporters reporter true)
    (ok true)
  )
)

;; Revokes data submission authorization from a principal
(define-public (revoke-reporter-access (reporter principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (var-get is-system-operational) ERR-UNAUTHORIZED-ACCESS)
    (asserts! (not (is-eq reporter contract-owner)) ERR-INVALID-INPUT-DATA)
    (map-delete authorized-reporters reporter)
    (ok true)
  )
)

;; Emergency function to pause all system operations
(define-public (pause-system)
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (var-set is-system-operational false)
    (ok true)
  )
)

;; Resumes system operations after emergency pause
(define-public (resume-system)
  (begin
    (asserts! (is-eq tx-sender contract-owner) ERR-UNAUTHORIZED-ACCESS)
    (var-set is-system-operational true)
    (ok true)
  )
)

;; Retrieves complete details for a specific network node
(define-read-only (get-node-details (node-id (string-ascii 64)))
  (map-get? network-nodes { node-id: node-id })
)

;; Retrieves performance metrics by metric identifier
(define-read-only (get-performance-data (metric-id uint))
  (map-get? performance-metrics { metric-id: metric-id })
)

;; Retrieves quality assessment by assessment identifier
(define-read-only (get-quality-data (assessment-id uint))
  (map-get? quality-assessments { assessment-id: assessment-id })
)

;; Retrieves billing record by transaction identifier
(define-read-only (get-billing-data (transaction-id uint))
  (map-get? billing-records { transaction-id: transaction-id })
)

;; Retrieves analytics summary for a specific reporting period
(define-read-only (get-analytics-summary (period-id uint))
  (map-get? analytics-summaries { period-id: period-id })
)

;; Checks if a principal is authorized to submit data
(define-read-only (is-authorized-reporter (reporter principal))
  (default-to false (map-get? authorized-reporters reporter))
)

;; Returns overall system statistics including node and metric counts
(define-read-only (get-system-stats)
  {
    total-nodes: (var-get total-nodes-registered),
    total-metrics: (var-get total-metrics-submitted),
    is-operational: (var-get is-system-operational),
    owner: contract-owner
  }
)

;; Returns current operational status of the system
(define-read-only (get-system-status)
  (var-get is-system-operational)
)

;; Returns the principal address of the contract owner
(define-read-only (get-owner)
  contract-owner
)