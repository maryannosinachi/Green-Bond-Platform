# Decentralized Green Bond Issuance Smart Contract

## Overview

This smart contract enables the creation, management, and trading of green bonds for environmental projects on the Stacks blockchain. The contract facilitates transparent investment in eco-friendly projects while providing automated coupon payments and environmental impact tracking.

## Features

- **Bond Issuance**: Create green bonds for environmental projects
- **Investment Management**: Track investor positions and automate payments
- **Environmental Impact Verification**: Submit and verify environmental impact reports
- **Automated Coupon Payments**: Quarterly interest payments to bondholders
- **Project Verification**: Authorization system for project and impact verification
- **Principal Redemption**: Automated principal repayment at bond maturity

## Contract Constants

### Error Codes
- `ERR-UNAUTHORIZED-ACCESS (100)`: User lacks required permissions
- `ERR-BOND-NOT-FOUND (101)`: Bond ID does not exist
- `ERR-BOND-ALREADY-EXISTS (102)`: Bond already exists
- `ERR-INSUFFICIENT-FUNDS (103)`: Insufficient balance for transaction
- `ERR-BOND-NOT-ACTIVE (104)`: Bond is not in active status
- `ERR-BOND-ALREADY-MATURED (105)`: Bond has already reached maturity
- `ERR-INVESTMENT-TOO-SMALL (106)`: Investment below minimum threshold
- `ERR-PROJECT-NOT-VERIFIED (107)`: Project lacks verification
- `ERR-INVALID-MATURITY-DATE (108)`: Invalid bond duration
- `ERR-BOND-OVERSUBSCRIBED (109)`: Investment exceeds target amount
- `ERR-IMPACT-ALREADY-REPORTED (110)`: Impact report already submitted
- `ERR-INVALID-IMPACT-DATA (111)`: Invalid environmental data
- `ERR-COUPON-ALREADY-PAID (112)`: Coupon already claimed for period
- `ERR-INVALID-INPUT (113)`: Invalid function parameters
- `ERR-INVALID-BOND-ID (114)`: Bond ID out of valid range

### Validation Constants
- `MIN-INVESTMENT-AMOUNT`: 1,000,000 microSTX (1 STX minimum)
- `MAX-BOND-DURATION`: 31,536,000 seconds (1 year maximum)
- `MIN-BOND-DURATION`: 2,592,000 seconds (30 days minimum)
- `COUPON-PAYMENT-INTERVAL`: 7,776,000 seconds (90 days)
- `MAX-TARGET-AMOUNT`: 1,000,000,000,000 microSTX (1 million STX)
- `MAX-INTEREST-RATE`: 2,000 basis points (20% maximum)
- `MAX-PLATFORM-FEE`: 1,000 basis points (10% maximum)

## Data Structures

### Green Bonds
```clarity
{
  issuer: principal,
  project-name: (string-utf8 100),
  project-description: (string-utf8 500),
  target-amount: uint,
  current-amount: uint,
  interest-rate: uint,
  maturity-date: uint,
  issue-date: uint,
  bond-status: (string-ascii 20),
  project-category: (string-ascii 50),
  environmental-impact-target: uint,
  is-verified: bool
}
```

### Bond Investments
```clarity
{
  investment-amount: uint,
  investment-date: uint,
  last-coupon-claim: uint
}
```

### Impact Reports
```clarity
{
  reporter: principal,
  co2-reduction: uint,
  energy-saved: uint,
  water-saved: uint,
  report-date: uint,
  verification-status: bool
}
```

## Public Functions

### Administrative Functions

#### `add-authorized-issuer (issuer principal)`
- **Access**: Contract owner only
- **Purpose**: Authorize a principal to issue green bonds
- **Returns**: `(ok true)` on success

#### `add-authorized-verifier (verifier principal)`
- **Access**: Contract owner only
- **Purpose**: Authorize a principal to verify projects and impact reports
- **Returns**: `(ok true)` on success

#### `update-platform-fee-rate (new-rate uint)`
- **Access**: Contract owner only
- **Purpose**: Update the platform fee rate (max 10%)
- **Returns**: `(ok true)` on success

### Bond Management Functions

#### `issue-green-bond`
```clarity
(issue-green-bond 
  (project-name (string-utf8 100))
  (project-description (string-utf8 500))
  (target-amount uint)
  (interest-rate uint)
  (duration-seconds uint)
  (project-category (string-ascii 50))
  (environmental-impact-target uint))
```
- **Access**: Authorized issuers only
- **Purpose**: Create a new green bond for an environmental project
- **Returns**: Bond ID on success

#### `invest-in-bond (bond-id uint) (investment-amount uint)`
- **Access**: Any user
- **Purpose**: Invest STX in a specific green bond
- **Requirements**: Minimum 1 STX investment, bond must be active
- **Returns**: Net investment amount after platform fees

#### `verify-project (bond-id uint)`
- **Access**: Authorized verifiers only
- **Purpose**: Mark a green project as verified
- **Returns**: `(ok true)` on success

#### `mature-bond (bond-id uint)`
- **Access**: Bond issuer only
- **Purpose**: Mark bond as mature after maturity date passes
- **Returns**: `(ok true)` on success

### Investment Functions

#### `claim-coupon (bond-id uint)`
- **Access**: Bond investors only
- **Purpose**: Claim quarterly coupon payments
- **Requirements**: 90-day interval between claims
- **Returns**: Coupon amount paid

#### `redeem-principal (bond-id uint)`
- **Access**: Bond investors only
- **Purpose**: Redeem principal investment at bond maturity
- **Requirements**: Bond must be in mature status
- **Returns**: Principal amount returned

### Impact Reporting Functions

#### `submit-impact-report`
```clarity
(submit-impact-report 
  (bond-id uint) 
  (report-period uint)
  (co2-reduction uint)
  (energy-saved uint)
  (water-saved uint))
```
- **Access**: Bond issuer only
- **Purpose**: Submit environmental impact metrics
- **Returns**: `(ok true)` on success

#### `verify-impact-report (bond-id uint) (report-period uint)`
- **Access**: Authorized verifiers only
- **Purpose**: Verify submitted impact reports
- **Returns**: `(ok true)` on success

## Read-Only Functions

### `get-bond-details (bond-id uint)`
Returns complete bond information for a given bond ID.

### `get-investment-details (bond-id uint) (investor principal)`
Returns investment details for a specific investor in a bond.

### `get-impact-report (bond-id uint) (report-period uint)`
Returns environmental impact report for a specific period.

### `get-coupon-payment (bond-id uint) (payment-period uint)`
Returns coupon payment details for a specific period.

### `calculate-coupon-amount (bond-id uint) (investor principal)`
Calculates the current quarterly coupon amount for an investor.

### `is-authorized-issuer (user principal)`
Checks if a principal is authorized to issue bonds.

### `is-authorized-verifier (user principal)`
Checks if a principal is authorized to verify projects.

### `get-platform-stats`
Returns platform statistics including total bonds and investments.

## Usage Examples

### Issuing a Green Bond
```clarity
(contract-call? .green-bonds issue-green-bond
  u"Solar Farm Project"
  u"100MW solar installation reducing CO2 emissions"
  u1000000000000  ;; 1 million STX target
  u800            ;; 8% annual interest
  u31536000       ;; 1 year duration
  u"renewable-energy"
  u5000)          ;; 5000 tons CO2 reduction target
```

### Investing in a Bond
```clarity
(contract-call? .green-bonds invest-in-bond
  u1              ;; Bond ID
  u10000000)      ;; 10 STX investment
```

### Claiming Coupons
```clarity
(contract-call? .green-bonds claim-coupon u1)
```

### Submitting Impact Report
```clarity
(contract-call? .green-bonds submit-impact-report
  u1              ;; Bond ID
  u1              ;; Report period
  u1250           ;; 1250 tons CO2 reduced
  u2500000        ;; 2.5M kWh energy saved
  u0)             ;; 0 liters water saved
```

## Security Considerations

1. **Access Control**: Functions are restricted to appropriate user roles
2. **Input Validation**: All inputs are validated for type safety and business logic
3. **Overflow Protection**: Mathematical operations use safe arithmetic
4. **State Consistency**: Bond states are properly managed throughout lifecycle
5. **Platform Fees**: Fees are calculated and collected transparently

## Fee Structure

- **Platform Fee**: Default 0.5% (50 basis points) on investments
- **Maximum Platform Fee**: 10% (1000 basis points)
- **Fee Destination**: Contract treasury (managed by contract owner)

## Bond Lifecycle

1. **Issuance**: Authorized issuer creates bond with project details
2. **Investment**: Investors purchase bond shares until target is reached
3. **Verification**: Project gets verified by authorized verifiers
4. **Active Period**: Regular coupon payments every 90 days
5. **Impact Reporting**: Quarterly environmental impact submissions
6. **Maturity**: Bond matures and principal becomes redeemable
7. **Redemption**: Investors redeem principal investment

## Environmental Impact Tracking

The contract tracks three key environmental metrics:
- **CO2 Reduction**: Measured in tons
- **Energy Saved**: Measured in kWh
- **Water Saved**: Measured in liters

Impact reports require verification by authorized verifiers to ensure accuracy and prevent greenwashing.

## Deployment Requirements

- Stacks blockchain
- Clarity smart contract runtime
- STX tokens for transactions and investments
- Authorized issuer and verifier setup