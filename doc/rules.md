## Protocol Rules & Parameters

### Pools

Each market defines 2 pools:
- **Stip pool**: For long positions
- **Flip pool**: For short positions

Liquidities are **not shared** between pools. If you provide liquidity to the Stip-BTC pool, you earn fees only from Stip-BTC traders, not Flip-BTC traders.

Each pool is **isolated**: Trading activity in Stip-BTC does not affect Flip-BTC.

---

## Swap Fees

Swap fees are set per pool based on:
- **Oracle frequency**: How often the oracle updates
- **Market volatility**: Higher volatility = higher fees for protection

**Typical range**: 0.3% - 1.5%

Fee distribution:
- **70%** to Liquidity Providers
- **30%** to Oracle data providers

**Why this matters**: Higher oracle frequency (e.g., every block) needs higher fees to prevent oracle latency attacks. Commodities updating once daily can have lower fees.

---

## Funding Rate & Active Liquidities

### Tick System

Funding Rates are organized in **ticks** (similar to Uniswap V3 price ticks):

| Parameter | Value |
|-----------|-------|
| **MIN_TICK** | -604,460 |
| **MAX_TICK** | 604,460 |
| **Tick spacing** | 1 basis point (0.01%) |

Each tick represents a funding rate level. LPs deposit liquidity at specific ticks, choosing their minimum acceptable funding rate.

### Active vs Inactive Liquidity

- **Active liquidity**: All liquidity in ticks **below** the current Funding Rate
  - Earns fees and funding payments
  - Exposed to trader PnL
  
- **Inactive liquidity**: Liquidity in ticks **at or above** the current Funding Rate
  - Idle (not earning)
  - Protected from trader PnL
  - Becomes active if FR rises into that range

### How Funding Rate Moves

The Funding Rate is **market-driven** (not admin-set):

1. **Traders enter** → More collateral needed → FR rises (swaps through more ticks)
2. **Traders exit** → Collateral released → FR falls
3. **Price updates** → Pool rebalances → FR adjusts based on utilization

**Key difference from traditional perps**: 
- Traditional: Fixed 8-hour funding payments
- SF: Continuous funding rate adjustment based on real-time supply/demand

---

## Positions

### Token Types

To take a position, swap ETC for:

| Token | Direction | Leverage Type |
|-------|-----------|---------------|
| Stip-XXX | Long | Linear (1x) |
| Stip-XXX² | Long | Squared (2x effective) |
| Stip-XXX³ | Long | Cubed (3x effective) |
| Flip-XXX | Short | Linear (1x) |
| Flip-XXX² | Short | Squared (2x effective) |
| Flip-XXX³ | Short | Cubed (3x effective) |

### Position Mechanics

**No Liquidation Risk**: Your position is a token you own outright. Price can drop to zero - you still own the tokens. No forced closure.

**Fungible**: Stip-BTC tokens are standard ERC-20s. Transfer them, use them as collateral, hold them indefinitely.

**PnL Settlement**: When you exit, your profit/loss is calculated based on:
- Entry vs exit price ratio
- Funding fees paid/received during holding period
- Any pool debt (rare, see [debt.md](./debt.md))

---

## Round-Based Settlement

All transactions follow a **2-step process**:

### Step 1: Submit
- Call `enter()`, `exit()`, `mint()`, or `burn()`
- Funds/shares are locked
- Transaction queued for next oracle round

### Step 2: Claim  
- Wait for next oracle round (round N+1)
- Call `claimEnter()`, `claimExit()`, `claimMint()`, or `claimBurn()`
- Position settled at oracle price

**Missed the claim window?** Transaction is canceled and funds returned.

**Why?** Prevents front-running, MEV extraction, and oracle latency attacks.

---

## Leverage Types Explained

### Linear (¹): 1x Exposure
- Position value moves 1:1 with underlying asset
- 1% BTC move = 1% position value change
- Similar to holding spot BTC

### Squared (²): ~2x Effective Exposure  
- Position value moves with square of price change
- 10% BTC move up = ~21% position value gain (1.10² = 1.21)
- 10% BTC move down = ~19% position value loss (0.90² = 0.81)

### Cubed (³): ~3x Effective Exposure
- Position value moves with cube of price change
- 10% BTC move up = ~33% position value gain (1.10³ = 1.331)
- 10% BTC move down = ~27% position value loss (0.90³ = 0.729)

**Note**: These are "power perpetuals" - the leverage is in the token design, not margin borrowing. Hence, **no liquidation risk**.

---

## Token Valuation

Stip & Flip tokens are **not pegged 1:1** to the underlying asset. Their value is determined by:

```
Token Value = Collateral Ratio × Underlying Price × Funding Adjustment
```

Where:
- **Collateral Ratio**: Total LP liquidity / Total trader position
- **Underlying Price**: Oracle price
- **Funding Adjustment**: Cumulative funding rate since token inception

**Comparison**:
- Stip-BTC ≈ aToken from Aave (repricing token)
- NOT like WBTC (1:1 pegged)

Example:
- BTC price: $50,000
- Stip-BTC value: Might be $0.80 or $1.20 depending on pool ratio and funding
- Stip-BTC² value: Non-linear function of BTC price

---

## Oracle Parameters

| Parameter | Typical Value | Description |
|-----------|---------------|-------------|
| **Frequency** | 10 min - 24 hours | How often prices update |
| **Round duration** | 1 min - 1 hour | Window for price submissions |
| **Minimum stake** | 0.1 - 1.0 ETC | Required to submit prices |
| **LP/Trader delay** | 1 min - 5 min | MEV protection window |

Different markets have different oracle settings:
- **Crypto**: Fast (10 min frequency)
- **Commodities**: Slow (24 hour frequency)
- **Custom**: Configurable per market

---

## Safety Parameters

| Parameter | Value | Purpose |
|-----------|-------|---------|
| **MAX_UTILIZATION** | Variable | Max ratio of trader positions to LP liquidity |
| **Debt ceiling** | Implicit | Pool debt cannot exceed total LP liquidity |
| **Tick range** | ±604,460 | Bounds funding rate movement |
| **Minimum order** | 0.001 ETC | Prevents spam/griefing |

---

## Fee Examples

### Example 1: Crypto Market (BTC)
- **Oracle frequency**: 10 minutes
- **Swap fee**: 0.5%
- **Trade size**: 1 ETC
- **Entry cost**: 0.005 ETC (0.5%)
- **Exit cost**: 0.005 ETC (0.5%)
- **Total round-trip**: ~1% + funding

### Example 2: Commodity Market (Gold)
- **Oracle frequency**: 24 hours  
- **Swap fee**: 0.3%
- **Trade size**: 10 ETC
- **Entry cost**: 0.03 ETC (0.3%)
- **Exit cost**: 0.03 ETC (0.3%)
- **Total round-trip**: ~0.6% + funding

---

## Key Differences from Traditional Perps

| Feature | Traditional (GMX, dYdX) | Stip & Flip |
|---------|------------------------|-------------|
| **Leverage** | Margin (borrowed) | Power perp (squared/cubed) |
| **Liquidation** | Yes, at margin level | No, own token outright |
| **Settlement** | Instant | Round-based (2-step) |
| **Funding** | Fixed 8-hour | Continuous market-driven |
| **LP risk** | Shared pool | Concentrated ticks |
| **Ownership** | Position (IOU) | Token (ERC-20) |

---

*For economic mechanisms, see [debt.md](./debt.md) and [block.md](./block.md)*
*For oracle mechanics, see [oracle.md](./oracle.md)*
