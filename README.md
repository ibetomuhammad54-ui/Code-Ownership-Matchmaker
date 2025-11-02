# Code-Ownership-Matchmaker

> Finds a loving maintainer for every orphaned file.

## Overview

Code-Ownership-Matchmaker is a smart contract system built on the Stacks blockchain using Clarity. This project provides automated solutions for identifying code maintainers and managing on-call rotations in development teams. By leveraging blockchain technology, it ensures transparent, immutable records of code ownership and rotation schedules.

## Problem Statement

In growing software projects, files often become orphaned when original authors leave or shift focus. Teams struggle with:
- Identifying who should maintain legacy code
- Distributing on-call responsibilities fairly
- Tracking historical ownership and contributions
- Creating transparent rotation schedules

## Solution

This system provides two complementary smart contracts that work together to solve code ownership challenges:

### 1. Git-Blame-Cupid
Identifies likely caretakers by analyzing commit history patterns (commit scent). This contract:
- Tracks developer contributions to specific files
- Calculates ownership scores based on commit frequency and recency
- Suggests the most qualified maintainer for orphaned code
- Maintains an immutable record of contribution patterns

### 2. Rotation-Roulette
Spreads on-call responsibilities fairly and predictably across team members. This contract:
- Manages rotation schedules with configurable intervals
- Ensures equitable distribution of on-call duties
- Provides predictable, transparent rotation patterns
- Tracks participation history and availability

## Features

- **Decentralized Ownership Tracking**: Immutable records on the Stacks blockchain
- **Fair Distribution**: Algorithmic fairness in rotation assignments
- **Transparency**: All decisions and history are publicly verifiable
- **Flexibility**: Configurable parameters for different team structures
- **Simplicity**: Clean, focused implementation without unnecessary complexity

## Technical Stack

- **Language**: Clarity (Smart Contract Language for Stacks)
- **Blockchain**: Stacks
- **Development Tool**: Clarinet
- **Version Control**: Git/GitHub

## Project Structure

```
Code-Ownership-Matchmaker/
├── contracts/
│   ├── git-blame-cupid.clar
│   └── rotation-roulette.clar
├── tests/
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Smart Contracts

### git-blame-cupid.clar
Manages developer contribution tracking and ownership recommendations.

**Key Functions:**
- Record contributions to files
- Calculate ownership scores
- Query maintainer recommendations
- Track contribution history

### rotation-roulette.clar
Manages on-call rotation schedules and assignments.

**Key Functions:**
- Create rotation schedules
- Assign rotation slots
- Query current on-call assignments
- Track rotation history

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm (for testing)
- Git

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd Code-Ownership-Matchmaker

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Development

```bash
# Create a new contract
clarinet contract new <contract-name>

# Check contracts
clarinet check

# Run Clarinet console
clarinet console
```

## Usage Examples

### Recording a Contribution (git-blame-cupid)

```clarity
(contract-call? .git-blame-cupid record-contribution "src/main.rs" u10)
```

### Creating a Rotation Schedule (rotation-roulette)

```clarity
(contract-call? .rotation-roulette create-schedule u7 (list 'SP1... 'SP2... 'SP3...))
```

## Testing

Run the test suite:

```bash
clarinet test
```

Or using npm:

```bash
npm test
```

## Configuration

Edit `Clarinet.toml` to configure contract deployments and network settings.

Network-specific configurations are in the `settings/` directory:
- `Devnet.toml` - Local development
- `Testnet.toml` - Stacks testnet
- `Mainnet.toml` - Stacks mainnet

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Design Principles

- **Simplicity First**: Only implement what's necessary for core functionality
- **No Cross-Contract Dependencies**: Each contract operates independently
- **Clear Data Structures**: Readable and maintainable code
- **Gas Efficiency**: Optimized for blockchain execution costs

## Roadmap

- [x] Initial project setup
- [x] Git-blame-cupid contract implementation
- [x] Rotation-roulette contract implementation
- [ ] Comprehensive test coverage
- [ ] Testnet deployment
- [ ] Mainnet deployment
- [ ] Web UI for interaction

## License

MIT License - see LICENSE file for details

## Contact

For questions, issues, or contributions, please open an issue on GitHub.

## Acknowledgments

Built with Clarity and Clarinet on the Stacks blockchain.
