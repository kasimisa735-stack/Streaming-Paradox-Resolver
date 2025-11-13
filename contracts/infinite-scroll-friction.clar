;; title: infinite-scroll-friction
;; version: 1.0.0
;; summary: Quantifies menu browsing paralysis in streaming platforms
;; description: This contract tracks and analyzes the friction users experience
;;              when browsing content menus, measuring the time spent browsing
;;              versus actual watching time to quantify decision paralysis.

;; ============================================
;; Constants
;; ============================================

;; Error codes
(define-constant ERR-UNAUTHORIZED (err u100))
(define-constant ERR-INVALID-INPUT (err u101))
(define-constant ERR-SESSION-NOT-FOUND (err u102))
(define-constant ERR-OVERFLOW (err u103))
(define-constant ERR-ZERO-WATCH-TIME (err u104))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Maximum values for validation
(define-constant MAX-BROWSE-TIME u86400000) ;; 24 hours in milliseconds
(define-constant MAX-ITEMS-VIEWED u10000)
(define-constant MAX-WATCH-TIME u86400000) ;; 24 hours in milliseconds
(define-constant FRICTION-SCALE-FACTOR u1000) ;; Scale factor for friction scores

;; ============================================
;; Data Variables
;; ============================================

;; Global statistics
(define-data-var total-sessions uint u0)
(define-data-var total-browse-time uint u0)
(define-data-var total-watch-time uint u0)
(define-data-var total-items-viewed uint u0)

;; ============================================
;; Data Maps
;; ============================================

;; User session data - maps user principal to their latest session
(define-map user-sessions
  principal
  {
    browse-time: uint,
    items-viewed: uint,
    watch-time: uint,
    friction-score: uint,
    timestamp: uint,
    session-count: uint
  }
)

;; Historical session records - maps (user, session-id) to session data
(define-map session-history
  { user: principal, session-id: uint }
  {
    browse-time: uint,
    items-viewed: uint,
    watch-time: uint,
    friction-score: uint,
    timestamp: uint
  }
)

;; User cumulative statistics
(define-map user-stats
  principal
  {
    total-sessions: uint,
    total-browse-time: uint,
    total-watch-time: uint,
    total-items-viewed: uint,
    avg-friction-score: uint,
    last-session-time: uint
  }
)

;; Daily aggregate friction scores
(define-map daily-friction
  { date: uint }
  {
    total-friction: uint,
    session-count: uint,
    avg-friction: uint
  }
)

;; ============================================
;; Private Functions
;; ============================================

;; Calculate friction score based on browse time, items viewed, and watch time
;; Formula: (browse-time * items-viewed) / (watch-time + 1) * scale-factor / 1000
(define-private (calculate-friction-score (browse-time uint) (items-viewed uint) (watch-time uint))
  (let
    (
      (numerator (* browse-time items-viewed))
      (denominator (+ watch-time u1))
      (raw-score (/ numerator denominator))
      (scaled-score (/ (* raw-score FRICTION-SCALE-FACTOR) u1000))
    )
    ;; Return minimum of scaled score or max uint to prevent overflow
    (if (> scaled-score u1000000)
      u1000000
      scaled-score
    )
  )
)

;; Get current day timestamp (block height can be used as proxy)
(define-private (get-current-day)
  (/ stacks-block-height u144) ;; Approximately 144 blocks per day
)

;; Update daily friction aggregates
(define-private (update-daily-friction (friction-score uint))
  (let
    (
      (today (get-current-day))
      (current-data (default-to 
        { total-friction: u0, session-count: u0, avg-friction: u0 }
        (map-get? daily-friction { date: today })
      ))
      (new-total-friction (+ (get total-friction current-data) friction-score))
      (new-session-count (+ (get session-count current-data) u1))
      (new-avg-friction (/ new-total-friction new-session-count))
    )
    (map-set daily-friction
      { date: today }
      {
        total-friction: new-total-friction,
        session-count: new-session-count,
        avg-friction: new-avg-friction
      }
    )
  )
)

;; ============================================
;; Public Functions
;; ============================================

;; Record a new browsing session
(define-public (record-session (browse-time uint) (items-viewed uint) (watch-time uint))
  (let
    (
      (user tx-sender)
      (friction-score (calculate-friction-score browse-time items-viewed watch-time))
      (current-stats (default-to
        {
          total-sessions: u0,
          total-browse-time: u0,
          total-watch-time: u0,
          total-items-viewed: u0,
          avg-friction-score: u0,
          last-session-time: u0
        }
        (map-get? user-stats user)
      ))
      (new-total-sessions (+ (get total-sessions current-stats) u1))
      (new-total-browse (+ (get total-browse-time current-stats) browse-time))
      (new-total-watch (+ (get total-watch-time current-stats) watch-time))
      (new-total-items (+ (get total-items-viewed current-stats) items-viewed))
      (new-avg-friction (/ (+ (* (get avg-friction-score current-stats) (get total-sessions current-stats)) friction-score) new-total-sessions))
    )
    ;; Validate inputs
    (asserts! (and (> browse-time u0) (<= browse-time MAX-BROWSE-TIME)) ERR-INVALID-INPUT)
    (asserts! (and (> items-viewed u0) (<= items-viewed MAX-ITEMS-VIEWED)) ERR-INVALID-INPUT)
    (asserts! (<= watch-time MAX-WATCH-TIME) ERR-INVALID-INPUT)

    ;; Update user's latest session
    (map-set user-sessions user
      {
        browse-time: browse-time,
        items-viewed: items-viewed,
        watch-time: watch-time,
        friction-score: friction-score,
        timestamp: stacks-block-height,
        session-count: new-total-sessions
      }
    )

    ;; Store in session history
    (map-set session-history
      { user: user, session-id: new-total-sessions }
      {
        browse-time: browse-time,
        items-viewed: items-viewed,
        watch-time: watch-time,
        friction-score: friction-score,
        timestamp: stacks-block-height
      }
    )

    ;; Update user cumulative stats
    (map-set user-stats user
      {
        total-sessions: new-total-sessions,
        total-browse-time: new-total-browse,
        total-watch-time: new-total-watch,
        total-items-viewed: new-total-items,
        avg-friction-score: new-avg-friction,
        last-session-time: stacks-block-height
      }
    )

    ;; Update global statistics
    (var-set total-sessions (+ (var-get total-sessions) u1))
    (var-set total-browse-time (+ (var-get total-browse-time) browse-time))
    (var-set total-watch-time (+ (var-get total-watch-time) watch-time))
    (var-set total-items-viewed (+ (var-get total-items-viewed) items-viewed))

    ;; Update daily friction
    (update-daily-friction friction-score)

    (ok friction-score)
  )
)

;; ============================================
;; Read-Only Functions
;; ============================================

;; Get user's latest session data
(define-read-only (get-user-session (user principal))
  (ok (map-get? user-sessions user))
)

;; Get user's cumulative statistics
(define-read-only (get-user-stats (user principal))
  (ok (map-get? user-stats user))
)

;; Get specific historical session
(define-read-only (get-session-history (user principal) (session-id uint))
  (ok (map-get? session-history { user: user, session-id: session-id }))
)

;; Get daily friction data
(define-read-only (get-daily-friction (date uint))
  (ok (map-get? daily-friction { date: date }))
)

;; Get global statistics
(define-read-only (get-global-stats)
  (ok {
    total-sessions: (var-get total-sessions),
    total-browse-time: (var-get total-browse-time),
    total-watch-time: (var-get total-watch-time),
    total-items-viewed: (var-get total-items-viewed)
  })
)

;; Calculate user's browse-to-watch ratio
(define-read-only (get-browse-watch-ratio (user principal))
  (match (map-get? user-stats user)
    stats
    (let
      (
        (total-browse (get total-browse-time stats))
        (total-watch (get total-watch-time stats))
      )
      (if (is-eq total-watch u0)
        (ok u0)
        (ok (/ (* total-browse u100) total-watch))
      )
    )
    ERR-SESSION-NOT-FOUND
  )
)

;; Get average items viewed per session for a user
(define-read-only (get-avg-items-per-session (user principal))
  (match (map-get? user-stats user)
    stats
    (let
      (
        (total-items (get total-items-viewed stats))
        (total-sess (get total-sessions stats))
      )
      (if (is-eq total-sess u0)
        (ok u0)
        (ok (/ total-items total-sess))
      )
    )
    ERR-SESSION-NOT-FOUND
  )
)

;; Get user's friction trend (comparing current to historical average)
(define-read-only (get-friction-trend (user principal))
  (match (map-get? user-sessions user)
    current-session
    (match (map-get? user-stats user)
      stats
      (ok {
        current-friction: (get friction-score current-session),
        avg-friction: (get avg-friction-score stats),
        trend: (if (> (get friction-score current-session) (get avg-friction-score stats))
          "increasing"
          "decreasing"
        )
      })
      ERR-SESSION-NOT-FOUND
    )
    ERR-SESSION-NOT-FOUND
  )
)

