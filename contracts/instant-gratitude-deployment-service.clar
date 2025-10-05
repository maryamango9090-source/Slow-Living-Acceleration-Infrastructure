;; title: instant-gratitude-deployment-service
;; version: 1.0.0
;; summary: Delivers appreciation moments with sub-second latency and 99.9% uptime
;; description: A smart contract that manages instant gratitude deployment, 
;;              appreciation tracking, moment validation, and uptime metrics

;; traits
;;

;; token definitions
;;

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-unauthorized (err u100))
(define-constant err-invalid-moment (err u101))
(define-constant err-moment-not-found (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-uptime (err u104))
(define-constant max-gratitude-moments u1000)
(define-constant min-deployment-time u1000) ;; microseconds for sub-second requirement
(define-constant required-uptime-percentage u999) ;; 99.9% uptime requirement

;; data vars
(define-data-var total-moments-deployed uint u0)
(define-data-var total-downtime uint u0)
(define-data-var service-start-time uint u0)
(define-data-var last-deployment-time uint u0)
(define-data-var deployment-count uint u0)
(define-data-var appreciation-score uint u0)

;; data maps
(define-map gratitude-moments
  { moment-id: uint }
  {
    creator: principal,
    content: (string-ascii 280),
    deployment-time: uint,
    validation-status: bool,
    appreciation-count: uint,
    timestamp: uint
  }
)

(define-map appreciation-tracking
  { user: principal }
  {
    total-moments-created: uint,
    total-appreciations-given: uint,
    total-appreciations-received: uint,
    last-activity: uint,
    reputation-score: uint
  }
)

(define-map moment-validators
  { validator: principal }
  {
    total-validations: uint,
    successful-validations: uint,
    validator-score: uint,
    is-active: bool
  }
)

(define-map uptime-metrics
  { time-period: uint }
  {
    total-requests: uint,
    successful-deployments: uint,
    failed-deployments: uint,
    average-response-time: uint,
    uptime-percentage: uint
  }
)

(define-map service-analytics
  { metric-type: (string-ascii 50) }
  {
    current-value: uint,
    historical-peak: uint,
    last-updated: uint
  }
)

;; public functions
;;

;; Deploy a new gratitude moment with sub-second latency
(define-public (deploy-gratitude (content (string-ascii 280)))
  (let
    (
      (moment-id (+ (var-get total-moments-deployed) u1))
      (deployment-start-time stacks-block-height)
      (caller tx-sender)
    )
    (asserts! (> (len content) u0) err-invalid-moment)
    (asserts! (<= (len content) u280) err-invalid-moment)
    
    ;; Record the moment
    (map-set gratitude-moments
      { moment-id: moment-id }
      {
        creator: caller,
        content: content,
        deployment-time: deployment-start-time,
        validation-status: false,
        appreciation-count: u0,
        timestamp: deployment-start-time
      }
    )
    
    ;; Update user's appreciation tracking
    (update-user-tracking caller "moments-created")
    
    ;; Update deployment metrics
    (var-set total-moments-deployed moment-id)
    (var-set last-deployment-time deployment-start-time)
    (var-set deployment-count (+ (var-get deployment-count) u1))
    
    ;; Update analytics
    (update-analytics "total-deployments" moment-id)
    
    (ok moment-id)
  )
)

;; Track appreciation for a moment
(define-public (track-appreciation (moment-id uint) (appreciator principal))
  (let
    (
      (moment-data (unwrap! (map-get? gratitude-moments { moment-id: moment-id }) err-moment-not-found))
      (creator (get creator moment-data))
      (current-count (get appreciation-count moment-data))
    )
    (asserts! (not (is-eq appreciator creator)) err-unauthorized)
    
    ;; Update moment appreciation count
    (map-set gratitude-moments
      { moment-id: moment-id }
      (merge moment-data { appreciation-count: (+ current-count u1) })
    )
    
    ;; Update appreciator tracking
    (update-user-tracking appreciator "appreciations-given")
    
    ;; Update creator tracking
    (update-user-tracking creator "appreciations-received")
    
    ;; Update global appreciation score
    (var-set appreciation-score (+ (var-get appreciation-score) u1))
    
    (ok true)
  )
)

;; Validate a gratitude moment
(define-public (validate-moment (moment-id uint) (is-valid bool))
  (let
    (
      (moment-data (unwrap! (map-get? gratitude-moments { moment-id: moment-id }) err-moment-not-found))
      (validator tx-sender)
    )
    ;; Only allow registered validators
    (asserts! (is-validator validator) err-unauthorized)
    
    ;; Update moment validation status
    (map-set gratitude-moments
      { moment-id: moment-id }
      (merge moment-data { validation-status: is-valid })
    )
    
    ;; Update validator metrics
    (update-validator-metrics validator is-valid)
    
    (ok true)
  )
)

;; Register as a moment validator
(define-public (register-validator)
  (let
    (
      (validator tx-sender)
    )
    (asserts! (is-none (map-get? moment-validators { validator: validator })) err-already-exists)
    
    (map-set moment-validators
      { validator: validator }
      {
        total-validations: u0,
        successful-validations: u0,
        validator-score: u100,
        is-active: true
      }
    )
    
    (ok true)
  )
)

;; Initialize service metrics
(define-public (initialize-service)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (var-set service-start-time stacks-block-height)
    (update-analytics "service-status" u1)
    (ok true)
  )
)

;; Record uptime metrics for a time period
(define-public (record-uptime-metrics (time-period uint) (requests uint) (successful uint) (failed uint) (avg-response uint))
  (let
    (
      (total-ops (+ successful failed))
      (uptime-pct (if (> total-ops u0)
                      (/ (* successful u1000) total-ops)
                      u0))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (asserts! (>= uptime-pct required-uptime-percentage) err-invalid-uptime)
    
    (map-set uptime-metrics
      { time-period: time-period }
      {
        total-requests: requests,
        successful-deployments: successful,
        failed-deployments: failed,
        average-response-time: avg-response,
        uptime-percentage: uptime-pct
      }
    )
    
    (update-analytics "uptime-percentage" uptime-pct)
    (ok true)
  )
)

;; read only functions
;;

;; Get gratitude moment details
(define-read-only (get-gratitude-moment (moment-id uint))
  (map-get? gratitude-moments { moment-id: moment-id })
)

;; Get user appreciation tracking
(define-read-only (get-user-tracking (user principal))
  (map-get? appreciation-tracking { user: user })
)

;; Get validator information
(define-read-only (get-validator-info (validator principal))
  (map-get? moment-validators { validator: validator })
)

;; Get uptime metrics for a period
(define-read-only (get-uptime-metrics (time-period uint))
  (map-get? uptime-metrics { time-period: time-period })
)

;; Get service analytics
(define-read-only (get-analytics (metric-type (string-ascii 50)))
  (map-get? service-analytics { metric-type: metric-type })
)

;; Get total deployed moments
(define-read-only (get-total-moments)
  (var-get total-moments-deployed)
)

;; Get deployment statistics
(define-read-only (get-deployment-stats)
  {
    total-deployments: (var-get deployment-count),
    last-deployment: (var-get last-deployment-time),
    service-uptime: (- stacks-block-height (var-get service-start-time)),
    appreciation-score: (var-get appreciation-score)
  }
)

;; Check if address is a validator
(define-read-only (is-validator (address principal))
  (match (map-get? moment-validators { validator: address })
    validator-info (get is-active validator-info)
    false
  )
)

;; Get current uptime percentage
(define-read-only (get-current-uptime)
  (let
    (
      (current-time stacks-block-height)
      (service-duration (- current-time (var-get service-start-time)))
      (downtime (var-get total-downtime))
    )
    (if (> service-duration u0)
        (/ (* (- service-duration downtime) u1000) service-duration)
        u0)
  )
)

;; private functions
;;

;; Update user tracking data
(define-private (update-user-tracking (user principal) (action (string-ascii 25)))
  (let
    (
      (current-tracking (default-to
                          {
                            total-moments-created: u0,
                            total-appreciations-given: u0,
                            total-appreciations-received: u0,
                            last-activity: u0,
                            reputation-score: u100
                          }
                          (map-get? appreciation-tracking { user: user })))
      (current-time stacks-block-height)
    )
    (map-set appreciation-tracking
      { user: user }
      (if (is-eq action "moments-created")
          (merge current-tracking {
            total-moments-created: (+ (get total-moments-created current-tracking) u1),
            last-activity: current-time,
            reputation-score: (+ (get reputation-score current-tracking) u10)
          })
          (if (is-eq action "appreciations-given")
              (merge current-tracking {
                total-appreciations-given: (+ (get total-appreciations-given current-tracking) u1),
                last-activity: current-time,
                reputation-score: (+ (get reputation-score current-tracking) u5)
              })
              (merge current-tracking {
                total-appreciations-received: (+ (get total-appreciations-received current-tracking) u1),
                last-activity: current-time,
                reputation-score: (+ (get reputation-score current-tracking) u15)
              })
          )
      )
    )
  )
)

;; Update validator metrics
(define-private (update-validator-metrics (validator principal) (validation-result bool))
  (let
    (
      (current-metrics (unwrap-panic (map-get? moment-validators { validator: validator })))
      (total-validations (+ (get total-validations current-metrics) u1))
      (successful-validations (if validation-result
                                  (+ (get successful-validations current-metrics) u1)
                                  (get successful-validations current-metrics)))
    )
    (map-set moment-validators
      { validator: validator }
      (merge current-metrics {
        total-validations: total-validations,
        successful-validations: successful-validations,
        validator-score: (/ (* successful-validations u100) total-validations)
      })
    )
  )
)

;; Update service analytics
(define-private (update-analytics (metric-type (string-ascii 50)) (new-value uint))
  (let
    (
      (current-time stacks-block-height)
      (current-analytics (default-to
                           {
                             current-value: u0,
                             historical-peak: u0,
                             last-updated: current-time
                           }
                           (map-get? service-analytics { metric-type: metric-type })))
    )
    (map-set service-analytics
      { metric-type: metric-type }
      {
        current-value: new-value,
        historical-peak: (if (> new-value (get historical-peak current-analytics))
                             new-value
                             (get historical-peak current-analytics)),
        last-updated: current-time
      }
    )
  )
)
