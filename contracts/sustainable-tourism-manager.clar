;; title: sustainable-tourism-manager
;; version: 1.0.0
;; summary: Manages eco-tourism activities and sustainable travel coordination
;; description: Coordinates sustainable tourism including guide certification, business promotion,
;;              revenue distribution, visitor education, and environmental impact monitoring

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-not-certified (err u105))

;; data vars
(define-data-var tour-nonce uint u0)
(define-data-var business-nonce uint u0)
(define-data-var guide-nonce uint u0)
(define-data-var impact-nonce uint u0)
(define-data-var education-nonce uint u0)

;; data maps

;; Tour guides
(define-map tour-guides
  principal
  {
    name: (string-ascii 50),
    specialization: (string-ascii 100),
    certified: bool,
    certification-date: uint,
    tours-conducted: uint,
    rating: uint,
    active: bool
  }
)

;; Eco-tourism activities
(define-map eco-tours
  uint
  {
    tour-name: (string-ascii 100),
    description: (string-utf8 500),
    guide: principal,
    location: (string-ascii 100),
    max-participants: uint,
    price: uint,
    sustainability-score: uint,
    bookings: uint,
    revenue: uint,
    active: bool
  }
)

;; Local businesses
(define-map local-businesses
  uint
  {
    business-name: (string-ascii 100),
    owner: principal,
    business-type: (string-ascii 50),
    location: (string-ascii 100),
    verified: bool,
    revenue-received: uint,
    bookings: uint,
    rating: uint
  }
)

;; Environmental impact records
(define-map impact-records
  uint
  {
    tour-id: uint,
    date: uint,
    carbon-offset: uint,
    waste-reduction: uint,
    conservation-contribution: uint,
    participants: uint,
    recorder: principal
  }
)

;; Education programs
(define-map education-programs
  uint
  {
    program-name: (string-ascii 100),
    topic: (string-ascii 100),
    organizer: principal,
    scheduled-date: uint,
    max-attendees: uint,
    registered: uint,
    completed: bool
  }
)

;; Tour bookings
(define-map tour-bookings
  { tour-id: uint, traveler: principal }
  { booking-date: uint, amount-paid: uint, completed: bool, rating: uint }
)

;; Revenue distribution
(define-map revenue-distribution
  { tour-id: uint, business-id: uint }
  { amount: uint, distributed: bool, date: uint }
)

;; public functions

;; Register as tour guide
(define-public (register-tour-guide (name (string-ascii 50)) (specialization (string-ascii 100)))
  (let ((guide tx-sender))
    (asserts! (is-none (map-get? tour-guides guide)) err-already-exists)
    (ok (map-set tour-guides guide {
      name: name,
      specialization: specialization,
      certified: false,
      certification-date: u0,
      tours-conducted: u0,
      rating: u0,
      active: true
    }))
  )
)

;; Certify tour guide
(define-public (certify-guide (guide principal))
  (let
    (
      (guide-data (unwrap! (map-get? tour-guides guide) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (ok (map-set tour-guides guide
      (merge guide-data {
        certified: true,
        certification-date: stacks-block-height
      })))
  )
)

;; Create eco-tour
(define-public (create-eco-tour
    (tour-name (string-ascii 100))
    (description (string-utf8 500))
    (location (string-ascii 100))
    (max-participants uint)
    (price uint)
    (sustainability-score uint))
  (let
    (
      (tour-id (var-get tour-nonce))
      (guide tx-sender)
      (guide-data (unwrap! (map-get? tour-guides guide) err-unauthorized))
    )
    (asserts! (get certified guide-data) err-not-certified)
    (asserts! (<= sustainability-score u100) err-invalid-input)
    (map-set eco-tours tour-id {
      tour-name: tour-name,
      description: description,
      guide: guide,
      location: location,
      max-participants: max-participants,
      price: price,
      sustainability-score: sustainability-score,
      bookings: u0,
      revenue: u0,
      active: true
    })
    (var-set tour-nonce (+ tour-id u1))
    (ok tour-id)
  )
)

;; Register local business
(define-public (register-local-business
    (business-name (string-ascii 100))
    (business-type (string-ascii 50))
    (location (string-ascii 100)))
  (let
    (
      (business-id (var-get business-nonce))
      (owner tx-sender)
    )
    (map-set local-businesses business-id {
      business-name: business-name,
      owner: owner,
      business-type: business-type,
      location: location,
      verified: false,
      revenue-received: u0,
      bookings: u0,
      rating: u0
    })
    (var-set business-nonce (+ business-id u1))
    (ok business-id)
  )
)

;; Verify local business
(define-public (verify-business (business-id uint))
  (let
    (
      (business (unwrap! (map-get? local-businesses business-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-unauthorized)
    (ok (map-set local-businesses business-id
      (merge business { verified: true })))
  )
)

;; Book eco-tour
(define-public (book-eco-tour (tour-id uint) (amount uint))
  (let
    (
      (tour (unwrap! (map-get? eco-tours tour-id) err-not-found))
      (traveler tx-sender)
    )
    (asserts! (get active tour) err-invalid-input)
    (asserts! (< (get bookings tour) (get max-participants tour)) err-invalid-input)
    (asserts! (>= amount (get price tour)) err-invalid-input)
    (map-set tour-bookings { tour-id: tour-id, traveler: traveler }
      { booking-date: stacks-block-height, amount-paid: amount, completed: false, rating: u0 })
    (map-set eco-tours tour-id
      (merge tour {
        bookings: (+ (get bookings tour) u1),
        revenue: (+ (get revenue tour) amount)
      }))
    (ok true)
  )
)

;; Record environmental impact
(define-public (record-environmental-impact
    (tour-id uint)
    (carbon-offset uint)
    (waste-reduction uint)
    (conservation-contribution uint)
    (participants uint))
  (let
    (
      (impact-id (var-get impact-nonce))
      (tour (unwrap! (map-get? eco-tours tour-id) err-not-found))
    )
    (asserts! (is-eq (get guide tour) tx-sender) err-unauthorized)
    (map-set impact-records impact-id {
      tour-id: tour-id,
      date: stacks-block-height,
      carbon-offset: carbon-offset,
      waste-reduction: waste-reduction,
      conservation-contribution: conservation-contribution,
      participants: participants,
      recorder: tx-sender
    })
    (var-set impact-nonce (+ impact-id u1))
    (ok impact-id)
  )
)

;; Distribute revenue to local business
(define-public (distribute-revenue (tour-id uint) (business-id uint) (amount uint))
  (let
    (
      (tour (unwrap! (map-get? eco-tours tour-id) err-not-found))
      (business (unwrap! (map-get? local-businesses business-id) err-not-found))
    )
    (asserts! (is-eq (get guide tour) tx-sender) err-unauthorized)
    (asserts! (get verified business) err-invalid-input)
    (map-set revenue-distribution { tour-id: tour-id, business-id: business-id }
      { amount: amount, distributed: true, date: stacks-block-height })
    (map-set local-businesses business-id
      (merge business { revenue-received: (+ (get revenue-received business) amount) }))
    (ok true)
  )
)

;; Create education program
(define-public (create-education-program
    (program-name (string-ascii 100))
    (topic (string-ascii 100))
    (scheduled-date uint)
    (max-attendees uint))
  (let
    (
      (program-id (var-get education-nonce))
      (organizer tx-sender)
    )
    (asserts! (is-some (map-get? tour-guides organizer)) err-unauthorized)
    (map-set education-programs program-id {
      program-name: program-name,
      topic: topic,
      organizer: organizer,
      scheduled-date: scheduled-date,
      max-attendees: max-attendees,
      registered: u0,
      completed: false
    })
    (var-set education-nonce (+ program-id u1))
    (ok program-id)
  )
)

;; Register for education program
(define-public (register-for-program (program-id uint))
  (let
    (
      (program (unwrap! (map-get? education-programs program-id) err-not-found))
    )
    (asserts! (< (get registered program) (get max-attendees program)) err-invalid-input)
    (ok (map-set education-programs program-id
      (merge program { registered: (+ (get registered program) u1) })))
  )
)

;; Complete tour and rate
(define-public (complete-and-rate-tour (tour-id uint) (rating uint))
  (let
    (
      (booking (unwrap! (map-get? tour-bookings { tour-id: tour-id, traveler: tx-sender }) err-not-found))
      (tour (unwrap! (map-get? eco-tours tour-id) err-not-found))
      (guide-data (unwrap! (map-get? tour-guides (get guide tour)) err-not-found))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) err-invalid-input)
    (map-set tour-bookings { tour-id: tour-id, traveler: tx-sender }
      (merge booking { completed: true, rating: rating }))
    (map-set tour-guides (get guide tour)
      (merge guide-data { tours-conducted: (+ (get tours-conducted guide-data) u1) }))
    (ok true)
  )
)

;; read only functions

(define-read-only (get-tour-guide (guide principal))
  (map-get? tour-guides guide)
)

(define-read-only (get-eco-tour (tour-id uint))
  (map-get? eco-tours tour-id)
)

(define-read-only (get-local-business (business-id uint))
  (map-get? local-businesses business-id)
)

(define-read-only (get-impact-record (impact-id uint))
  (map-get? impact-records impact-id)
)

(define-read-only (get-education-program (program-id uint))
  (map-get? education-programs program-id)
)

(define-read-only (get-tour-booking (tour-id uint) (traveler principal))
  (map-get? tour-bookings { tour-id: tour-id, traveler: traveler })
)

(define-read-only (get-revenue-distribution (tour-id uint) (business-id uint))
  (map-get? revenue-distribution { tour-id: tour-id, business-id: business-id })
)

(define-read-only (get-tour-count)
  (ok (var-get tour-nonce))
)

(define-read-only (get-business-count)
  (ok (var-get business-nonce))
)

(define-read-only (get-impact-count)
  (ok (var-get impact-nonce))
)
