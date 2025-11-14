
## Overview

TextX is a peer-to-peer textbook and course material exchange platform built on the Stacks blockchain using Clarity smart contracts. Students can list textbooks for exchange, browse available materials, and swap course materials directly without intermediaries.

## Features

- **Textbook Listings**: Create listings with book details, condition, course info, and asking price
- **Peer-to-Peer Exchange**: Direct swaps between students with escrow protection
- **Reputation System**: Build trust through successful exchanges and ratings
- **Search & Discovery**: Find textbooks by course code, title, or seller
- **Escrow Protection**: Secure exchanges with built-in dispute resolution
- **Flexible Offers**: Make offers, counter-offers, and negotiate terms

## How It Works

1. **List a Textbook**: Sellers create listings with book details, condition, and desired exchange terms
2. **Browse & Offer**: Buyers search listings and make offers (STX payment or book swap)
3. **Accept Exchange**: Seller accepts an offer, funds go into escrow
4. **Confirm Receipt**: Both parties confirm, escrow releases, and reputation updates
5. **Rate & Review**: Leave feedback to build trust in the community

## Smart Contract Structure

### Data Maps
- `textbook-listings`: All active textbook listings
- `exchange-escrows`: Active exchange transactions
- `user-profiles`: User reputation and transaction history
- `exchange-ratings`: Post-exchange feedback

### Core Functions
- List, update, and cancel textbook listings
- Make and accept exchange offers
- Escrow management with timeout protection
- Dispute resolution mechanism
- Reputation tracking and ratings

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Node.js and npm

### Installation

```bash
npm install
```

### Testing

```bash
clarinet check
clarinet test
```

### Deployment

```bash
clarinet integrate
```

## Usage Examples

### Listing a Textbook
```clarity
(contract-call? .textx list-textbook 
  "Calculus: Early Transcendentals" 
  "James Stewart" 
  "MATH101" 
  u8 
  u50000000 
  "Like new, minimal highlighting")
```

### Making an Offer
```clarity
(contract-call? .textx make-offer u1 u45000000)
```

### Completing Exchange
```clarity
(contract-call? .textx confirm-exchange u1 true)
```

## License

MIT License

## Contributing

Contributions welcome! Please open an issue or submit a pull request.
