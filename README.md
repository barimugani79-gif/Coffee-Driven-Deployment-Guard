# Coffee-Driven-Deployment-Guard

> Blocks production deploys until caffeine levels exceed safe threshold

## Overview

Coffee-Driven-Deployment-Guard is a revolutionary smart contract system built on the Stacks blockchain using Clarity. The system ensures that production deployments only proceed when developers have consumed adequate caffeine, preventing deployment mishaps caused by under-caffeination.

## Concept

In modern software development, coffee is not just a beverage—it's a critical system requirement. This project implements blockchain-based caffeine monitoring and deployment gating mechanisms to ensure code quality and developer alertness during critical operations.

## System Architecture

The Coffee-Driven-Deployment-Guard consists of two core smart contracts:

### 1. Mug Refill Telemetry (`mug-refill-telemetry`)

Streams espresso metrics to feature flags, providing real-time caffeine consumption data. This contract tracks:
- Coffee consumption events
- Caffeine levels per developer
- Mug refill timestamps
- Brew strength metrics
- Cumulative caffeine intake

### 2. Latte Art Linter (`latte-art-linter`)

Fails builds if the foam looks like a 404. This contract validates:
- Latte art quality scores
- Foam pattern recognition
- Build approval based on artistic merit
- Historical latte art performance
- Quality threshold enforcement

## Features

- **Blockchain-based Caffeine Tracking**: Immutable records of coffee consumption
- **Deployment Gating**: Automated blocking of production deploys below caffeine thresholds
- **Telemetry Integration**: Real-time streaming of espresso metrics
- **Quality Assurance**: Latte art validation ensures proper coffee preparation
- **Developer Safety**: Prevents deploys during low-caffeine states
- **Transparent Auditing**: All caffeine events recorded on-chain

## Technical Stack

- **Blockchain**: Stacks
- **Smart Contract Language**: Clarity
- **Development Tool**: Clarinet
- **Testing Framework**: Clarinet integrated testing

## Smart Contract Features

Both contracts implement:
- Read-only functions for querying state
- Public functions for state mutations
- Data maps for efficient storage
- Error handling and validation
- Event emission for off-chain tracking

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity language
- Coffee (highly recommended)

### Installation

```bash
# Clone the repository
git clone https://github.com/barimugani79-gif/Coffee-Driven-Deployment-Guard.git

# Navigate to project directory
cd Coffee-Driven-Deployment-Guard

# Install dependencies
npm install

# Check contracts
clarinet check
```

### Running Tests

```bash
# Run all tests
clarinet test

# Run specific test file
clarinet test tests/mug-refill-telemetry_test.ts
```

### Deployment

```bash
# Deploy to devnet
clarinet integrate

# Deploy to testnet (requires configuration)
clarinet deploy --testnet
```

## Contract Interactions

### Recording Coffee Consumption

```clarity
(contract-call? .mug-refill-telemetry record-refill u250 "espresso")
```

### Checking Caffeine Level

```clarity
(contract-call? .mug-refill-telemetry get-caffeine-level tx-sender)
```

### Validating Latte Art

```clarity
(contract-call? .latte-art-linter validate-art u85 "heart")
```

### Checking Build Status

```clarity
(contract-call? .latte-art-linter can-deploy)
```

## Configuration

Edit `Clarinet.toml` to customize:
- Network settings
- Contract deployment order
- Account configurations

## Use Cases

1. **CI/CD Integration**: Integrate caffeine checks into deployment pipelines
2. **Team Monitoring**: Track team-wide coffee consumption patterns
3. **Quality Gates**: Enforce minimum caffeine standards for code reviews
4. **Developer Wellness**: Encourage healthy coffee breaks
5. **Fun Team Culture**: Gamify coffee consumption and latte art skills

## Contributing

Contributions are welcome! Please ensure:
- All tests pass (`clarinet test`)
- Code follows Clarity best practices
- Documentation is updated
- You've had sufficient coffee

## License

MIT License - See LICENSE file for details

## Acknowledgments

- Built with Clarity on Stacks
- Powered by Clarinet
- Inspired by developers worldwide who code with coffee

## Support

For issues, questions, or feature requests, please open an issue on GitHub.

---

**Disclaimer**: This is a fun, experimental project. Always deploy responsibly, regardless of caffeine levels. ☕️
