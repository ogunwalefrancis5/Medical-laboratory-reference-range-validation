;; Medical Laboratory Reference Range Validator
;; A comprehensive platform for establishing test normal ranges, validating population-specific values,
;; and ensuring diagnostic accuracy across diverse patient populations

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-range (err u103))
(define-constant err-invalid-value (err u104))
(define-constant err-already-exists (err u105))
(define-constant err-insufficient-samples (err u106))
(define-constant err-invalid-demographics (err u107))
(define-constant err-range-not-validated (err u108))

;; Data Variables
(define-data-var test-counter uint u0)
(define-data-var range-counter uint u0)
(define-data-var validation-counter uint u0)
(define-data-var minimum-sample-size uint u120)

;; Data Maps

;; Laboratory Test Definitions
(define-map laboratory-tests
  { test-id: uint }
  {
    test-name: (string-ascii 100),
    test-code: (string-ascii 20),
    unit-of-measure: (string-ascii 50),
    test-category: (string-ascii 50),
    methodology: (string-ascii 100),
    created-by: principal,
    created-at: uint,
    is-active: bool
  }
)

;; Reference Ranges by Demographics
(define-map reference-ranges
  { range-id: uint }
  {
    test-id: uint,
    age-min: uint,
    age-max: uint,
    gender: (string-ascii 10),
    population-group: (string-ascii 50),
    lower-limit: uint,
    upper-limit: uint,
    critical-low: uint,
    critical-high: uint,
    sample-size: uint,
    mean-value: uint,
    std-deviation: uint,
    established-by: principal,
    established-at: uint,
    last-reviewed: uint,
    validation-status: (string-ascii 20),
    is-active: bool
  }
)

;; Test Result Validations
(define-map test-validations
  { validation-id: uint }
  {
    test-id: uint,
    range-id: uint,
    patient-age: uint,
    patient-gender: (string-ascii 10),
    test-value: uint,
    validation-result: (string-ascii 20),
    interpretation: (string-ascii 50),
    is-critical: bool,
    validated-by: principal,
    validated-at: uint,
    notification-sent: bool
  }
)

;; Statistical Distribution Tracking
(define-map distribution-stats
  { range-id: uint, period: uint }
  {
    total-tests: uint,
    in-range-count: uint,
    below-range-count: uint,
    above-range-count: uint,
    critical-count: uint,
    mean-value: uint,
    median-value: uint,
    std-deviation: uint,
    updated-at: uint
  }
)

;; Laboratory Authorizations
(define-map laboratory-staff
  { lab-address: principal }
  {
    staff-name: (string-ascii 100),
    role: (string-ascii 50),
    laboratory-id: (string-ascii 50),
    credentials: (string-ascii 100),
    authorized-by: principal,
    authorized-at: uint,
    is-active: bool
  }
)

;; Range Update History
(define-map range-updates
  { range-id: uint, update-sequence: uint }
  {
    previous-lower: uint,
    previous-upper: uint,
    new-lower: uint,
    new-upper: uint,
    update-reason: (string-ascii 200),
    updated-by: principal,
    updated-at: uint,
    sample-size: uint
  }
)

;; Read-only functions

(define-read-only (get-test-details (test-id uint))
  (ok (map-get? laboratory-tests { test-id: test-id }))
)

(define-read-only (get-reference-range (range-id uint))
  (ok (map-get? reference-ranges { range-id: range-id }))
)

(define-read-only (get-validation-record (validation-id uint))
  (ok (map-get? test-validations { validation-id: validation-id }))
)

(define-read-only (get-distribution-stats (range-id uint) (period uint))
  (ok (map-get? distribution-stats { range-id: range-id, period: period }))
)

(define-read-only (get-staff-authorization (lab-address principal))
  (ok (map-get? laboratory-staff { lab-address: lab-address }))
)

(define-read-only (get-test-counter)
  (ok (var-get test-counter))
)

(define-read-only (get-range-counter)
  (ok (var-get range-counter))
)

(define-read-only (get-validation-counter)
  (ok (var-get validation-counter))
)

(define-read-only (is-authorized-staff (lab-address principal))
  (match (map-get? laboratory-staff { lab-address: lab-address })
    staff-data (ok (get is-active staff-data))
    (ok false)
  )
)

(define-read-only (check-value-in-range (test-value uint) (lower-limit uint) (upper-limit uint))
  (ok (and (>= test-value lower-limit) (<= test-value upper-limit)))
)

;; Public functions

;; Register new laboratory test
(define-public (register-laboratory-test 
    (test-name (string-ascii 100))
    (test-code (string-ascii 20))
    (unit-of-measure (string-ascii 50))
    (test-category (string-ascii 50))
    (methodology (string-ascii 100)))
  (let
    (
      (new-test-id (+ (var-get test-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (map-set laboratory-tests
      { test-id: new-test-id }
      {
        test-name: test-name,
        test-code: test-code,
        unit-of-measure: unit-of-measure,
        test-category: test-category,
        methodology: methodology,
        created-by: tx-sender,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    (var-set test-counter new-test-id)
    (ok new-test-id)
  )
)

;; Establish reference range for demographics
(define-public (establish-reference-range
    (test-id uint)
    (age-min uint)
    (age-max uint)
    (gender (string-ascii 10))
    (population-group (string-ascii 50))
    (lower-limit uint)
    (upper-limit uint)
    (critical-low uint)
    (critical-high uint)
    (sample-size uint)
    (mean-value uint)
    (std-deviation uint))
  (let
    (
      (new-range-id (+ (var-get range-counter) u1))
    )
    (asserts! (is-some (map-get? laboratory-tests { test-id: test-id })) err-not-found)
    (asserts! (< lower-limit upper-limit) err-invalid-range)
    (asserts! (>= sample-size (var-get minimum-sample-size)) err-insufficient-samples)
    (asserts! (< critical-low lower-limit) err-invalid-range)
    (asserts! (> critical-high upper-limit) err-invalid-range)
    
    (map-set reference-ranges
      { range-id: new-range-id }
      {
        test-id: test-id,
        age-min: age-min,
        age-max: age-max,
        gender: gender,
        population-group: population-group,
        lower-limit: lower-limit,
        upper-limit: upper-limit,
        critical-low: critical-low,
        critical-high: critical-high,
        sample-size: sample-size,
        mean-value: mean-value,
        std-deviation: std-deviation,
        established-by: tx-sender,
        established-at: stacks-block-height,
        last-reviewed: stacks-block-height,
        validation-status: "validated",
        is-active: true
      }
    )
    (var-set range-counter new-range-id)
    (ok new-range-id)
  )
)

;; Validate test result against reference range
(define-public (validate-test-result
    (test-id uint)
    (range-id uint)
    (patient-age uint)
    (patient-gender (string-ascii 10))
    (test-value uint))
  (let
    (
      (new-validation-id (+ (var-get validation-counter) u1))
      (range-data (unwrap! (map-get? reference-ranges { range-id: range-id }) err-not-found))
      (lower-limit (get lower-limit range-data))
      (upper-limit (get upper-limit range-data))
      (critical-low (get critical-low range-data))
      (critical-high (get critical-high range-data))
      (validation-result (if (and (>= test-value lower-limit) (<= test-value upper-limit))
                            "normal"
                            (if (< test-value lower-limit) "low" "high")))
      (is-critical (or (<= test-value critical-low) (>= test-value critical-high)))
      (interpretation (if (and (>= test-value lower-limit) (<= test-value upper-limit))
                         "within-reference-range"
                         (if (< test-value lower-limit) "below-reference-range" "above-reference-range")))
    )
    (asserts! (is-eq (get test-id range-data) test-id) err-invalid-range)
    (asserts! (and (>= patient-age (get age-min range-data)) 
                   (<= patient-age (get age-max range-data))) err-invalid-demographics)
    
    (map-set test-validations
      { validation-id: new-validation-id }
      {
        test-id: test-id,
        range-id: range-id,
        patient-age: patient-age,
        patient-gender: patient-gender,
        test-value: test-value,
        validation-result: validation-result,
        interpretation: interpretation,
        is-critical: is-critical,
        validated-by: tx-sender,
        validated-at: stacks-block-height,
        notification-sent: is-critical
      }
    )
    (var-set validation-counter new-validation-id)
    (ok new-validation-id)
  )
)

;; Update reference range
(define-public (update-reference-range
    (range-id uint)
    (new-lower-limit uint)
    (new-upper-limit uint)
    (update-reason (string-ascii 200))
    (new-sample-size uint))
  (let
    (
      (range-data (unwrap! (map-get? reference-ranges { range-id: range-id }) err-not-found))
      (previous-lower (get lower-limit range-data))
      (previous-upper (get upper-limit range-data))
    )
    (asserts! (< new-lower-limit new-upper-limit) err-invalid-range)
    (asserts! (>= new-sample-size (var-get minimum-sample-size)) err-insufficient-samples)
    
    (map-set reference-ranges
      { range-id: range-id }
      (merge range-data {
        lower-limit: new-lower-limit,
        upper-limit: new-upper-limit,
        sample-size: new-sample-size,
        last-reviewed: stacks-block-height
      })
    )
    (ok true)
  )
)

;; Track distribution statistics
(define-public (update-distribution-stats
    (range-id uint)
    (period uint)
    (total-tests uint)
    (in-range-count uint)
    (below-range-count uint)
    (above-range-count uint)
    (critical-count uint)
    (mean-value uint)
    (median-value uint)
    (std-deviation uint))
  (begin
    (asserts! (is-some (map-get? reference-ranges { range-id: range-id })) err-not-found)
    (map-set distribution-stats
      { range-id: range-id, period: period }
      {
        total-tests: total-tests,
        in-range-count: in-range-count,
        below-range-count: below-range-count,
        above-range-count: above-range-count,
        critical-count: critical-count,
        mean-value: mean-value,
        median-value: median-value,
        std-deviation: std-deviation,
        updated-at: stacks-block-height
      }
    )
    (ok true)
  )
)

;; Authorize laboratory staff
(define-public (authorize-laboratory-staff
    (lab-address principal)
    (staff-name (string-ascii 100))
    (role (string-ascii 50))
    (laboratory-id (string-ascii 50))
    (credentials (string-ascii 100)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set laboratory-staff
      { lab-address: lab-address }
      {
        staff-name: staff-name,
        role: role,
        laboratory-id: laboratory-id,
        credentials: credentials,
        authorized-by: tx-sender,
        authorized-at: stacks-block-height,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Deactivate staff authorization
(define-public (deactivate-staff (lab-address principal))
  (let
    (
      (staff-data (unwrap! (map-get? laboratory-staff { lab-address: lab-address }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set laboratory-staff
      { lab-address: lab-address }
      (merge staff-data { is-active: false })
    )
    (ok true)
  )
)

;; Update minimum sample size requirement
(define-public (set-minimum-sample-size (new-minimum uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set minimum-sample-size new-minimum)
    (ok true)
  )
)

