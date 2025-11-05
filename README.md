# Crop-Yield-Futures

## Overview

Crop-Yield-Futures is a blockchain-based derivatives platform for agricultural crop yields, using satellite-derived NDVI (Normalized Difference Vegetation Index) data to create verifiable on-chain futures contracts. The system enables farmers, traders, and agricultural businesses to hedge yield risk and speculate on regional crop performance.

## Problem Statement

Agricultural producers face significant yield uncertainty due to weather, pests, and environmental factors. Traditional crop insurance and hedging instruments are:
- Expensive with high premiums
- Slow to settle claims
- Opaque in their assessment processes
- Inaccessible to smallholder farmers
- Limited in geographic coverage

Meanwhile, satellite remote sensing provides objective, timely data on crop health that can predict yields with increasing accuracy.

## Solution

This smart contract system provides:

- **Satellite-Based Index**: NDVI-derived yield indices for transparent, objective settlement
- **On-Chain Futures**: Decentralized futures contracts for regional crop yields
- **Automated Settlement**: Cash settlement based on oracle-provided index values
- **Margining System**: Collateral management to ensure counterparty performance
- **Expiry Management**: Automated contract lifecycle from creation to settlement
- **Regional Granularity**: Contracts specific to defined geographic regions

## Architecture

The system consists of two primary smart contracts:

### 1. Yield Index Oracle (`yield-index-oracle.clar`)

Manages NDVI-derived yield index data from satellite sources:

- **Index Publishing**: Authorized oracles submit regional yield indices
- **Historical Tracking**: Store time-series data for each region
- **Data Verification**: Multi-oracle consensus for reliability
- **Region Management**: Define and track agricultural regions
- **Seasonal Indices**: Track indices across planting, growing, and harvest seasons
- **Quality Control**: Validation and bounds checking on submitted data

### 2. Futures Clearing (`futures-clearing.clar`)

Handles futures contract creation, trading, and settlement:

- **Contract Creation**: Define futures with region, expiry, and strike index
- **Position Management**: Track long and short positions
- **Margining**: Initial and maintenance margin requirements
- **Mark-to-Market**: Daily valuation based on current indices
- **Margin Calls**: Automated liquidation for undercollateralized positions
- **Settlement**: Cash settlement at expiry based on final index value
- **Position Limits**: Risk management through position size limits

## Key Features

### For Farmers (Hedgers)
- Hedge yield risk without expensive insurance
- Transparent pricing based on satellite data
- Quick settlement at harvest time
- Access to global capital markets
- Reduced basis risk with regional specificity

### For Traders (Speculators)
- Gain exposure to agricultural commodity performance
- Leverage satellite data for informed trading decisions
- Liquid, on-chain markets
- Transparent pricing and settlement
- Portfolio diversification opportunities

### For Data Providers
- Monetize satellite imagery analysis
- Serve agricultural finance markets
- Automated compensation for oracle services
- Build reputation through accurate reporting

## Technical Specifications

- **Blockchain**: Stacks (Bitcoin Layer 2)
- **Smart Contract Language**: Clarity
- **Data Source**: NDVI satellite imagery (Sentinel, Landsat, etc.)
- **Index Range**: 0-10,000 (scaled NDVI × 10,000)
- **Settlement**: Cash-settled in STX or stablecoins
- **Margin**: 10-30% initial, 5-15% maintenance

## Use Cases

### 1. Corn Farmer Yield Hedge
A Midwest corn farmer expects 180 bushels/acre but faces weather uncertainty. They short futures contracts tied to their region's yield index. If yields fall due to drought, the region's NDVI-based index decreases, and the farmer profits from their short position, offsetting crop losses.

### 2. Agricultural Fund Speculation
An investment fund analyzes satellite data showing strong vegetation growth in wheat-growing regions. They take long positions in yield futures for those regions, profiting when final harvest yields confirm strong performance.

### 3. Food Processing Company Risk Management
A food processor needs consistent crop supply. They use yield futures to hedge against supply disruptions caused by poor harvests, ensuring stable input costs even when regional yields suffer.

## Index Methodology

### NDVI to Yield Index Conversion

```
1. Satellite captures multispectral imagery
2. Calculate NDVI: (NIR - Red) / (NIR + Red)
3. Aggregate NDVI over region and time period
4. Normalize to historical baseline
5. Scale to index: Yield Index = (NDVI_current / NDVI_baseline) × 10,000
```

### Regional Definition
- Minimum area: 100 km²
- Grid-based or administrative boundaries
- Crop-specific (corn, wheat, soybeans, etc.)
- Season-specific (planting date ranges)

## Contract Lifecycle

```
1. Contract Creation
   - Define region, crop, expiry, strike index
   - Set contract specifications and margin requirements
   
2. Trading Period
   - Buyers and sellers take positions
   - Margin deposits required
   - Daily mark-to-market
   
3. Growing Season
   - Oracle publishes periodic NDVI indices
   - Positions marked to market
   - Margin calls if collateral insufficient
   
4. Expiry
   - Final index published at harvest
   - Automatic cash settlement
   - Profit/loss distribution
   - Margin release
```

## Getting Started

### Prerequisites

- Clarinet CLI installed
- Node.js and npm
- Basic understanding of Clarity smart contracts
- Satellite imagery data access (for oracles)

### Installation

```bash
# Clone the repository
git clone https://github.com/toplock2025-hue/Crop-Yield-Futures.git

# Navigate to project directory
cd Crop-Yield-Futures

# Install dependencies
npm install

# Run contract checks
clarinet check

# Run tests
npm test
```

## Development

### Project Structure

```
Crop-Yield-Futures/
├── contracts/
│   ├── yield-index-oracle.clar
│   └── futures-clearing.clar
├── tests/
│   ├── yield-index-oracle.test.ts
│   └── futures-clearing.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

### Testing

```bash
# Run all tests
clarinet test

# Check contract syntax
clarinet check

# Run in console mode
clarinet console
```

## Smart Contract Functions

### Yield Index Oracle Contract

**Public Functions:**
- `add-oracle` - Authorize data providers
- `register-region` - Define agricultural regions
- `publish-index` - Submit NDVI-based yield index
- `update-region-metadata` - Modify region details
- `deactivate-oracle` - Remove authorization

**Read-Only Functions:**
- `get-current-index` - Query latest index for region
- `get-historical-index` - Retrieve past index values
- `get-region-details` - View region metadata
- `is-authorized-oracle` - Check oracle status
- `get-index-history` - Time-series data

### Futures Clearing Contract

**Public Functions:**
- `create-contract` - Initialize new futures contract
- `open-position` - Take long or short position
- `deposit-margin` - Add collateral
- `withdraw-margin` - Remove excess collateral
- `close-position` - Exit position
- `liquidate-position` - Force-close undercollateralized position
- `settle-contract` - Process expiry settlement

**Read-Only Functions:**
- `get-contract-details` - Query contract specifications
- `get-position` - View user position and margin
- `calculate-margin-requirement` - Compute required collateral
- `get-mark-to-market-value` - Current position value
- `check-liquidation-status` - Assess margin health

## Economic Model

### Contract Specifications
- **Contract Size**: 1,000 notional units per contract
- **Tick Size**: 1 index point = 0.01 STX value
- **Initial Margin**: 20% of notional value
- **Maintenance Margin**: 10% of notional value
- **Settlement**: Index × Multiplier × Position Size

### Example Trade

**Setup:**
- Region: Iowa-Corn-District-7
- Strike Index: 8,500 (expected good yield)
- Contract Size: 10 contracts
- Current Index: 8,200 (weak start to season)
- Expiry: October 15 (post-harvest)

**Farmer Hedge (Short):**
- Opens short position: 10 contracts
- Initial margin: 20% × 10 × 1,000 × 0.85 = 1,700 STX
- If final index = 7,500: Profit = (8,500 - 7,500) × 10 = 10,000 points
- Settlement: Receives margin + profit

**Trader Position (Long):**
- Opens long position: 10 contracts  
- Initial margin: 1,700 STX
- If final index = 9,200: Profit = (9,200 - 8,500) × 10 = 7,000 points
- Settlement: Receives margin + profit

## Risk Management

### For the System
- Position limits per user
- Circuit breakers for extreme price moves
- Multi-oracle consensus requirements
- Emergency pause functionality
- Margin buffer requirements

### For Users
- Diversification across regions
- Understanding basis risk (NDVI ≠ exact yield)
- Monitoring margin requirements
- Hedging appropriate contract sizes
- Exit strategies for adverse movements

## Roadmap

- **Phase 1**: Core oracle and clearing contracts (Current)
- **Phase 2**: Multi-crop support (wheat, soybeans, rice)
- **Phase 3**: Advanced derivatives (options, spreads)
- **Phase 4**: Integration with DeFi lending protocols
- **Phase 5**: Mobile app for farmers
- **Phase 6**: Cross-chain bridges for broader access
- **Phase 7**: Weather derivatives using climate data

## Data Sources

- **Sentinel-2**: 10m resolution, 5-day revisit
- **Landsat 8/9**: 30m resolution, 16-day revisit
- **MODIS**: 250m resolution, daily revisit
- **Planet Labs**: 3m resolution, daily coverage
- **NASA SMAP**: Soil moisture data

## Security Considerations

- Oracle data validation and consensus
- Margin sufficiency checks
- Position limit enforcement
- Liquidation protection mechanisms
- Emergency admin controls
- Audit trails for all transactions

## Regulatory Considerations

**Note**: This is experimental software. Users should:
- Understand local regulations on agricultural derivatives
- Consult legal counsel before deployment
- Comply with commodity trading regulations
- Consider registration requirements for futures exchanges
- Implement KYC/AML as needed by jurisdiction

## Contributing

Contributions are welcome! Please follow these guidelines:

1. Fork the repository
2. Create a feature branch
3. Write tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with clear description

## License

MIT License - See LICENSE file for details

## Support

For questions, issues, or contributions:
- Open an issue on GitHub
- Contact: toplock2025-hue

## Acknowledgments

Built with Clarinet and deployed on Stacks blockchain. Special thanks to the satellite remote sensing community and agricultural risk management researchers.

---

**Disclaimer**: This platform is for informational and experimental purposes. Agricultural futures involve significant risk. Past satellite data performance does not guarantee future results. Users should understand the risks before participating.
