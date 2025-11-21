# InvestorSyndicate Smart Contract

A decentralized investment syndication platform built on the Stacks blockchain that enables groups of investors to pool capital for investment opportunities.

## Overview

InvestorSyndicate allows lead investors to create investment deals and invite others to commit capital. The smart contract manages the entire lifecycle of syndicated investments, from deal creation to capital deployment or refunds.

## Features

- **Deal Creation**: Lead investors can launch investment opportunities with customizable parameters
- **Capital Commitments**: Investors can commit STX tokens to active deals
- **Time-Bound Windows**: Each deal has a defined investment window
- **Target-Based Execution**: Deals execute only when capital targets are met
- **Automatic Refunds**: Failed deals allow investors to withdraw their commitments
- **Deal Management**: Lead investors can execute successful deals or terminate empty ones

## Key Concepts

### Deal Lifecycle

1. **Launch**: Lead investor creates a deal with target amount and duration
2. **Commitment Phase**: Investors commit capital during the investment window
3. **Execution or Withdrawal**:
   - If target is reached: Lead investor executes the deal and receives pooled capital
   - If target is not reached: Investors withdraw their commitments after window closes

### Roles

- **Lead Investor**: Creates and manages deals, receives capital when deals execute
- **Investor**: Commits capital to active deals
- **Contract Manager**: The address that deployed the contract (currently limited functionality)

## Smart Contract Functions

### Public Functions

#### `launch-deal`
Creates a new investment deal.

**Parameters:**
- `deal-name` (string-ascii 100): Name of the investment opportunity
- `deal-memo` (string-ascii 500): Description or memo about the deal
- `capital-target` (uint): Target amount of STX to raise
- `window-duration` (uint): Number of blocks the investment window remains open

**Returns:** `(ok deal-id)` on success

**Example:**
```clarity
(contract-call? .investor-syndicate launch-deal 
  "Series A Investment" 
  "Investment in promising DeFi startup" 
  u1000000 
  u144)
```

#### `commit-capital`
Commit STX tokens to an active deal.

**Parameters:**
- `deal-id` (uint): The ID of the deal to invest in
- `investment-amount` (uint): Amount of STX to commit (in microSTX)

**Returns:** `(ok true)` on success

**Requirements:**
- Deal must be live
- Investment window must be open
- Amount must be greater than 0

**Example:**
```clarity
(contract-call? .investor-syndicate commit-capital u0 u50000)
```

#### `execute-deal`
Execute a successful deal and transfer pooled capital to the lead investor.

**Parameters:**
- `deal-id` (uint): The ID of the deal to execute

**Returns:** `(ok true)` on success

**Requirements:**
- Must be called by the lead investor
- Investment window must be closed
- Capital target must be reached
- Deal must not have been executed already

**Example:**
```clarity
(contract-call? .investor-syndicate execute-deal u0)
```

#### `withdraw-commitment`
Withdraw committed capital from a failed deal.

**Parameters:**
- `deal-id` (uint): The ID of the deal to withdraw from

**Returns:** `(ok true)` on success

**Requirements:**
- Investment window must be closed
- Capital target must not have been reached
- Caller must have an active commitment

**Example:**
```clarity
(contract-call? .investor-syndicate withdraw-commitment u0)
```

#### `terminate-deal`
Terminate a deal with no commitments.

**Parameters:**
- `deal-id` (uint): The ID of the deal to terminate

**Returns:** `(ok true)` on success

**Requirements:**
- Must be called by the lead investor
- Deal must have zero committed capital

**Example:**
```clarity
(contract-call? .investor-syndicate terminate-deal u0)
```

### Read-Only Functions

#### `get-deal`
Retrieve complete information about a deal.

**Parameters:**
- `deal-id` (uint): The ID of the deal

**Returns:** Deal data or `none`

#### `get-commitment`
Get the total commitment amount for a specific investor in a deal.

**Parameters:**
- `deal-id` (uint): The ID of the deal
- `investor` (principal): The investor's address

**Returns:** Commitment amount (uint)

#### `get-lead-deals`
Get all deal IDs created by a specific lead investor.

**Parameters:**
- `lead` (principal): The lead investor's address

**Returns:** List of deal IDs

#### `get-deal-sequence`
Get the current deal sequence number (next deal ID).

**Returns:** Next deal ID (uint)

#### `is-window-closed`
Check if a deal's investment window has closed.

**Parameters:**
- `deal-id` (uint): The ID of the deal

**Returns:** Boolean

#### `is-target-reached`
Check if a deal has reached its capital target.

**Parameters:**
- `deal-id` (uint): The ID of the deal

**Returns:** Boolean

## Data Structures

### Deal
```clarity
{
  lead-investor: principal,        // Address of the deal creator
  deal-name: (string-ascii 100),   // Name of the investment
  deal-memo: (string-ascii 500),   // Description/details
  capital-target: uint,             // Target amount to raise
  investment-window: uint,          // Block height when window closes
  total-committed: uint,            // Current total committed capital
  executed: bool,                   // Whether deal has been executed
  live: bool                        // Whether deal is active
}
```

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u400 | `err-manager-only` | Action restricted to contract manager |
| u401 | `err-deal-missing` | Deal does not exist or is inactive |
| u402 | `err-deal-duplicate` | Deal already exists (unused) |
| u403 | `err-window-closed` | Investment window has closed |
| u404 | `err-window-open` | Investment window is still open |
| u405 | `err-target-not-reached` | Capital target not met |
| u406 | `err-target-reached` | Capital target already reached |
| u407 | `err-invalid-investment` | Investment amount invalid |
| u408 | `err-no-investment-found` | No commitment found for investor |
| u409 | `err-payment-failed` | Transfer failed (unused) |
| u410 | `err-parameter-error` | Invalid parameters provided |

## Usage Examples

### Creating and Funding a Deal

```clarity
;; Lead investor creates a deal
(contract-call? .investor-syndicate launch-deal 
  "Real Estate Deal #1"
  "Commercial property acquisition in downtown area"
  u5000000  ;; 5 STX target
  u1440)    ;; ~10 day window (assuming 10 min blocks)

;; Investor 1 commits capital
(contract-call? .investor-syndicate commit-capital u0 u2000000)

;; Investor 2 commits capital
(contract-call? .investor-syndicate commit-capital u0 u3000000)

;; After window closes and target is reached, lead executes
(contract-call? .investor-syndicate execute-deal u0)
```

### Failed Deal with Withdrawals

```clarity
;; Lead creates deal
(contract-call? .investor-syndicate launch-deal 
  "Startup Investment"
  "Early stage SaaS company"
  u10000000  ;; 10 STX target
  u1440)

;; Only partial funding
(contract-call? .investor-syndicate commit-capital u0 u3000000)

;; After window closes, investors withdraw
(contract-call? .investor-syndicate withdraw-commitment u0)
```

## Security Considerations

1. **Capital Custody**: The contract holds committed capital in escrow until execution or withdrawal
2. **Access Control**: Only lead investors can execute their own deals
3. **Time Locks**: Investment windows prevent premature execution
4. **Target Requirements**: Deals only execute when fully funded
5. **Withdrawal Safety**: Failed deals allow full capital recovery

## Limitations

- Maximum 100 deals per lead investor (list size limit)
- Deal names limited to 100 characters
- Deal memos limited to 500 characters
- No partial withdrawals (all-or-nothing)
- No deal cancellation after commitments are made
- No modification of deal parameters after creation

## Development

### Prerequisites
- Stacks blockchain development environment
- Clarity CLI tools

### Testing
Test the contract thoroughly before deploying to mainnet:
- Test deal creation with various parameters
- Test commitment edge cases (zero amounts, duplicate commits)
- Test execution conditions (timing, target thresholds)
- Test withdrawal scenarios

### Deployment
Deploy using Stacks CLI or your preferred deployment tool. Note that the `contract-manager` is set to the deployer address.