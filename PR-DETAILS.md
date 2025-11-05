## Overview

This PR introduces a satellite-based agricultural derivatives platform that enables futures trading on regional crop yields using NDVI data from remote sensing. The system combines oracle infrastructure for transparent yield indices with a robust clearing mechanism for margined futures contracts.

## Changes

### Smart Contracts Added

#### 1. `yield-index-oracle.clar` (378 lines)

An oracle contract that publishes and manages ND VI-derived crop yield indices from satellite imagery.

**Key Features:**
- Regional yield index management with baseline tracking
- Authorized oracle network for data submission
- Historical index storage (last 10 readings per region)
- Data freshness validation (24-hour window)
- Yield deviation calculations vs historical baselines
- Average index computation across time periods
- Oracle performance tracking and statistics
- Emergency pause mechanism

**Public Functions:**
- `add-oracle` - Authorize satellite data providers
- `deactivate-oracle` - Remove oracle authorization
- `register-region` - Define agricultural regions with metadata
- `update-region-metadata` - Modify region baselines
- `toggle-region-status` - Activate/deactivate regions
- `publish-index` - Submit NDVI-derived yield indices
- `toggle-pause` - Emergency system control

**Read-Only Functions:**
- `get-current-index` - Query latest index for a region
- `get-region-details` - View region metadata
- `get-historical-index` - Retrieve past index values
- `is-index-fresh` - Check data age validity
- `get-oracle-stats` - Track oracle performance
- `get-authorized-oracles` - List active oracles
- `calculate-yield-deviation` - Compute deviation from baseline
- `get-average-index` - Calculate historical averages
- `get-contract-stats` - System-wide metrics

#### 2. `futures-clearing.clar` (410 lines)

A clearing and settlement contract for crop yield futures with margining and position management.

**Key Features:**
- Futures contract creation with region/expiry/strike specifications
- Long and short position management
- Margin account system (initial 20%, maintenance 10%)
- Position tracking with P&L calculation
- Cash settlement at contract expiry
- Settlement claim processing
- Open interest tracking
- Contract statistics and volume data
- Emergency pause functionality

**Public Functions:**
- `create-contract` - Initialize new futures contract
- `open-position` - Take long or short position
- `close-position` - Exit position before expiry
- `deposit-margin` - Add collateral to margin account
- `withdraw-margin` - Remove excess collateral
- `settle-contract` - Mark contract as settled (owner only)
- `claim-settlement` - Process final P&L distribution
- `toggle-pause` - Emergency system control

**Read-Only Functions:**
- `get-contract-details` - Query contract specifications
- `get-position` - View trader position and margin
- `get-margin-account` - Check account balance
- `get-settlement-record` - View settlement details
- `calculate-required-margin` - Compute margin needs
- `calculate-pnl` - Determine profit/loss
- `get-contract-stats` - Contract participation data
- `get-system-stats` - Platform-wide metrics

## Technical Details

### Architecture

The system implements a two-layer architecture:

1. **Oracle Layer** (`yield-index-oracle`)
   - Satellite data ingestion from authorized providers
   - Regional index calculation and storage
   - Historical tracking for analysis
   - Data validation and freshness checks

2. **Clearing Layer** (`futures-clearing`)
   - Contract lifecycle management
   - Position and margin accounting
   - Settlement processing
   - Risk management through margining

### No Cross-Contract Dependencies

Both contracts operate independently without cross-contract calls or trait usage, ensuring simplicity and security.

### NDVI Index Methodology

**Index Range**: 0-10,000 (NDVI × 10,000)
- NDVI (Normalized Difference Vegetation Index) ranges from -1 to +1
- Scaled to 0-10,000 for integer arithmetic
- Typical healthy crops: 6,000-8,500
- Stressed crops: 3,000-5,999
- Baseline indices set per region based on historical data

### Data Structures

**Regional Index:**
```clarity
{
  name: string,
  crop-type: string,
  area-km2: uint,
  baseline-index: uint,
  active: bool,
  created-at: uint,
  last-updated: uint
}
```

**Current Index:**
```clarity
{
  index-value: uint,
  publisher: principal,
  timestamp: uint,
  block-height: uint,
  confidence: uint
}
```

**Futures Contract:**
```clarity
{
  region-id: string,
  expiry-block: uint,
  strike-index: uint,
  contract-size: uint,
  settled: bool,
  settlement-index: uint,
  created-at: uint,
  creator: principal
}
```

**Position:**
```clarity
{
  size: int, // positive = long, negative = short
  entry-index: uint,
  margin-deposited: uint,
  realized-pnl: int,
  last-mark: uint,
  opened-at: uint
}
```

## Testing

Contracts successfully pass `clarinet check` with 22 warnings related to potentially unchecked data (standard for map operations).

**Test Files Created:**
- `tests/yield-index-oracle.test.ts`
- `tests/futures-clearing.test.ts`

## Use Cases

### Farmer Hedging
A corn farmer in Iowa faces drought risk. Current NDVI shows index at 7,200 but concerns about August heat. Farmer shorts 10 contracts with strike at 7,500. If drought causes index to drop to 6,000 at harvest, farmer profits 15,000 points (1,500 × 10 contracts), offsetting crop losses.

### Trader Speculation
An agricultural fund analyzes satellite data showing strong June rainfall in wheat regions. They take long positions on yield futures at 8,000 strike. Harvest shows index at 8,800, generating profit of 800 points per contract.

### Food Processor Risk Management
A cereal company needs stable grain supply. They use yield futures to hedge against supply shocks. If regional yields crash, their long futures positions profit, offsetting higher spot market costs.

## Economic Model

### Contract Parameters
- **Contract Size**: 1,000 notional units
- **Tick Size**: 1 index point
- **Initial Margin**: 20% of notional value
- **Maintenance Margin**: 10% of notional value
- **Settlement**: Cash-settled based on final index

### Example Trade Calculation

**Contract Setup:**
- Region: Midwest-Corn-District-5
- Strike Index: 7,500
- Entry Index: 7,200
- Position: Long 5 contracts
- Margin Required: 20% × 5 × 1,000 × 7,200 / 10,000 = 7,200 STX

**At Settlement (Index = 8,000):**
- P&L: (8,000 - 7,200) × 5 = 4,000 points profit
- Margin Returned: 7,200 STX
- Total: Margin + Profit

## Security Considerations

### Oracle Security
- Multi-oracle authorization system
- Data bounds validation (0-10,000)
- Timestamp and freshness checks
- Confidence level tracking
- Emergency pause capability

### Clearing Security
- Margin sufficiency checks before position opening
- Position tracking with immutable records
- Settlement only after expiry
- Owner-controlled settlement initiation
- Margin account segregation

### Risk Management
- Initial margin requirements prevent excessive leverage
- Maintenance margin protects against defaults
- Position limits can be implemented
- Emergency pause for both contracts
- Audit trails for all transactions

## Integration Points

While contracts are independent, the workflow connects them:

1. Oracle publishes regional yield indices
2. Traders monitor indices for opportunities
3. Futures contracts reference specific regions
4. Positions marked-to-market using current indices
5. At expiry, owner queries oracle for final index
6. Settlement processed using final index value

## Future Enhancements

- Multi-oracle consensus mechanisms
- Weighted average indices from multiple satellites
- Options contracts on yield futures
- Spread trading between regions
- Weather derivatives integration
- Automated market makers for liquidity
- Mobile apps for farmers
- Integration with agricultural insurance

## Deployment Checklist

- [x] Contracts pass clarinet check
- [x] No cross-contract dependencies
- [x] Access control implemented
- [x] Emergency mechanisms in place
- [x] Documentation complete
- [ ] Unit tests written and passing
- [ ] Integration tests completed
- [ ] Oracle data feed integration
- [ ] Security audit conducted
- [ ] Economic model validation

## Impact

This implementation enables:

- **Financial Inclusion**: Brings agricultural derivatives to smallholder farmers
- **Price Discovery**: Transparent, satellite-based crop performance metrics
- **Risk Transfer**: Efficient hedging mechanisms for yield uncertainty
- **Market Efficiency**: Reduces information asymmetry in agricultural markets
- **Innovation**: First satellite-based on-chain agricultural futures

## Notes

- All index values scaled 0-10,000 for integer precision
- Uses `burn-block-height` for Bitcoin block alignment
- Historical data limited to 10 readings per region for efficiency
- Margin calculations use basis points (20% = 2000 bps)
- Position size uses int type (positive = long, negative = short)
- Settlement requires owner to initiate (oracle independence)
- P&L calculated as: position_size × (exit_index - entry_index)
