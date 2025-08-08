;; Empathy-Driven Dynamic Pricing Smart Contract
;; A pricing system that considers customer circumstances and social impact

;; Error codes
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-INVALID-PRICE (err u102))
(define-constant ERR-INVALID-DISCOUNT (err u103))
(define-constant ERR-UNAUTHORIZED (err u104))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data structures
(define-map products 
  { product-id: uint }
  {
    name: (string-ascii 50),
    base-price: uint,
    category: (string-ascii 20),
    essential: bool,
    min-price: uint,
    max-discount-percent: uint
  }
)

(define-map customer-profiles
  { customer: principal }
  {
    income-level: (string-ascii 10), ;; "low", "medium", "high"
    family-size: uint,
    student: bool,
    senior: bool,
    disabled: bool,
    unemployed: bool,
    first-time: bool,
    loyalty-score: uint
  }
)

(define-map pricing-history
  { transaction-id: uint }
  {
    customer: principal,
    product-id: uint,
    final-price: uint,
    discount-applied: uint,
    empathy-factors: (list 5 (string-ascii 20))
  }
)

(define-data-var total-products uint u0)
(define-data-var total-transactions uint u0)
(define-data-var empathy-multiplier uint u100) ;; Base 100 = 1.0x

;; Product management functions
(define-public (add-product 
  (name (string-ascii 50))
  (base-price uint)
  (category (string-ascii 20))
  (essential bool)
  (max-discount uint))
  (let ((product-id (+ (var-get total-products) u1)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (> base-price u0) ERR-INVALID-PRICE)
    (asserts! (<= max-discount u90) ERR-INVALID-DISCOUNT)
    
    (map-set products
      { product-id: product-id }
      {
        name: name,
        base-price: base-price,
        category: category,
        essential: essential,
        min-price: (/ (* base-price (- u100 max-discount)) u100),
        max-discount-percent: max-discount
      }
    )
    (var-set total-products product-id)
    (ok product-id)
  )
)

;; Customer profile management
(define-public (register-customer-profile
  (income-level (string-ascii 10))
  (family-size uint)
  (student bool)
  (senior bool)
  (disabled bool)
  (unemployed bool))
  (begin
    (map-set customer-profiles
      { customer: tx-sender }
      {
        income-level: income-level,
        family-size: family-size,
        student: student,
        senior: senior,
        disabled: disabled,
        unemployed: unemployed,
        first-time: true,
        loyalty-score: u0
      }
    )
    (ok true)
  )
)

;; Empathy factor calculation
(define-private (calculate-empathy-discount (customer principal) (product-id uint))
  (let (
    (customer-data (map-get? customer-profiles { customer: customer }))
    (product-data (map-get? products { product-id: product-id }))
  )
    (match customer-data
      profile (match product-data
        product (let (
          (base-discount u0)
          (income-discount (if (is-eq (get income-level profile) "low") u15 u0))
          (family-discount (if (> (get family-size profile) u3) u5 u0))
          (student-discount (if (get student profile) u10 u0))
          (senior-discount (if (get senior profile) u8 u0))
          (disabled-discount (if (get disabled profile) u12 u0))
          (unemployed-discount (if (get unemployed profile) u20 u0))
          (first-time-discount (if (get first-time profile) u5 u0))
          (essential-boost (if (get essential product) u5 u0))
          (loyalty-discount (/ (get loyalty-score profile) u10))
        )
        (let (
          (total-discount (+ income-discount family-discount student-discount 
                           senior-discount disabled-discount unemployed-discount
                           first-time-discount essential-boost loyalty-discount))
          (capped-discount (if (> total-discount (get max-discount-percent product))
                            (get max-discount-percent product)
                            total-discount))
        )
          capped-discount
        ))
        u0
      )
      u0
    )
  )
)

;; Generate empathy factors list for transparency
(define-private (get-empathy-factors (customer principal))
  (let ((profile (unwrap-panic (map-get? customer-profiles { customer: customer }))))
    (fold append-factor 
      (list 
        { factor: "low-income", applies: (is-eq (get income-level profile) "low") }
        { factor: "large-family", applies: (> (get family-size profile) u3) }
        { factor: "student", applies: (get student profile) }
        { factor: "senior", applies: (get senior profile) }
        { factor: "disabled", applies: (get disabled profile) }
      )
      (list)
    )
  )
)

(define-private (append-factor (item { factor: (string-ascii 20), applies: bool }) (acc (list 5 (string-ascii 20))))
  (if (get applies item)
    (unwrap-panic (as-max-len? (append acc (get factor item)) u5))
    acc
  )
)

;; Main pricing function
(define-public (get-empathy-price (customer principal) (product-id uint))
  (let (
    (product-data (unwrap! (map-get? products { product-id: product-id }) ERR-NOT-FOUND))
    (discount-percent (calculate-empathy-discount customer product-id))
    (discount-amount (/ (* (get base-price product-data) discount-percent) u100))
    (final-price (- (get base-price product-data) discount-amount))
    (empathy-factors (get-empathy-factors customer))
    (transaction-id (+ (var-get total-transactions) u1))
  )
    ;; Ensure price doesn't go below minimum
    (let ((adjusted-price (if (< final-price (get min-price product-data))
                           (get min-price product-data)
                           final-price)))
      ;; Record the pricing decision with unique transaction ID
      (map-set pricing-history
        { transaction-id: transaction-id }
        {
          customer: customer,
          product-id: product-id,
          final-price: adjusted-price,
          discount-applied: discount-percent,
          empathy-factors: empathy-factors
        }
      )
      ;; Add transaction to customer's transaction list
      (add-transaction-to-customer customer transaction-id)
      ;; Increment transaction counter
      (var-set total-transactions transaction-id)
      ;; Update customer as no longer first-time
      (update-customer-status customer)
      (ok { 
        transaction-id: transaction-id,
        original-price: (get base-price product-data),
        final-price: adjusted-price,
        discount-percent: discount-percent,
        savings: (- (get base-price product-data) adjusted-price),
        empathy-factors: empathy-factors
      })
    )
  )
)

;; Update customer loyalty and first-time status
(define-private (update-customer-status (customer principal))
  (let ((current-profile (unwrap-panic (map-get? customer-profiles { customer: customer }))))
    (map-set customer-profiles
      { customer: customer }
      (merge current-profile {
        first-time: false,
        loyalty-score: (+ (get loyalty-score current-profile) u1)
      })
    )
  )
)

;; Administrative functions
(define-public (set-empathy-multiplier (multiplier uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (var-set empathy-multiplier multiplier)
    (ok true)
  )
)

(define-public (update-product-discount (product-id uint) (new-max-discount uint))
  (let ((product-data (unwrap! (map-get? products { product-id: product-id }) ERR-NOT-FOUND)))
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
    (asserts! (<= new-max-discount u90) ERR-INVALID-DISCOUNT)
    
    (map-set products
      { product-id: product-id }
      (merge product-data {
        max-discount-percent: new-max-discount,
        min-price: (/ (* (get base-price product-data) (- u100 new-max-discount)) u100)
      })
    )
    (ok true)
  )
)

;; Read-only functions for transparency
(define-read-only (get-product-info (product-id uint))
  (map-get? products { product-id: product-id })
)

(define-read-only (get-customer-profile (customer principal))
  (map-get? customer-profiles { customer: customer })
)

(define-read-only (get-transaction-history (transaction-id uint))
  (map-get? pricing-history { transaction-id: transaction-id })
)

(define-read-only (get-total-transactions)
  (var-get total-transactions)
)

(define-read-only (simulate-price (customer principal) (product-id uint))
  (let (
    (product-data (unwrap! (map-get? products { product-id: product-id }) ERR-NOT-FOUND))
    (discount-percent (calculate-empathy-discount customer product-id))
    (discount-amount (/ (* (get base-price product-data) discount-percent) u100))
    (final-price (- (get base-price product-data) discount-amount))
  )
    (ok {
      base-price: (get base-price product-data),
      estimated-price: (if (< final-price (get min-price product-data))
                        (get min-price product-data)
                        final-price),
      potential-discount: discount-percent,
      empathy-factors: (get-empathy-factors customer)
    })
  )
)

;; Social impact tracking - Customer transaction lookup
(define-map customer-transactions
  { customer: principal }
  { transaction-ids: (list 100 uint) }
)

;; Helper function to add transaction to customer history
(define-private (add-transaction-to-customer (customer principal) (transaction-id uint))
  (let (
    (current-transactions (default-to 
      { transaction-ids: (list) } 
      (map-get? customer-transactions { customer: customer })
    ))
    (current-list (get transaction-ids current-transactions))
    (new-list (unwrap-panic (as-max-len? (append current-list transaction-id) u100)))
  )
    (map-set customer-transactions
      { customer: customer }
      { transaction-ids: new-list }
    )
  )
)

(define-read-only (get-customer-transactions (customer principal))
  (map-get? customer-transactions { customer: customer })
)

;; Contract initialization
(begin
  ;; Add some sample essential products
  (unwrap-panic (add-product "Basic Groceries" u5000 "food" true u50))
  (unwrap-panic (add-product "Medicine" u3000 "healthcare" true u40))
  (unwrap-panic (add-product "School Supplies" u2000 "education" true u30))
  (unwrap-panic (add-product "Luxury Item" u15000 "luxury" false u10))
)