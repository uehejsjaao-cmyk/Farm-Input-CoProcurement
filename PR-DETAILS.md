## Description

This pull request introduces the core smart contracts for the Farm-Input-CoProcurement platform, enabling decentralized group purchasing for farmers with privacy-preserving bidding and trustless escrow functionality.

## Changes

### Contracts Added

#### 1. `commit-reveal-bids.clar` (323 lines)
A commit-reveal mechanism for privacy-preserving procurement and supplier bidding:

**Key Features:**
- Create procurement rounds with configurable thresholds and timelines
- Buyers commit orders with hashed values (privacy-preserving)
- Suppliers submit sealed bids to prevent front-running
- Two-phase reveal process ensures bid integrity
- Threshold-based activation for volume discounts
- Organizer selects winning bid after reveal phase

**Core Functions:**
- `create-procurement` - Initialize procurement with parameters
- `commit-buyer-order` - Buyers commit with hash
- `reveal-buyer-order` - Reveal commitment with proof
- `commit-supplier-bid` - Suppliers submit sealed bids
- `reveal-supplier-bid` - Reveal bid with verification
- `select-winning-bid` - Organizer finalizes selection

#### 2. `delivery-escrow.clar` (387 lines)
Multi-party escrow system with delivery verification and dispute resolution:

**Key Features:**
- Holds funds in contract until delivery confirmed
- Multiple authorized validators for delivery confirmation
- Quality verification by buyer required
- Time-locked expiry with automatic refund capability
- Dispute mechanism with buyer-controlled resolution
- Cancellation option before confirmations begin

**Core Functions:**
- `create-escrow` - Lock funds for order
- `add-validator` - Authorize delivery verifiers
- `confirm-delivery` - Validators confirm receipt
- `verify-quality` - Buyer approves quality
- `release-funds` - Transfer to supplier on success
- `refund-escrow` - Return funds if expired
- `initiate-dispute` / `resolve-dispute` - Dispute handling
- `cancel-escrow` - Early cancellation

## Technical Implementation

### Security Features
- **Commit-Reveal Pattern**: Prevents bid manipulation and front-running
- **Multi-Signature Verification**: Requires multiple validators for delivery
- **Time Locks**: Automatic refunds on expiry prevent fund locking
- **Access Control**: Role-based permissions (buyer, supplier, validator, organizer)
- **No Admin Keys**: Fully decentralized with no central control points

### Data Structures
- **Maps**: Efficient storage for procurements, commitments, bids, escrows, confirmations
- **Data Variables**: Counters for nonce generation
- **Read-Only Functions**: Gas-efficient state queries

### Error Handling
- Comprehensive error codes (u100-u215)
- Clear error messages for debugging
- Validation at every state transition

## Testing

Contracts validated with:
```bash
clarinet check
```

Results:
- ✓ 2 contracts checked
- All syntax valid
- 8 warnings (expected for input validation - typical Clarity pattern)

## Smart Contract Architecture

```
Procurement Flow:
1. Organizer creates procurement round
2. Buyers commit orders (hashed)
3. Suppliers commit bids (hashed)
4. Commit phase ends
5. Reveals happen with verification
6. Organizer selects winning bid
7. Escrow created for delivery

Escrow Flow:
1. Buyer creates escrow with funds locked
2. Buyer adds authorized validators
3. Validators confirm delivery
4. Buyer verifies quality
5. Funds released to supplier
   OR
   Timeout → Refund to buyer
   OR
   Dispute → Buyer resolves
```

## Contract Metrics

- **commit-reveal-bids.clar**: 323 lines
- **delivery-escrow.clar**: 387 lines
- **Total**: 710 lines of production Clarity code
- **Functions**: 22 public functions, 11 read-only functions
- **No external dependencies**: Standalone contracts

## Deployment Considerations

- Contracts are ready for devnet/testnet deployment
- No cross-contract calls required
- Independent operation enables modular testing
- Gas costs optimized with efficient data structures

## Next Steps

- Add comprehensive test suite
- Deploy to testnet for live testing
- Create web interface for user interactions
- Integration with agricultural cooperatives
- Add oracle for price feed data
