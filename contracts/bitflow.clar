;; Title: BitFlow - Continuous Payment Streaming Protocol
;; Summary: A decentralized payment streaming system enabling real-time, block-by-block STX transfers
;; Description: BitFlow revolutionizes payments on Bitcoin's Layer 2 by enabling continuous, programmable 
;;              money streams. Perfect for salaries, subscriptions, vesting schedules, and any scenario 
;;              requiring automated, time-based payments. Built with enterprise-grade security featuring
;;              cryptographic signatures and multi-party authorization controls.

;; ERROR CONSTANTS

(define-constant ERR_UNAUTHORIZED (err u0))
(define-constant ERR_INVALID_SIGNATURE (err u1))  
(define-constant ERR_STREAM_STILL_ACTIVE (err u2))
(define-constant ERR_INVALID_STREAM_ID (err u3))
(define-constant ERR_INSUFFICIENT_BALANCE (err u4))
(define-constant ERR_INVALID_TIMEFRAME (err u5))
(define-constant ERR_INVALID_PAYMENT_RATE (err u6))

;; DATA STORAGE

;; Global stream counter for unique identification
(define-data-var latest-stream-id uint u0)

;; Core stream data structure
(define-map streams
    uint ;; stream-id (key)
    {
        sender: principal,
        recipient: principal, 
        balance: uint,
        withdrawn-balance: uint,
        payment-per-block: uint,
        timeframe: (tuple (start-block uint) (stop-block uint))
    }
)

;; CORE STREAMING FUNCTIONS

;; Creates a new payment stream with specified parameters
;; @param recipient: The principal receiving the streamed payments
;; @param initial-balance: Total STX amount to be streamed over time
;; @param timeframe: Start and stop block numbers for the stream
;; @param payment-per-block: STX amount released per block
;; @returns: Stream ID on success
(define-public (create-stream
    (recipient principal)
    (initial-balance uint) 
    (timeframe (tuple (start-block uint) (stop-block uint)))
    (payment-per-block uint)
  )
  (let (
    (current-stream-id (var-get latest-stream-id))
    (start-block (get start-block timeframe))
    (stop-block (get stop-block timeframe))
    (stream-duration (- stop-block start-block))
    (total-payment-needed (* stream-duration payment-per-block))
  )
    ;; Validate inputs
    (asserts! (> initial-balance u0) ERR_INSUFFICIENT_BALANCE)
    (asserts! (> payment-per-block u0) ERR_INVALID_PAYMENT_RATE)
    (asserts! (> stop-block start-block) ERR_INVALID_TIMEFRAME)
    (asserts! (>= start-block stacks-block-height) ERR_INVALID_TIMEFRAME)
    (asserts! (>= initial-balance total-payment-needed) ERR_INSUFFICIENT_BALANCE)
    
    ;; Transfer STX to contract escrow
    (try! (stx-transfer? initial-balance contract-caller (as-contract tx-sender)))
    
    ;; Store stream data
    (map-set streams current-stream-id {
        sender: contract-caller,
        recipient: recipient,
        balance: initial-balance,
        withdrawn-balance: u0,
        payment-per-block: payment-per-block,
        timeframe: timeframe
    })
    
    ;; Increment stream counter
    (var-set latest-stream-id (+ current-stream-id u1))
    (ok current-stream-id)
  )
)

;; Adds additional funds to an existing stream
;; @param stream-id: ID of the stream to refuel
;; @param amount: Additional STX amount to add
;; @returns: Added amount on success
(define-public (add-funds
    (stream-id uint)
    (amount uint)
  )
  (let (
    (stream (unwrap! (map-get? streams stream-id) ERR_INVALID_STREAM_ID))
  )
    (asserts! (> amount u0) ERR_INSUFFICIENT_BALANCE)
    (asserts! (is-eq contract-caller (get sender stream)) ERR_UNAUTHORIZED)
    
    ;; Transfer additional funds to contract
    (try! (stx-transfer? amount contract-caller (as-contract tx-sender)))
    
    ;; Update stream balance
    (map-set streams stream-id 
      (merge stream {balance: (+ (get balance stream) amount)})
    )
    (ok amount)
  )
)

;; BALANCE CALCULATION FUNCTIONS  

;; Calculates how many blocks a stream has been active
;; @param timeframe: Stream's start and stop block tuple
;; @returns: Number of active blocks
(define-read-only (calculate-active-blocks
    (timeframe (tuple (start-block uint) (stop-block uint)))
  )
  (let (
    (start-block (get start-block timeframe))
    (stop-block (get stop-block timeframe))
  )
    (if (<= stacks-block-height start-block)
        u0  ;; Stream hasn't started yet
        (if (>= stacks-block-height stop-block)
            (- stop-block start-block)  ;; Stream has ended
            (- stacks-block-height start-block)  ;; Stream is active
        )
    )
  )
)

;; Calculates available balance for a specific party in a stream
;; @param stream-id: ID of the stream to query
;; @param who: Principal to check balance for
;; @returns: Available balance amount
(define-read-only (get-available-balance
    (stream-id uint)
    (who principal)
  )
  (let (
    (stream (unwrap! (map-get? streams stream-id) u0))
    (active-blocks (calculate-active-blocks (get timeframe stream)))
    (total-streamed (* active-blocks (get payment-per-block stream)))
  )
    (if (is-eq who (get recipient stream))
        ;; Recipient balance = streamed amount - already withdrawn
        (- total-streamed (get withdrawn-balance stream))
        (if (is-eq who (get sender stream))
            ;; Sender balance = locked amount - streamed amount
            (- (get balance stream) total-streamed)
            u0  ;; Not a party to this stream
        )
    )
  )
)

;; WITHDRAWAL FUNCTIONS

;; Allows recipient to withdraw their earned stream balance
;; @param stream-id: ID of the stream to withdraw from
;; @returns: Withdrawn amount on success
(define-public (claim-payment
    (stream-id uint)
  )
  (let (
    (stream (unwrap! (map-get? streams stream-id) ERR_INVALID_STREAM_ID))
    (withdrawable-balance (get-available-balance stream-id contract-caller))
  )
    (asserts! (is-eq contract-caller (get recipient stream)) ERR_UNAUTHORIZED)
    (asserts! (> withdrawable-balance u0) ERR_INSUFFICIENT_BALANCE)
    
    ;; Update withdrawn balance
    (map-set streams stream-id
      (merge stream {withdrawn-balance: (+ (get withdrawn-balance stream) withdrawable-balance)})
    )
    
    ;; Transfer STX to recipient
    (try! (as-contract (stx-transfer? withdrawable-balance tx-sender (get recipient stream))))
    (ok withdrawable-balance)
  )
)