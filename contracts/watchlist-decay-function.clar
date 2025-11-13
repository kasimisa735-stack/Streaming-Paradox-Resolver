;; title: watchlist-decay-function
;; version: 1.0.0
;; summary: Predicts how quickly a saved title becomes unwatchable
;; description: This contract tracks watchlist behavior patterns and calculates
;;              decay scores to predict which saved content is unlikely to be watched,
;;              helping users and platforms understand content engagement over time.

;; ============================================
;; Constants
;; ============================================

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u200))
(define-constant ERR-INVALID-INPUT (err u201))
(define-constant ERR-ITEM-NOT-FOUND (err u202))
(define-constant ERR-ITEM-ALREADY-EXISTS (err u203))
(define-constant ERR-INVALID-CONTENT-TYPE (err u204))
(define-constant ERR-OVERFLOW (err u205))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Decay calculation constants
(define-constant BASE-DECAY-RATE u100) ;; Base decay per time unit
(define-constant ATTEMPT-MULTIPLIER u50) ;; Multiplier for view attempts
(define-constant TIME-WEIGHT u10) ;; Weight for time factor
(define-constant MAX-DECAY-SCORE u1000000) ;; Maximum decay score
(define-constant BLOCKS-PER-DAY u144) ;; Approximate blocks per day

;; Content type decay modifiers
(define-constant MOVIE-DECAY-MODIFIER u150)
(define-constant SERIES-DECAY-MODIFIER u100)
(define-constant DOCUMENTARY-DECAY-MODIFIER u80)
(define-constant STANDUP-DECAY-MODIFIER u120)

;; ============================================
;; Data Variables
;; ============================================

;; Global watchlist statistics
(define-data-var total-watchlist-items uint u0)
(define-data-var total-items-watched uint u0)
(define-data-var total-items-removed uint u0)
(define-data-var avg-time-to-watch uint u0)

;; ============================================
;; Data Maps
;; ============================================

;; User watchlist entries - maps (user, content-id) to entry data
(define-map watchlist-entries
  { user: principal, content-id: (string-ascii 100) }
  {
    content-type: (string-ascii 20),
    added-at: uint,
    view-attempts: uint,
    last-attempt-at: uint,
    watched: bool,
    watched-at: uint,
    decay-score: uint,
    priority: uint
  }
)

;; User watchlist statistics
(define-map user-watchlist-stats
  principal
  {
    total-items: uint,
    items-watched: uint,
    items-removed: uint,
    avg-decay-score: uint,
    avg-time-to-watch: uint,
    last-activity: uint
  }
)

;; Content type statistics
(define-map content-type-stats
  (string-ascii 20)
  {
    total-added: uint,
    total-watched: uint,
    avg-decay-score: uint,
    avg-time-to-watch: uint
  }
)

;; Decay score history for trending analysis
(define-map decay-history
  { user: principal, content-id: (string-ascii 100), timestamp: uint }
  {
    decay-score: uint,
    view-attempts: uint
  }
)

;; User content queue (ordered by priority)
(define-map user-queue-position
  { user: principal, position: uint }
  {
    content-id: (string-ascii 100),
    decay-score: uint
  }
)

;; ============================================
;; Private Functions
;; ============================================

;; Get content type decay modifier
(define-private (get-content-type-modifier (content-type (string-ascii 20)))
  (if (is-eq content-type "movie")
    MOVIE-DECAY-MODIFIER
    (if (is-eq content-type "series")
      SERIES-DECAY-MODIFIER
      (if (is-eq content-type "documentary")
        DOCUMENTARY-DECAY-MODIFIER
        (if (is-eq content-type "standup")
          STANDUP-DECAY-MODIFIER
          u100 ;; Default modifier
        )
      )
    )
  )
)

;; Calculate decay score based on time and attempts
;; Formula: (time-since-added * time-weight + view-attempts * attempt-multiplier) * content-modifier / 100
(define-private (calculate-decay-score (added-at uint) (view-attempts uint) (content-type (string-ascii 20)))
  (let
    (
      (time-elapsed (- stacks-block-height added-at))
      (days-elapsed (/ time-elapsed BLOCKS-PER-DAY))
      (time-factor (* days-elapsed TIME-WEIGHT))
      (attempt-factor (* view-attempts ATTEMPT-MULTIPLIER))
      (raw-score (+ time-factor attempt-factor))
      (modifier (get-content-type-modifier content-type))
      (final-score (/ (* raw-score modifier) u100))
    )
    (if (> final-score MAX-DECAY-SCORE)
      MAX-DECAY-SCORE
      final-score
    )
  )
)

;; Validate content type
(define-private (is-valid-content-type (content-type (string-ascii 20)))
  (or
    (is-eq content-type "movie")
    (or
      (is-eq content-type "series")
      (or
        (is-eq content-type "documentary")
        (is-eq content-type "standup")
      )
    )
  )
)

;; Update content type statistics
(define-private (update-content-type-stats (content-type (string-ascii 20)) (watched bool) (time-to-watch uint))
  (let
    (
      (current-stats (default-to
        { total-added: u0, total-watched: u0, avg-decay-score: u0, avg-time-to-watch: u0 }
        (map-get? content-type-stats content-type)
      ))
      (new-total-added (+ (get total-added current-stats) u1))
      (new-total-watched (if watched (+ (get total-watched current-stats) u1) (get total-watched current-stats)))
      (new-avg-time (if watched
        (/ (+ (* (get avg-time-to-watch current-stats) (get total-watched current-stats)) time-to-watch) new-total-watched)
        (get avg-time-to-watch current-stats)
      ))
    )
    (map-set content-type-stats content-type
      {
        total-added: new-total-added,
        total-watched: new-total-watched,
        avg-decay-score: (get avg-decay-score current-stats),
        avg-time-to-watch: new-avg-time
      }
    )
  )
)

;; ============================================
;; Public Functions
;; ============================================

;; Add item to watchlist
(define-public (add-to-watchlist (content-id (string-ascii 100)) (content-type (string-ascii 20)))
  (let
    (
      (user tx-sender)
      (existing-entry (map-get? watchlist-entries { user: user, content-id: content-id }))
    )
    ;; Validate content type
    (asserts! (is-valid-content-type content-type) ERR-INVALID-CONTENT-TYPE)
    
    ;; Check if item already exists
    (asserts! (is-none existing-entry) ERR-ITEM-ALREADY-EXISTS)

    ;; Create new watchlist entry
    (map-set watchlist-entries
      { user: user, content-id: content-id }
      {
        content-type: content-type,
        added-at: stacks-block-height,
        view-attempts: u0,
        last-attempt-at: u0,
        watched: false,
        watched-at: u0,
        decay-score: u0,
        priority: u100
      }
    )

    ;; Update user statistics
    (let
      (
        (user-stats (default-to
          { total-items: u0, items-watched: u0, items-removed: u0, avg-decay-score: u0, avg-time-to-watch: u0, last-activity: u0 }
          (map-get? user-watchlist-stats user)
        ))
      )
      (map-set user-watchlist-stats user
        {
          total-items: (+ (get total-items user-stats) u1),
          items-watched: (get items-watched user-stats),
          items-removed: (get items-removed user-stats),
          avg-decay-score: (get avg-decay-score user-stats),
          avg-time-to-watch: (get avg-time-to-watch user-stats),
          last-activity: stacks-block-height
        }
      )
    )

    ;; Update global statistics
    (var-set total-watchlist-items (+ (var-get total-watchlist-items) u1))

    ;; Update content type stats
    (update-content-type-stats content-type false u0)

    (ok true)
  )
)

;; Record a view attempt (user browsed but didn't watch)
(define-public (record-view-attempt (content-id (string-ascii 100)))
  (let
    (
      (user tx-sender)
      (entry (unwrap! (map-get? watchlist-entries { user: user, content-id: content-id }) ERR-ITEM-NOT-FOUND))
      (new-attempts (+ (get view-attempts entry) u1))
      (new-decay-score (calculate-decay-score (get added-at entry) new-attempts (get content-type entry)))
    )
    ;; Update entry with new attempt
    (map-set watchlist-entries
      { user: user, content-id: content-id }
      {
        content-type: (get content-type entry),
        added-at: (get added-at entry),
        view-attempts: new-attempts,
        last-attempt-at: stacks-block-height,
        watched: (get watched entry),
        watched-at: (get watched-at entry),
        decay-score: new-decay-score,
        priority: (get priority entry)
      }
    )

    ;; Store decay history snapshot
    (map-set decay-history
      { user: user, content-id: content-id, timestamp: stacks-block-height }
      {
        decay-score: new-decay-score,
        view-attempts: new-attempts
      }
    )

    (ok new-decay-score)
  )
)

;; Mark item as watched
(define-public (mark-as-watched (content-id (string-ascii 100)))
  (let
    (
      (user tx-sender)
      (entry (unwrap! (map-get? watchlist-entries { user: user, content-id: content-id }) ERR-ITEM-NOT-FOUND))
      (time-to-watch (- stacks-block-height (get added-at entry)))
    )
    ;; Update entry as watched
    (map-set watchlist-entries
      { user: user, content-id: content-id }
      {
        content-type: (get content-type entry),
        added-at: (get added-at entry),
        view-attempts: (get view-attempts entry),
        last-attempt-at: (get last-attempt-at entry),
        watched: true,
        watched-at: stacks-block-height,
        decay-score: u0,
        priority: u0
      }
    )

    ;; Update user statistics
    (let
      (
        (user-stats (unwrap! (map-get? user-watchlist-stats user) ERR-ITEM-NOT-FOUND))
        (new-items-watched (+ (get items-watched user-stats) u1))
        (new-avg-time (/ (+ (* (get avg-time-to-watch user-stats) (get items-watched user-stats)) time-to-watch) new-items-watched))
      )
      (map-set user-watchlist-stats user
        {
          total-items: (get total-items user-stats),
          items-watched: new-items-watched,
          items-removed: (get items-removed user-stats),
          avg-decay-score: (get avg-decay-score user-stats),
          avg-time-to-watch: new-avg-time,
          last-activity: stacks-block-height
        }
      )
    )

    ;; Update global statistics
    (var-set total-items-watched (+ (var-get total-items-watched) u1))
    (var-set avg-time-to-watch time-to-watch)

    ;; Update content type stats
    (update-content-type-stats (get content-type entry) true time-to-watch)

    (ok time-to-watch)
  )
)

;; Remove item from watchlist
(define-public (remove-from-watchlist (content-id (string-ascii 100)))
  (let
    (
      (user tx-sender)
      (entry (unwrap! (map-get? watchlist-entries { user: user, content-id: content-id }) ERR-ITEM-NOT-FOUND))
    )
    ;; Delete entry
    (map-delete watchlist-entries { user: user, content-id: content-id })

    ;; Update user statistics
    (let
      (
        (user-stats (unwrap! (map-get? user-watchlist-stats user) ERR-ITEM-NOT-FOUND))
      )
      (map-set user-watchlist-stats user
        {
          total-items: (get total-items user-stats),
          items-watched: (get items-watched user-stats),
          items-removed: (+ (get items-removed user-stats) u1),
          avg-decay-score: (get avg-decay-score user-stats),
          avg-time-to-watch: (get avg-time-to-watch user-stats),
          last-activity: stacks-block-height
        }
      )
    )

    ;; Update global statistics
    (var-set total-items-removed (+ (var-get total-items-removed) u1))

    (ok true)
  )
)

;; ============================================
;; Read-Only Functions
;; ============================================

;; Get watchlist entry details
(define-read-only (get-watchlist-entry (user principal) (content-id (string-ascii 100)))
  (ok (map-get? watchlist-entries { user: user, content-id: content-id }))
)

;; Get current decay score for an item
(define-read-only (get-decay-score (user principal) (content-id (string-ascii 100)))
  (match (map-get? watchlist-entries { user: user, content-id: content-id })
    entry
    (ok (calculate-decay-score (get added-at entry) (get view-attempts entry) (get content-type entry)))
    ERR-ITEM-NOT-FOUND
  )
)

;; Get user watchlist statistics
(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-watchlist-stats user))
)

;; Get content type statistics
(define-read-only (get-content-type-stats (content-type (string-ascii 20)))
  (ok (map-get? content-type-stats content-type))
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-watchlist-items: (var-get total-watchlist-items),
    total-items-watched: (var-get total-items-watched),
    total-items-removed: (var-get total-items-removed),
    avg-time-to-watch: (var-get avg-time-to-watch)
  })
)

;; Check if item should be recommended for removal (high decay score)
(define-read-only (should-remove (user principal) (content-id (string-ascii 100)))
  (match (map-get? watchlist-entries { user: user, content-id: content-id })
    entry
    (let
      (
        (current-decay (calculate-decay-score (get added-at entry) (get view-attempts entry) (get content-type entry)))
      )
      (ok (> current-decay u50000)) ;; Recommend removal if decay > 50000
    )
    ERR-ITEM-NOT-FOUND
  )
)

;; Get watch probability (inverse of decay score)
(define-read-only (get-watch-probability (user principal) (content-id (string-ascii 100)))
  (match (map-get? watchlist-entries { user: user, content-id: content-id })
    entry
    (let
      (
        (current-decay (calculate-decay-score (get added-at entry) (get view-attempts entry) (get content-type entry)))
        (probability (if (is-eq current-decay u0)
          u100
          (/ (* u100 MAX-DECAY-SCORE) (+ current-decay u1))
        ))
      )
      (ok probability)
    )
    ERR-ITEM-NOT-FOUND
  )
)

;; Get decay history for an item
(define-read-only (get-decay-history (user principal) (content-id (string-ascii 100)) (timestamp uint))
  (ok (map-get? decay-history { user: user, content-id: content-id, timestamp: timestamp }))
)

