# Streaming-Paradox-Resolver

## Overview

The Streaming-Paradox-Resolver is a blockchain-based system designed to measure and quantify the paradox of choice in streaming platforms. This smart contract suite addresses two critical phenomena in modern streaming consumption: the time spent browsing versus watching, and the decay rate of saved content.

## Problem Statement

Modern streaming platforms present users with an overwhelming array of choices, leading to:
- **Decision Paralysis**: Users spend excessive time browsing menus rather than watching content
- **Watchlist Decay**: Saved titles become psychologically "unwatchable" over time
- **Engagement Metrics**: Platforms need better insights into user behavior patterns

## Solution

This project implements two complementary smart contracts that work together to:
1. **Track Browse-to-Watch Ratios**: Quantify the friction users experience during content selection
2. **Predict Content Decay**: Model how quickly saved content loses appeal to users

## Architecture

### Smart Contracts

#### 1. infinite-scroll-friction
Quantifies menu browsing paralysis by tracking:
- Time spent browsing vs. watching
- Number of items viewed before selection
- Session duration and engagement patterns
- User-specific friction metrics

#### 2. watchlist-decay-function
Predicts how quickly a saved title becomes unwatchable by:
- Tracking time since content was added to watchlist
- Monitoring view attempts vs. actual views
- Calculating decay rates per content type
- Providing predictive analytics for content removal

## Technical Stack

- **Language**: Clarity
- **Platform**: Stacks Blockchain
- **Development Tool**: Clarinet
- **Testing Framework**: Vitest

## Features

### Core Functionality

- **User Session Tracking**: Record and analyze browsing sessions
- **Metrics Calculation**: Compute friction coefficients and decay rates
- **Data Persistence**: Store long-term behavioral patterns on-chain
- **Privacy-Preserving**: Maintain user anonymity while gathering insights
- **Immutable Records**: Ensure data integrity through blockchain storage

### Data Points Collected

- Browse duration (milliseconds)
- Watch duration (milliseconds)
- Items viewed per session
- Watchlist additions/removals
- Time-to-watch metrics
- Content type preferences

## Use Cases

1. **Platform Analytics**: Streaming services can optimize their UI/UX
2. **Content Recommendations**: Improve algorithm accuracy based on behavioral patterns
3. **User Insights**: Help users understand their own viewing habits
4. **Research Data**: Provide academic researchers with behavioral economics data

## Getting Started

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) installed
- Node.js and npm
- Git

### Installation

```bash
# Clone the repository
git clone <repository-url>
cd Streaming-Paradox-Resolver

# Install dependencies
npm install

# Check contract syntax
clarinet check

# Run tests
npm test
```

### Development

```bash
# Create a new contract
clarinet contract new <contract-name>

# Check all contracts
clarinet check

# Run Clarinet console
clarinet console
```

## Contract Interactions

### Recording a Browse Session

```clarity
(contract-call? .infinite-scroll-friction record-session 
  u180000    ;; browse duration in ms (3 minutes)
  u50        ;; items viewed
  u7200000)  ;; watch duration in ms (2 hours)
```

### Adding to Watchlist

```clarity
(contract-call? .watchlist-decay-function add-to-watchlist 
  "movie-id-123" 
  "movie")
```

### Checking Decay Score

```clarity
(contract-call? .watchlist-decay-function get-decay-score 
  tx-sender 
  "movie-id-123")
```

## Data Models

### Session Data
```clarity
{
  user: principal,
  browse-time: uint,
  items-viewed: uint,
  watch-time: uint,
  friction-score: uint,
  timestamp: uint
}
```

### Watchlist Entry
```clarity
{
  user: principal,
  content-id: string-ascii,
  content-type: string-ascii,
  added-at: uint,
  view-attempts: uint,
  decay-score: uint
}
```

## Metrics Explained

### Friction Score
Calculated as: `(browse-time * items-viewed) / (watch-time + 1)`
- Higher scores indicate greater decision paralysis
- Normalized to a 0-1000 scale

### Decay Score
Calculated as: `time-since-added * view-attempts-without-watching`
- Higher scores indicate content is less likely to be watched
- Exponential growth model

## Testing

Run the test suite:
```bash
npm test
```

Test individual contracts:
```bash
clarinet test tests/infinite-scroll-friction_test.ts
clarinet test tests/watchlist-decay-function_test.ts
```

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Security Considerations

- All user data is associated with blockchain principals (addresses)
- No personally identifiable information is stored
- Read-only functions allow transparent metric verification
- Contract functions include input validation and error handling

## Future Enhancements

- [ ] Multi-platform integration
- [ ] Machine learning predictions
- [ ] Social comparison features
- [ ] Gamification elements
- [ ] Cross-chain compatibility
- [ ] Advanced analytics dashboard

## License

MIT License - see LICENSE file for details

## Contact

Project Maintainer: kasimisa735-stack
Email: kasimisa735@gmail.com

## Acknowledgments

- Stacks Foundation for blockchain infrastructure
- Hiro Systems for Clarinet development tools
- The behavioral economics research community

---

**Built with ❤️ for better streaming experiences**
