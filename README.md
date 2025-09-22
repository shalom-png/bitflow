# BitFlow - Continuous Payment Streaming Protocol

---

## Overview

**BitFlow** is a decentralized **payment streaming protocol** designed for the Stacks blockchain (Bitcoin Layer 2).
It enables **continuous, programmable money flows**, allowing **real-time, block-by-block STX transfers** without relying on intermediaries.

This protocol is optimized for use cases such as:

* **Salaries & Payroll** – Employees earn every block, not every two weeks.
* **Subscriptions** – Block-based micropayments for streaming, SaaS, or memberships.
* **Vesting Schedules** – Tokens or STX distributed gradually over a timeframe.
* **Grants & Incentives** – Automated, trustless disbursement of funds.

With **enterprise-grade security**, the protocol incorporates cryptographic authorization, multi-party agreement for modifications, and automatic on-chain enforcement.

---

## Key Features

* **Real-Time Streaming** – Funds are unlocked on a per-block basis.
* **Escrow Security** – Sender deposits upfront balance into contract escrow.
* **Programmable Payment Rates** – Define custom `payment-per-block`.
* **Fund Management** – Add funds mid-stream or reclaim unused funds.
* **Recipient Autonomy** – Recipients withdraw earned balance at will.
* **Dual-Party Governance** – Any modification requires co-signed authorization.
* **Cryptographic Integrity** – Uses SHA256 hashing and secp256k1 signature recovery for verifiable authorization.

---

## Contract Architecture

The BitFlow protocol is composed of **five core modules**:

1. **Stream Lifecycle Management**

   * `create-stream` – Initializes new payment streams.
   * `add-funds` – Refuels existing streams.
   * `modify-stream-terms` – Adjusts stream terms with co-signed authorization.

2. **Balance Calculation**

   * `calculate-active-blocks` – Determines blocks elapsed in stream timeframe.
   * `get-available-balance` – Computes available balances for sender/recipient.

3. **Withdrawal & Reclaim**

   * `claim-payment` – Recipients withdraw earned funds.
   * `reclaim-excess` – Senders recover unused funds after stream ends.

4. **Cryptographic Authorization**

   * `generate-update-hash` – Generates a signed hash for modification requests.
   * `verify-authorization` – Verifies secp256k1 signatures for update permissions.

5. **Read-Only Queries**

   * `get-stream-info` – Retrieves complete stream data.
   * `get-latest-stream-id` – Returns the latest registered stream ID.
   * `is-stream-active` – Checks if a stream is active in the current block.

---

## Data Model

### Stream Storage

Each stream is uniquely identified and persisted in the `streams` map:

```clarity
{
  sender: principal,
  recipient: principal,
  balance: uint,
  withdrawn-balance: uint,
  payment-per-block: uint,
  timeframe: (tuple (start-block uint) (stop-block uint))
}
```

* **sender** – Principal funding the stream.
* **recipient** – Principal receiving the streamed funds.
* **balance** – Locked STX escrowed into the stream.
* **withdrawn-balance** – Amount already claimed by recipient.
* **payment-per-block** – Flow rate of STX released each block.
* **timeframe** – Start and stop block range of the stream.

---

## System Flow

1. **Stream Creation**

   * Sender deposits an upfront balance (`initial-balance`) into escrow.
   * Contract validates payment rate and timeframe.
   * Stream is recorded with unique ID.

2. **Streaming Phase**

   * With each block, STX entitlement increases by `payment-per-block`.
   * Recipient’s withdrawable balance = `total-streamed - withdrawn-balance`.
   * Sender’s reclaimable balance = `balance - total-streamed`.

3. **Withdrawal & Reclaim**

   * Recipient calls `claim-payment` to withdraw accrued balance.
   * After `stop-block`, sender calls `reclaim-excess` to recover unused funds.

4. **Modification (Optional)**

   * Either party proposes updated terms.
   * Other party provides a valid secp256k1 signature over the change hash.
   * Contract enforces dual-party authorization before applying updates.

---

## Security Model

* **Escrowed Transfers** – STX is locked in the contract, preventing double-spending.
* **Authorization Layer** – Only sender/recipient can interact with their stream.
* **Multi-Party Updates** – Stream terms cannot be changed unilaterally.
* **Signature Verification** – Prevents forged update attempts.
* **Replay Protection** – Update hashes tie modifications to specific stream data.

---

## Example Usage

### 1. Create Stream

```clarity
(contract-call? .bitflow create-stream
   'SP123...  ;; recipient
   u1000000   ;; initial balance
   (tuple (start-block u15000) (stop-block u20000))
   u100       ;; payment per block
)
```

### 2. Recipient Withdraws Funds

```clarity
(contract-call? .bitflow claim-payment u0)
```

### 3. Sender Reclaims Excess After Stream Ends

```clarity
(contract-call? .bitflow reclaim-excess u0)
```

---

## Deployment Notes

* Requires **STX token transfers** into escrow on stream creation and refuel.
* Stream IDs auto-increment via `latest-stream-id`.
* Designed for **Stacks mainnet**, but also testable on **testnet** for iteration.

---

## Conclusion

**BitFlow** introduces **real-time programmable finance** on Bitcoin Layer 2.
By blending escrow security, cryptographic authorization, and block-level automation, it enables next-generation financial applications—from **streaming salaries** to **subscription micropayments**—in a decentralized, trust-minimized way.
