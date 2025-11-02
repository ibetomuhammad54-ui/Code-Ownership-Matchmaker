;; rotation-roulette.clar
;; Spreads on-call love fairly and predictably
;; Manages rotation schedules and ensures equitable distribution of on-call duties

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-invalid-schedule (err u201))
(define-constant err-invalid-participant (err u202))
(define-constant err-schedule-not-found (err u203))
(define-constant err-already-in-rotation (err u204))
(define-constant err-not-in-rotation (err u205))
(define-constant err-invalid-duration (err u206))
(define-constant err-unauthorized (err u207))

;; Data Variables
(define-data-var total-schedules uint u0)
(define-data-var total-rotations uint u0)
(define-data-var default-rotation-duration uint u1008) ;; ~1 week in blocks (assuming 10 min blocks)

;; Data Maps

;; Track rotation schedules
;; Key: schedule-id
;; Value: schedule details
(define-map schedules
  uint
  {
    name: (string-ascii 64),
    rotation-duration: uint,
    total-participants: uint,
    current-index: uint,
    created-at: uint,
    is-active: bool,
    total-rotations: uint
  }
)

;; Track participants in each schedule
;; Key: {schedule-id, participant-index}
;; Value: participant principal
(define-map schedule-participants
  {schedule-id: uint, participant-index: uint}
  principal
)

;; Track participant membership in schedules
;; Key: {schedule-id, participant}
;; Value: {participant-index, times-on-call, last-rotation-start}
(define-map participant-membership
  {schedule-id: uint, participant: principal}
  {participant-index: uint, times-on-call: uint, last-rotation-start: uint}
)

;; Track current on-call assignments
;; Key: schedule-id
;; Value: {current-assignee, rotation-start-block, rotation-end-block}
(define-map current-assignments
  uint
  {current-assignee: principal, rotation-start-block: uint, rotation-end-block: uint}
)

;; Track rotation history
;; Key: {schedule-id, rotation-number}
;; Value: {assignee, start-block, end-block, completed}
(define-map rotation-history
  {schedule-id: uint, rotation-number: uint}
  {assignee: principal, start-block: uint, end-block: uint, completed: bool}
)

;; Track participant statistics
;; Key: participant principal
;; Value: {total-schedules: uint, total-rotations: uint, last-active: uint}
(define-map participant-stats
  principal
  {total-schedules: uint, total-rotations: uint, last-active: uint}
)

;; Read-only functions

(define-read-only (get-schedule (schedule-id uint))
  (ok (map-get? schedules schedule-id))
)

(define-read-only (get-participant (schedule-id uint) (participant-index uint))
  (ok (map-get? schedule-participants {schedule-id: schedule-id, participant-index: participant-index}))
)

(define-read-only (get-participant-membership (schedule-id uint) (participant principal))
  (ok (map-get? participant-membership {schedule-id: schedule-id, participant: participant}))
)

(define-read-only (get-current-assignment (schedule-id uint))
  (ok (map-get? current-assignments schedule-id))
)

(define-read-only (get-rotation-history-entry (schedule-id uint) (rotation-number uint))
  (ok (map-get? rotation-history {schedule-id: schedule-id, rotation-number: rotation-number}))
)

(define-read-only (get-participant-stats (participant principal))
  (ok (map-get? participant-stats participant))
)

(define-read-only (get-total-schedules)
  (ok (var-get total-schedules))
)

(define-read-only (get-total-rotations)
  (ok (var-get total-rotations))
)

(define-read-only (get-default-rotation-duration)
  (ok (var-get default-rotation-duration))
)

;; Check if rotation needs to advance
(define-read-only (should-advance-rotation (schedule-id uint))
  (let (
    (assignment (map-get? current-assignments schedule-id))
  )
    (match assignment
      current-assignment
      (ok (>= stacks-block-height (get rotation-end-block current-assignment)))
      (ok false)
    )
  )
)

;; Public functions

;; Create a new rotation schedule
(define-public (create-schedule (name (string-ascii 64)) (rotation-duration uint))
  (let (
    (schedule-id (var-get total-schedules))
  )
    ;; Validate input
    (asserts! (> rotation-duration u0) err-invalid-duration)
    (asserts! (> (len name) u0) err-invalid-schedule)
    
    ;; Create schedule
    (map-set schedules schedule-id
      {
        name: name,
        rotation-duration: rotation-duration,
        total-participants: u0,
        current-index: u0,
        created-at: stacks-block-height,
        is-active: false,
        total-rotations: u0
      }
    )
    
    ;; Increment schedule counter
    (var-set total-schedules (+ schedule-id u1))
    
    (ok schedule-id)
  )
)

;; Add a participant to a rotation schedule
(define-public (add-participant (schedule-id uint) (participant principal))
  (let (
    (schedule-data (unwrap! (map-get? schedules schedule-id) err-schedule-not-found))
    (participant-index (get total-participants schedule-data))
    (existing-membership (map-get? participant-membership {schedule-id: schedule-id, participant: participant}))
  )
    ;; Check participant not already in rotation
    (asserts! (is-none existing-membership) err-already-in-rotation)
    
    ;; Add participant to schedule
    (map-set schedule-participants
      {schedule-id: schedule-id, participant-index: participant-index}
      participant
    )
    
    ;; Track membership
    (map-set participant-membership
      {schedule-id: schedule-id, participant: participant}
      {
        participant-index: participant-index,
        times-on-call: u0,
        last-rotation-start: u0
      }
    )
    
    ;; Update schedule
    (map-set schedules schedule-id
      (merge schedule-data {total-participants: (+ participant-index u1)})
    )
    
    ;; Update participant stats
    (let (
      (stats (default-to
        {total-schedules: u0, total-rotations: u0, last-active: u0}
        (map-get? participant-stats participant)
      ))
    )
      (map-set participant-stats participant
        {
          total-schedules: (+ (get total-schedules stats) u1),
          total-rotations: (get total-rotations stats),
          last-active: stacks-block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Start a rotation schedule
(define-public (start-schedule (schedule-id uint))
  (let (
    (schedule-data (unwrap! (map-get? schedules schedule-id) err-schedule-not-found))
    (first-participant (unwrap! (map-get? schedule-participants {schedule-id: schedule-id, participant-index: u0}) err-invalid-schedule))
  )
    ;; Validate has participants
    (asserts! (> (get total-participants schedule-data) u0) err-invalid-schedule)
    
    ;; Activate schedule
    (map-set schedules schedule-id
      (merge schedule-data {is-active: true})
    )
    
    ;; Set first assignment
    (map-set current-assignments schedule-id
      {
        current-assignee: first-participant,
        rotation-start-block: stacks-block-height,
        rotation-end-block: (+ stacks-block-height (get rotation-duration schedule-data))
      }
    )
    
    ;; Record in history
    (map-set rotation-history
      {schedule-id: schedule-id, rotation-number: u0}
      {
        assignee: first-participant,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height (get rotation-duration schedule-data)),
        completed: false
      }
    )
    
    ;; Update participant membership
    (let (
      (membership (unwrap! (map-get? participant-membership {schedule-id: schedule-id, participant: first-participant}) err-not-in-rotation))
    )
      (map-set participant-membership
        {schedule-id: schedule-id, participant: first-participant}
        (merge membership {times-on-call: u1, last-rotation-start: stacks-block-height})
      )
    )
    
    (ok true)
  )
)

;; Advance to next person in rotation
(define-public (advance-rotation (schedule-id uint))
  (let (
    (schedule-data (unwrap! (map-get? schedules schedule-id) err-schedule-not-found))
    (assignment (unwrap! (map-get? current-assignments schedule-id) err-invalid-schedule))
    (should-advance (>= stacks-block-height (get rotation-end-block assignment)))
    (next-index (mod (+ (get current-index schedule-data) u1) (get total-participants schedule-data)))
    (assignee (unwrap! (map-get? schedule-participants {schedule-id: schedule-id, participant-index: next-index}) err-invalid-schedule))
    (rotation-num (get total-rotations schedule-data))
  )
    ;; Validate it's time to advance
    (asserts! should-advance err-invalid-schedule)
    
    ;; Mark previous rotation as completed
    (map-set rotation-history
      {schedule-id: schedule-id, rotation-number: rotation-num}
      (merge (unwrap-panic (map-get? rotation-history {schedule-id: schedule-id, rotation-number: rotation-num}))
             {completed: true})
    )
    
    ;; Update schedule
    (map-set schedules schedule-id
      (merge schedule-data
        {
          current-index: next-index,
          total-rotations: (+ rotation-num u1)
        }
      )
    )
    
    ;; Set current assignment
    (map-set current-assignments schedule-id
      {
        current-assignee: assignee,
        rotation-start-block: stacks-block-height,
        rotation-end-block: (+ stacks-block-height (get rotation-duration schedule-data))
      }
    )
    
    ;; Record new rotation in history
    (map-set rotation-history
      {schedule-id: schedule-id, rotation-number: (+ rotation-num u1)}
      {
        assignee: assignee,
        start-block: stacks-block-height,
        end-block: (+ stacks-block-height (get rotation-duration schedule-data)),
        completed: false
      }
    )
    
    ;; Update participant stats
    (let (
      (membership (unwrap! (map-get? participant-membership {schedule-id: schedule-id, participant: assignee}) err-not-in-rotation))
      (stats (default-to
        {total-schedules: u0, total-rotations: u0, last-active: u0}
        (map-get? participant-stats assignee)
      ))
    )
      (map-set participant-membership
        {schedule-id: schedule-id, participant: assignee}
        (merge membership
          {
            times-on-call: (+ (get times-on-call membership) u1),
            last-rotation-start: stacks-block-height
          }
        )
      )
      
      (map-set participant-stats assignee
        (merge stats
          {
            total-rotations: (+ (get total-rotations stats) u1),
            last-active: stacks-block-height
          }
        )
      )
    )
    
    ;; Update global counter
    (var-set total-rotations (+ (var-get total-rotations) u1))
    
    (ok true)
  )
)

;; Pause a rotation schedule
(define-public (pause-schedule (schedule-id uint))
  (let (
    (schedule-data (unwrap! (map-get? schedules schedule-id) err-schedule-not-found))
  )
    (map-set schedules schedule-id
      (merge schedule-data {is-active: false})
    )
    (ok true)
  )
)

;; Update default rotation duration (owner only)
(define-public (update-default-duration (new-duration uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-duration u0) err-invalid-duration)
    
    (var-set default-rotation-duration new-duration)
    
    (ok true)
  )
)

;; title: rotation-roulette
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

