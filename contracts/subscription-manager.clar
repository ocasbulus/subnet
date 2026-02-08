;; SubNet - Smart Subscription Management Contract
;; A comprehensive subscription service management system
;; Supports multiple subscription types: fixed, tiered, and usage-based

;; Constants for error handling
(define-constant ERR-NOT-AUTHORIZED (err u401))
(define-constant ERR-PLAN-NOT-FOUND (err u404))
(define-constant ERR-SUBSCRIPTION-NOT-FOUND (err u405))
(define-constant ERR-INSUFFICIENT-FUNDS (err u406))
(define-constant ERR-PLAN-INACTIVE (err u407))
(define-constant ERR-ALREADY-SUBSCRIBED (err u408))
(define-constant ERR-SUBSCRIPTION-EXPIRED (err u409))
(define-constant ERR-INVALID-DURATION (err u410))
(define-constant ERR-INVALID-PRICE (err u411))
(define-constant ERR-INVALID-PLAN-TYPE (err u412))

;; Contract owner for administrative functions
(define-constant CONTRACT-OWNER tx-sender)

;; Plan types enumeration
(define-constant PLAN-TYPE-FIXED u1)
(define-constant PLAN-TYPE-TIERED u2)
(define-constant PLAN-TYPE-USAGE u3)

;; Subscription status enumeration
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-EXPIRED u2)
(define-constant STATUS-CANCELLED u3)

;; Data variable for plan counter
(define-data-var plan-counter uint u0)

;; Data variable for total revenue tracking
(define-data-var total-revenue uint u0)

;; Data maps for core functionality

;; Store subscription plans
(define-map subscription-plans
  { plan-id: uint }
  {
    provider: principal,
    name: (string-ascii 64),
    description: (string-ascii 256),
    price: uint,
    duration: uint,
    plan-type: uint,
    max-subscribers: uint,
    current-subscribers: uint,
    is-active: bool,
    created-at: uint,
    trial-period: uint,
    features: (string-ascii 512)
  }
)

;; Store active subscriptions
(define-map subscriptions
  { subscriber: principal, plan-id: uint }
  {
    start-time: uint,
    end-time: uint,
    status: uint,
    auto-renew: bool,
    payments-made: uint,
    usage-consumed: uint,
    last-payment: uint
  }
)

;; Store service providers
(define-map service-providers
  { provider: principal }
  {
    name: (string-ascii 64),
    description: (string-ascii 256),
    is-verified: bool,
    total-plans: uint,
    total-revenue: uint,
    registration-time: uint
  }
)

;; Store usage tracking for usage-based plans
(define-map usage-tracking
  { subscriber: principal, plan-id: uint, period: uint }
  {
    units-consumed: uint,
    last-updated: uint,
    billing-cycle-start: uint
  }
)

;; Store plan revenue and statistics
(define-map plan-stats
  { plan-id: uint }
  {
    total-subscribers: uint,
    total-revenue: uint,
    active-subscriptions: uint,
    average-duration: uint
  }
)

;; Helper functions

;; Get current block height as timestamp
(define-private (get-current-time)
  stacks-block-height
)

;; Check if caller is contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if caller is plan provider
(define-private (is-plan-provider (plan-id uint))
  (match (map-get? subscription-plans { plan-id: plan-id })
    plan (is-eq tx-sender (get provider plan))
    false
  )
)

;; Calculate subscription end time
(define-private (calculate-end-time (start-time uint) (duration uint))
  (+ start-time duration)
)

;; Validate plan data
(define-private (is-valid-plan-data (price uint) (duration uint) (plan-type uint))
  (and 
    (> price u0)
    (> duration u0)
    (<= plan-type u3)
    (>= plan-type u1)
  )
)

;; Public functions

;; Register as a service provider
(define-public (register-provider (name (string-ascii 64)) (description (string-ascii 256)))
  (begin
    (asserts! (is-none (map-get? service-providers { provider: tx-sender })) ERR-NOT-AUTHORIZED)
    (map-set service-providers
      { provider: tx-sender }
      {
        name: name,
        description: description,
        is-verified: false,
        total-plans: u0,
        total-revenue: u0,
        registration-time: (get-current-time)
      }
    )
    (ok true)
  )
)

;; Create a new subscription plan
(define-public (create-plan 
    (name (string-ascii 64))
    (description (string-ascii 256))
    (price uint)
    (duration uint)
    (plan-type uint)
    (max-subscribers uint)
    (trial-period uint)
    (features (string-ascii 512))
  )
  (let (
    (plan-id (+ (var-get plan-counter) u1))
    (current-time (get-current-time))
  )
    (asserts! (is-some (map-get? service-providers { provider: tx-sender })) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-plan-data price duration plan-type) ERR-INVALID-PRICE)
    
    (map-set subscription-plans
      { plan-id: plan-id }
      {
        provider: tx-sender,
        name: name,
        description: description,
        price: price,
        duration: duration,
        plan-type: plan-type,
        max-subscribers: max-subscribers,
        current-subscribers: u0,
        is-active: true,
        created-at: current-time,
        trial-period: trial-period,
        features: features
      }
    )
    
    ;; Initialize plan stats
    (map-set plan-stats
      { plan-id: plan-id }
      {
        total-subscribers: u0,
        total-revenue: u0,
        active-subscriptions: u0,
        average-duration: u0
      }
    )
    
    ;; Update provider stats
    (match (map-get? service-providers { provider: tx-sender })
      provider-data
      (map-set service-providers
        { provider: tx-sender }
        (merge provider-data { total-plans: (+ (get total-plans provider-data) u1) })
      )
      false
    )
    
    (var-set plan-counter plan-id)
    (ok plan-id)
  )
)

;; Subscribe to a plan
(define-public (subscribe (plan-id uint) (auto-renew bool))
  (let (
    (current-time (get-current-time))
    (plan-data (unwrap! (map-get? subscription-plans { plan-id: plan-id }) ERR-PLAN-NOT-FOUND))
    (subscription-key { subscriber: tx-sender, plan-id: plan-id })
  )
    (asserts! (get is-active plan-data) ERR-PLAN-INACTIVE)
    (asserts! (is-none (map-get? subscriptions subscription-key)) ERR-ALREADY-SUBSCRIBED)
    (asserts! (< (get current-subscribers plan-data) (get max-subscribers plan-data)) ERR-NOT-AUTHORIZED)
    
    ;; Process payment
    (try! (stx-transfer? (get price plan-data) tx-sender (get provider plan-data)))
    
    ;; Create subscription
    (let (
      (start-time (if (> (get trial-period plan-data) u0) current-time current-time))
      (end-time (calculate-end-time start-time (get duration plan-data)))
    )
      (map-set subscriptions
        subscription-key
        {
          start-time: start-time,
          end-time: end-time,
          status: STATUS-ACTIVE,
          auto-renew: auto-renew,
          payments-made: u1,
          usage-consumed: u0,
          last-payment: current-time
        }
      )
    )
    
    ;; Update plan subscriber count
    (map-set subscription-plans
      { plan-id: plan-id }
      (merge plan-data { current-subscribers: (+ (get current-subscribers plan-data) u1) })
    )
    
    ;; Update statistics
    (match (map-get? plan-stats { plan-id: plan-id })
      stats
      (map-set plan-stats
        { plan-id: plan-id }
        (merge stats {
          total-subscribers: (+ (get total-subscribers stats) u1),
          total-revenue: (+ (get total-revenue stats) (get price plan-data)),
          active-subscriptions: (+ (get active-subscriptions stats) u1)
        })
      )
      false
    )
    
    ;; Update total revenue
    (var-set total-revenue (+ (var-get total-revenue) (get price plan-data)))
    
    (ok true)
  )
)

;; Renew subscription
(define-public (renew-subscription (plan-id uint))
  (let (
    (subscription-key { subscriber: tx-sender, plan-id: plan-id })
    (subscription-data (unwrap! (map-get? subscriptions subscription-key) ERR-SUBSCRIPTION-NOT-FOUND))
    (plan-data (unwrap! (map-get? subscription-plans { plan-id: plan-id }) ERR-PLAN-NOT-FOUND))
    (current-time (get-current-time))
  )
    (asserts! (get is-active plan-data) ERR-PLAN-INACTIVE)
    
    ;; Process payment
    (try! (stx-transfer? (get price plan-data) tx-sender (get provider plan-data)))
    
    ;; Update subscription
    (map-set subscriptions
      subscription-key
      (merge subscription-data {
        end-time: (calculate-end-time current-time (get duration plan-data)),
        status: STATUS-ACTIVE,
        payments-made: (+ (get payments-made subscription-data) u1),
        last-payment: current-time
      })
    )
    
    ;; Update plan revenue stats
    (match (map-get? plan-stats { plan-id: plan-id })
      stats
      (map-set plan-stats
        { plan-id: plan-id }
        (merge stats { total-revenue: (+ (get total-revenue stats) (get price plan-data)) })
      )
      false
    )
    
    (var-set total-revenue (+ (var-get total-revenue) (get price plan-data)))
    (ok true)
  )
)

;; Cancel subscription
(define-public (cancel-subscription (plan-id uint))
  (let (
    (subscription-key { subscriber: tx-sender, plan-id: plan-id })
    (subscription-data (unwrap! (map-get? subscriptions subscription-key) ERR-SUBSCRIPTION-NOT-FOUND))
    (plan-data (unwrap! (map-get? subscription-plans { plan-id: plan-id }) ERR-PLAN-NOT-FOUND))
  )
    (asserts! (is-eq (get status subscription-data) STATUS-ACTIVE) ERR-SUBSCRIPTION-EXPIRED)
    
    ;; Update subscription status
    (map-set subscriptions
      subscription-key
      (merge subscription-data { status: STATUS-CANCELLED, auto-renew: false })
    )
    
    ;; Decrease current subscribers count
    (map-set subscription-plans
      { plan-id: plan-id }
      (merge plan-data { current-subscribers: (- (get current-subscribers plan-data) u1) })
    )
    
    ;; Update active subscriptions count
    (match (map-get? plan-stats { plan-id: plan-id })
      stats
      (map-set plan-stats
        { plan-id: plan-id }
        (merge stats { active-subscriptions: (- (get active-subscriptions stats) u1) })
      )
      false
    )
    
    (ok true)
  )
)

;; Update plan details (only by provider)
(define-public (update-plan (plan-id uint) (price uint) (is-active bool))
  (let (
    (plan-data (unwrap! (map-get? subscription-plans { plan-id: plan-id }) ERR-PLAN-NOT-FOUND))
  )
    (asserts! (is-plan-provider plan-id) ERR-NOT-AUTHORIZED)
    (asserts! (> price u0) ERR-INVALID-PRICE)
    
    (map-set subscription-plans
      { plan-id: plan-id }
      (merge plan-data { price: price, is-active: is-active })
    )
    (ok true)
  )
)

;; Record usage for usage-based plans
(define-public (record-usage (plan-id uint) (units uint))
  (let (
    (subscription-key { subscriber: tx-sender, plan-id: plan-id })
    (subscription-data (unwrap! (map-get? subscriptions subscription-key) ERR-SUBSCRIPTION-NOT-FOUND))
    (current-time (get-current-time))
    (usage-key { subscriber: tx-sender, plan-id: plan-id, period: current-time })
  )
    (asserts! (is-subscription-active tx-sender plan-id) ERR-SUBSCRIPTION-EXPIRED)
    
    ;; Update usage tracking
    (map-set usage-tracking
      usage-key
      {
        units-consumed: units,
        last-updated: current-time,
        billing-cycle-start: (get start-time subscription-data)
      }
    )
    
    ;; Update subscription usage
    (map-set subscriptions
      subscription-key
      (merge subscription-data { usage-consumed: (+ (get usage-consumed subscription-data) units) })
    )
    
    (ok true)
  )
)

;; Read-only functions

;; Get plan details
(define-read-only (get-plan (plan-id uint))
  (map-get? subscription-plans { plan-id: plan-id })
)

;; Get subscription details
(define-read-only (get-subscription (subscriber principal) (plan-id uint))
  (map-get? subscriptions { subscriber: subscriber, plan-id: plan-id })
)

;; Check if subscription is active
(define-read-only (is-subscription-active (subscriber principal) (plan-id uint))
  (match (map-get? subscriptions { subscriber: subscriber, plan-id: plan-id })
    subscription
    (and
      (is-eq (get status subscription) STATUS-ACTIVE)
      (> (get end-time subscription) (get-current-time))
    )
    false
  )
)

;; Get provider info
(define-read-only (get-provider (provider principal))
  (map-get? service-providers { provider: provider })
)

;; Get plan statistics
(define-read-only (get-plan-stats (plan-id uint))
  (map-get? plan-stats { plan-id: plan-id })
)

;; Get usage data
(define-read-only (get-usage (subscriber principal) (plan-id uint) (period uint))
  (map-get? usage-tracking { subscriber: subscriber, plan-id: plan-id, period: period })
)

;; Get total revenue
(define-read-only (get-total-revenue)
  (var-get total-revenue)
)

;; Get total plans created
(define-read-only (get-total-plans)
  (var-get plan-counter)
)

;; Get subscription status
(define-read-only (get-subscription-status (subscriber principal) (plan-id uint))
  (match (map-get? subscriptions { subscriber: subscriber, plan-id: plan-id })
    subscription
    (let (
      (current-time (get-current-time))
      (is-expired (< (get end-time subscription) current-time))
    )
      (if is-expired
        STATUS-EXPIRED
        (get status subscription)
      )
    )
    u0 ;; Not found
  )
)

