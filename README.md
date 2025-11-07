# Farm-Input-CoProcurement

A blockchain-based group-buy platform enabling farmers to collectively procure agricultural inputs with threshold discounts and verified delivery through smart contracts.

## Overview

Farm-Input-CoProcurement is a decentralized cooperative procurement system built on the Stacks blockchain using Clarity smart contracts. The platform enables farmers to pool their purchasing power, negotiate better prices through collective buying, and ensure transparent, trustless transactions with suppliers.

## Problem Statement

Individual smallholder farmers often face:
- High input costs due to small order volumes
- Limited bargaining power with suppliers
- Lack of trust in delivery and quality verification
- Difficulty coordinating group purchases
- Risk of fraud in prepayment scenarios

## Solution

This platform provides:
- **Collective Bargaining**: Pool orders to reach volume thresholds for discounts
- **Sealed Bid System**: Commit-reveal mechanism for fair supplier bidding
- **Escrow Protection**: Funds held in smart contract until delivery verification
- **Transparent Process**: All transactions recorded on blockchain
- **Trustless Execution**: Automated contract enforcement without intermediaries

## Architecture

### Smart Contracts

#### 1. Commit-Reveal-Bids Contract
Handles the buyer commitment and supplier bidding process with privacy and fairness:
- Farmers commit to purchase quantities without revealing exact amounts initially
- Suppliers submit sealed bids for aggregated orders
- Reveal phase ensures bid integrity
- Prevents bid manipulation and front-running

#### 2. Delivery-Escrow Contract
Manages funds and delivery verification:
- Holds buyer payments in escrow
- Releases funds upon delivery and quality confirmation
- Implements dispute resolution mechanism
- Tracks delivery status and verification

## Key Features

- **Threshold-Based Discounts**: Automatic price reduction when order volume targets are met
- **Privacy-Preserving Bids**: Commit-reveal scheme protects bidding strategies
- **Multi-Party Verification**: Delivery confirmation requires multiple validators
- **Time-Locked Escrow**: Automatic refund if delivery timeouts occur
- **Transparent Auditing**: All transactions publicly verifiable on blockchain

## Use Cases

1. **Fertilizer Procurement**: Farmers pool orders for fertilizer with 10-20% volume discounts
2. **Seed Buying Clubs**: Cooperatives aggregate seed purchases for better pricing
3. **Equipment Sharing**: Coordinate bulk purchase of farming equipment
4. **Input Financing**: Pre-season collective procurement with deferred payment

## Technical Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Framework**: Clarinet
- **Testing**: Clarinet test suite

## Project Structure

```
Farm-Input-CoProcurement/
├── contracts/
│   ├── commit-reveal-bids.clar
│   └── delivery-escrow.clar
├── tests/
│   ├── commit-reveal-bids.test.ts
│   └── delivery-escrow.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js (for testing)
- Git

### Installation

```bash
# Clone the repository
git clone https://github.com/uehejsjaao-cmyk/Farm-Input-CoProcurement.git

# Navigate to project directory
cd Farm-Input-CoProcurement

# Install dependencies
npm install
```

### Development

```bash
# Check contract syntax
clarinet check

# Run tests
clarinet test

# Start local development console
clarinet console
```

## Contract Interactions

### Commit-Reveal-Bids

```clarity
;; Commit to a bid
(contract-call? .commit-reveal-bids commit-bid commitment-hash amount)

;; Reveal bid after commit phase
(contract-call? .commit-reveal-bids reveal-bid bid-amount nonce)
```

### Delivery-Escrow

```clarity
;; Create escrow for order
(contract-call? .delivery-escrow create-escrow supplier amount)

;; Confirm delivery
(contract-call? .delivery-escrow confirm-delivery escrow-id)

;; Release funds
(contract-call? .delivery-escrow release-funds escrow-id)
```

## Security Considerations

- All funds held in trustless smart contracts
- Commit-reveal prevents bid manipulation
- Multi-signature verification for delivery
- Time-locked escrow with automatic refund mechanisms
- No admin keys or centralized control

## Roadmap

- [ ] Core smart contract development
- [ ] Comprehensive testing suite
- [ ] Web interface for farmers
- [ ] Mobile application
- [ ] Integration with agricultural cooperatives
- [ ] Oracle integration for price feeds
- [ ] Multi-token support (STX, stablecoins)

## Contributing

Contributions are welcome! Please follow these steps:

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## License

This project is open source and available under the MIT License.

## Contact

Project Link: [https://github.com/uehejsjaao-cmyk/Farm-Input-CoProcurement](https://github.com/uehejsjaao-cmyk/Farm-Input-CoProcurement)

## Acknowledgments

- Stacks Foundation for blockchain infrastructure
- Hiro Systems for Clarinet development tools
- Agricultural cooperative communities for use case validation
