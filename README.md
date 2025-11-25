# recipeLock

A Clarity smart contract for the Stacks blockchain that provides an encrypted, token-gated vault for storing proprietary culinary recipe hashes, enabling conditional commercial licensing on-chain.

## Overview

recipeLock is a decentralized solution for chefs, culinary professionals, and food businesses to securely store their proprietary recipes on-chain while maintaining complete control over access and commercial licensing. The contract uses cryptographic hashing and encrypted data storage to protect recipe intellectual property while enabling transparent, conditional licensing mechanisms.

## Features

- **Secure Recipe Storage**: Store encrypted recipe data with cryptographic hashes on-chain
- **Token-Gated Access Control**: Grant and revoke granular access permissions to specific users
- **Commercial Licensing**: Set customizable licensing terms with automated payment processing
- **Revenue Tracking**: Monitor total earnings from recipe licenses
- **Access Expiration**: Configure time-limited access tokens with optional expiration
- **License Management**: Issue, track, and revoke commercial licenses
- **Owner Controls**: Recipe owners maintain full control over access and licensing
- **Royalty Configuration**: Set royalty percentages up to 100% for commercial use

## Technical Specifications

- **Blockchain**: Stacks
- **Language**: Clarity
- **Contract Version**: 1.0.0
- **Data Storage**: On-chain maps for recipes, access tokens, licenses, and revenue
- **Payment Token**: STX (Stacks native token)

### Contract Architecture

The contract utilizes five primary data structures:

1. **recipes**: Stores recipe metadata including owner, hash, encrypted data, and status
2. **access-tokens**: Manages token-gated access with customizable levels and expiration
3. **commercial-licenses**: Defines licensing terms, pricing, and availability
4. **license-holders**: Tracks active commercial license holders
5. **recipe-revenue**: Accumulates total earnings per recipe

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- Node.js v18 or higher
- npm or yarn package manager

### Setup

1. Clone the repository:
```bash
git clone <repository-url>
cd recipeLock
```

2. Install dependencies:
```bash
cd recipeLock_contract
npm install
```

3. Run tests:
```bash
npm test
```

4. Run tests with coverage:
```bash
npm run test:report
```

## Usage Examples

### Storing a Recipe

Store a new recipe with its cryptographic hash and encrypted data:

```clarity
(contract-call? .recipeLock store-recipe
  0x1234567890abcdef1234567890abcdef1234567890abcdef1234567890abcdef
  "encrypted-recipe-data-here")
```

Returns: `(ok u0)` where `u0` is the recipe ID

### Granting Access

Grant access to a specific user with an access level and optional expiration:

```clarity
;; Grant permanent access
(contract-call? .recipeLock grant-access
  u0
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  "viewer"
  none)

;; Grant temporary access (expires at block 1000)
(contract-call? .recipeLock grant-access
  u0
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
  "viewer"
  (some u1000))
```

### Setting License Terms

Configure commercial licensing for a recipe:

```clarity
(contract-call? .recipeLock set-license-terms
  u0                    ;; recipe-id
  true                  ;; is-available
  u1000000              ;; license-price (in microSTX)
  "Commercial use permitted with attribution"
  u10)                  ;; royalty-percentage (10%)
```

### Purchasing a License

Acquire a commercial license for a recipe:

```clarity
(contract-call? .recipeLock purchase-license u0)
```

This automatically transfers the license fee to the recipe owner and grants the commercial license.

### Revoking Access

Recipe owners can revoke access from specific users:

```clarity
(contract-call? .recipeLock revoke-access
  u0
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

### Checking Access

Verify if a user has access to a recipe:

```clarity
(contract-call? .recipeLock has-access
  u0
  'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
```

Returns: `(ok true)` or `(ok false)`

## Contract Functions Documentation

### Public Functions

#### store-recipe
```clarity
(define-public (store-recipe (recipe-hash (buff 32)) (encrypted-data (string-ascii 256))))
```
Stores a new recipe in the vault. Automatically assigns a unique recipe ID and grants the creator full owner access.

**Parameters:**
- `recipe-hash`: 32-byte cryptographic hash of the recipe
- `encrypted-data`: Encrypted recipe data (max 256 ASCII characters)

**Returns:** `(ok uint)` with the new recipe ID, or error

**Errors:**
- `err-already-exists (u103)`: Recipe ID already exists (internal error)

---

#### grant-access
```clarity
(define-public (grant-access (recipe-id uint) (holder principal) (access-level (string-ascii 20)) (expires-at (optional uint))))
```
Grants access token to a specified user. Only callable by recipe owner.

**Parameters:**
- `recipe-id`: ID of the recipe
- `holder`: Principal address to grant access
- `access-level`: Access level descriptor (e.g., "viewer", "editor")
- `expires-at`: Optional block height when access expires

**Returns:** `(ok true)` or error

**Errors:**
- `err-not-found (u101)`: Recipe does not exist
- `err-unauthorized (u102)`: Caller is not the recipe owner

---

#### revoke-access
```clarity
(define-public (revoke-access (recipe-id uint) (holder principal)))
```
Revokes access token from a user. Owners cannot revoke their own access.

**Parameters:**
- `recipe-id`: ID of the recipe
- `holder`: Principal address to revoke access from

**Returns:** `(ok true)` or error

**Errors:**
- `err-not-found (u101)`: Recipe does not exist
- `err-unauthorized (u102)`: Caller is not owner or attempting self-revocation

---

#### set-license-terms
```clarity
(define-public (set-license-terms (recipe-id uint) (is-available bool) (license-price uint) (license-terms (string-ascii 256)) (royalty-percentage uint)))
```
Configures commercial licensing terms for a recipe. Only callable by recipe owner.

**Parameters:**
- `recipe-id`: ID of the recipe
- `is-available`: Whether licensing is currently available
- `license-price`: Price in microSTX (1 STX = 1,000,000 microSTX)
- `license-terms`: License terms description
- `royalty-percentage`: Royalty percentage (0-100)

**Returns:** `(ok true)` or error

**Errors:**
- `err-not-found (u101)`: Recipe does not exist
- `err-unauthorized (u102)`: Caller is not the recipe owner
- `err-invalid-price (u104)`: Royalty percentage exceeds 100

---

#### purchase-license
```clarity
(define-public (purchase-license (recipe-id uint)))
```
Purchases a commercial license for a recipe. Transfers payment to recipe owner.

**Parameters:**
- `recipe-id`: ID of the recipe to license

**Returns:** `(ok true)` or error

**Errors:**
- `err-not-found (u101)`: Recipe or license terms do not exist
- `err-unauthorized (u102)`: License not available
- `err-invalid-price (u104)`: License price is zero
- `err-payment-failed (u105)`: STX transfer failed

---

#### revoke-license
```clarity
(define-public (revoke-license (recipe-id uint) (licensee principal)))
```
Revokes an active commercial license. Only callable by recipe owner.

**Parameters:**
- `recipe-id`: ID of the recipe
- `licensee`: Principal address of the license holder

**Returns:** `(ok true)` or error

**Errors:**
- `err-not-found (u101)`: Recipe or license holder not found
- `err-unauthorized (u102)`: Caller is not the recipe owner

---

#### deactivate-recipe
```clarity
(define-public (deactivate-recipe (recipe-id uint)))
```
Deactivates a recipe. Only callable by recipe owner.

**Parameters:**
- `recipe-id`: ID of the recipe to deactivate

**Returns:** `(ok true)` or error

**Errors:**
- `err-not-found (u101)`: Recipe does not exist
- `err-unauthorized (u102)`: Caller is not the recipe owner

---

### Read-Only Functions

#### get-recipe
```clarity
(define-read-only (get-recipe (recipe-id uint) (caller principal)))
```
Retrieves recipe details. Only accessible to users with access tokens or valid licenses.

**Returns:** Recipe data or error

---

#### has-access
```clarity
(define-read-only (has-access (recipe-id uint) (holder principal)))
```
Checks if a user has valid access to a recipe, considering expiration.

**Returns:** `(ok true)` or `(ok false)`

---

#### has-license
```clarity
(define-read-only (has-license (recipe-id uint) (licensee principal)))
```
Checks if a user has an active commercial license.

**Returns:** `(ok true)` or `(ok false)`

---

#### get-license-terms
```clarity
(define-read-only (get-license-terms (recipe-id uint)))
```
Retrieves commercial license terms for a recipe.

**Returns:** `(ok (optional license-data))`

---

#### get-recipe-revenue
```clarity
(define-read-only (get-recipe-revenue (recipe-id uint)))
```
Retrieves total revenue earned from a recipe's licenses.

**Returns:** `(ok (optional revenue-data))`

---

#### get-recipe-owner
```clarity
(define-read-only (get-recipe-owner (recipe-id uint)))
```
Retrieves the owner principal of a recipe.

**Returns:** `(ok principal)` or error

---

#### get-recipe-count
```clarity
(define-read-only (get-recipe-count))
```
Returns the total number of recipes stored.

**Returns:** `(ok uint)`

---

#### get-access-token
```clarity
(define-read-only (get-access-token (holder principal) (recipe-id uint)))
```
Retrieves access token details for a specific holder and recipe.

**Returns:** `(ok (optional token-data))`

---

#### get-license-holder
```clarity
(define-read-only (get-license-holder (licensee principal) (recipe-id uint)))
```
Retrieves license holder details for a specific licensee and recipe.

**Returns:** `(ok (optional holder-data))`

## Deployment Guide

### Local Deployment (Devnet)

1. Start Clarinet console:
```bash
clarinet console
```

2. Deploy the contract:
```clarity
(contract-call? .recipeLock store-recipe ...)
```

### Testnet Deployment

1. Configure your testnet wallet in `Clarinet.toml`

2. Deploy to testnet:
```bash
clarinet deploy --testnet
```

3. Verify deployment:
```bash
clarinet contracts check
```

### Mainnet Deployment

1. Ensure thorough testing on testnet

2. Configure mainnet settings in `Clarinet.toml`

3. Deploy to mainnet:
```bash
clarinet deploy --mainnet
```

4. Note the deployed contract address for integration

## Security Notes

### Access Control
- Only recipe owners can grant/revoke access and manage licenses
- Owners cannot revoke their own access tokens
- Access tokens support optional expiration for time-limited access

### Data Privacy
- Recipe data is stored encrypted on-chain
- Only users with valid access tokens or licenses can retrieve recipe details
- Recipe hashes are 32-byte cryptographic hashes for data integrity

### Payment Security
- License purchases use atomic STX transfers
- Payments automatically transfer to recipe owners
- Failed transfers revert the entire transaction
- No funds are held in escrow by the contract

### Input Validation
- Royalty percentages are capped at 100%
- License prices must be greater than zero for purchases
- All principals and recipe IDs are validated before operations

### Best Practices
1. **Encryption**: Always encrypt recipe data before storing on-chain
2. **Hash Verification**: Use strong cryptographic hash functions (SHA-256 recommended)
3. **Access Management**: Regularly audit access token holders
4. **License Monitoring**: Track active licenses and revoke when necessary
5. **Price Updates**: Review and update license prices based on market conditions
6. **Backup**: Maintain off-chain backups of encryption keys and original recipe data

### Known Limitations
- Encrypted data limited to 256 ASCII characters
- No refund mechanism for license purchases
- Recipe deactivation does not revoke existing licenses
- Access level strings are descriptive only, not enforced by contract logic

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Operation restricted to contract owner |
| u101 | err-not-found | Recipe, license, or access token not found |
| u102 | err-unauthorized | Caller lacks required permissions |
| u103 | err-already-exists | Recipe ID already exists |
| u104 | err-invalid-price | Invalid price or royalty percentage |
| u105 | err-payment-failed | STX transfer failed |
| u106 | err-not-licensed | User does not have valid license |

## Testing

Run the test suite:

```bash
npm test
```

Run tests with coverage report:

```bash
npm run test:report
```

Watch mode for development:

```bash
npm run test:watch
```

## Contributing

Contributions are welcome. Please ensure all tests pass before submitting pull requests.

## License

ISC

## Support

For questions, issues, or feature requests, please open an issue in the project repository.
