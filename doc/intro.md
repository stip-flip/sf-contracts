# Stip & Flip (SF) - Technical Design

*Also known as "v3perp" during development - a perpetual protocol inspired by Uniswap V3's concentrated liquidity model.*

## Overview

Stip & Flip (SF) is a perpetual derivatives protocol that combines concentrated liquidity provisioning with a unique **no-liquidation** leverage model. Built originally for Ethereum Classic (ETC), it enables traders to gain exposure to synthetic assets without the risk of forced liquidations.

## Key Innovations

### 1. No Liquidation Risk
Unlike traditional perpetual protocols (GMX, dYdX), SF uses **power perpetuals** - traders hold tokens representing leveraged exposure (BTC², BTC³) rather than margin positions. Your position cannot be liquidated because you own the asset outright.

### 2. Concentrated Liquidity for Perps
Liquidity Providers (LPs) deposit collateral across specific **Funding Rate (FR)** ranges, similar to how Uniswap V3 LPs concentrate around price ranges. This creates:
- Capital efficiency - LPs choose their risk/reward profile
- Market-driven funding rates - no centralized rate-setting
- Natural hedging - LPs can target specific funding rate bands

### 3. Round-Based Settlement
All trades settle at oracle price rounds (not instantly). This eliminates:
- Front-running by MEV bots
- Oracle latency attacks  
- LP front-running of trader exits

Traders enter/exit in two steps: **Submit** → Wait 1 round → **Claim**.

## How It Works

### The Funding Rate Axis

Imagine a Uniswap V3 liquidity chart, but instead of price on the x-axis, we have **Funding Rate** (ticks):

```
Liquidity
    │
    │    ┌───┐
    │    │   │  ← Active Liquidity (all below current FR)
    │  ┌─┘   │
    │  │     │
    │┌─┘     │
    └┴───────┴──→ Funding Rate (ticks)
           ↑
       Current FR
```

**Key difference from UniV3:**
- UniV3: Only liquidity in the current active tick earns fees
- SF: **All liquidity below the current FR** is "active" and earns fees equally

### Trader Mechanics

**Entering a Position:**
1. Trader deposits ETC collateral
2. In exchange, receives Stip (long) or Flip (short) tokens
3. Tokens are minted at the next oracle round settlement

**The Share Formula:**
```
sharesMinted = amountDeposited * totalShares / (totalLiquidities + poolDebt)
```

Where:
- `totalShares` = Total shares outstanding in the pool
- `totalLiquidities` = Total active LP collateral
- `poolDebt` = Any shortfall from previous trader wins

**Exiting a Position:**
```
amountReceived = sharesBurned * (totalLiquidities + poolDebt) / totalShares
```

Trader PnL is automatically reflected in the pool ratio changes between entry and exit.

### Liquidity Provider Mechanics

LPs deposit collateral at specific funding rate ticks:
- **Below current FR**: Liquidity is "active" - earning fees and exposed to trader PnL
- **Above current FR**: Liquidity is "inactive" - idle but available if FR rises

LPs can:
- Choose their risk band (e.g., "only provide liquidity at FR > 5%")
- Go long-only, short-only, or both (delta neutral)
- Earn swap fees + funding rate payments from traders

### Pool Rebalancing

When the oracle updates with a new price:

1. **Calculate trader PnL** since last update
2. **Secure/Release liquidity**: Move collateral between ticks to match trader obligations
3. **Update Funding Rate**: FR moves based on utilization (more traders = higher FR)
4. **Distribute fees**: Swap fees and FR payments accrue to active LPs

### Debt Mechanism

If trader wins exceed LP liquidity, the pool enters **debt**:
- **Trader protection**: Your principal is always safe
- **Profit haircut**: Debt reduces trader profits proportionally (debt% × profit)
- **Natural resolution**: High FR attracts new LPs, traders exiting at loss reduces debt

Example:
- You invest: 10 ETC
- Position value: 15 ETC (5 ETC profit)
- Pool debt: 20%
- You receive: 10 + (5 × 0.8) = **14 ETC**

Or wait for debt to resolve and receive full **15 ETC**.

## Leverage Without Liquidation

SF offers three leverage types:

| Type | Formula | Exposure |
|------|---------|----------|
| **NONE** | BTC¹ | 1x spot |
| **SQUARED** | BTC² | 2x effective |
| **CUBED** | BTC³ | 3x effective |

**Why no liquidations?** 
Traditional perps: You borrow 3x, price drops 33% → liquidated.
SF: You own BTC³ tokens. Price drops 33% → tokens worth less, but **you still own them**. No forced closure.

## Technical Parameters

### Tick System
- **MIN_TICK**: -604,460
- **MAX_TICK**: 604,460  
- **Tick spacing**: 1 basis point (0.01%)
- **Effective FR range**: Variable daily rates based on utilization

### Fee Structure
- **Swap fee**: Set per pool (e.g., 0.5%, 1%) based on oracle frequency
- **Oracle fee**: 30% of swap fees go to oracle providers
- **LP fee**: 70% of swap fees to liquidity providers

### Oracle Design
- **Custom incentivized oracle**: Not Chainlink
- **Consensus mechanism**: Data providers stake ETC, accumulate MANA (reputation)
- **Price determination**: Price with most MANA backing wins
- **Slashing**: Incorrect submissions lose stake
- **Security scales with TVL**: More value → more fees → more oracle providers → more decentralization

## Comparison with Other Protocols

| Feature | SF | GMX | dYdX | Squeeth |
|---------|-----|-----|------|---------|
| Liquidation risk | ❌ No | ✅ Yes | ✅ Yes | ❌ No |
| Leverage type | Power perp (², ³) | Margin | Margin | Power perp (²) |
| LP exposure | Concentrated ticks | Shared pool | N/A (orderbook) | Single pool |
| Settlement | Round-based | Instant | Instant | Instant |
| Oracle | Custom incentivized | Chainlink | Off-chain | Chainlink |
| Funding rate | Market-driven | Admin-set | Market-driven | Market-driven |

## Design Philosophy

Every design decision in SF prioritizes:

1. **Immutability**: No admin keys, no upgradeability, no governance
2. **Fairness**: Round-based settlement removes speed advantages
3. **Transparency**: All mechanics on-chain, no hidden parameters
4. **Capital efficiency**: Concentrated liquidity, LPs choose risk bands

## Status

- **Live on Ethereum Classic**: 1.5+ years
- **Fully tested**: 153 comprehensive tests (invariants, edge cases, stress tests)
- **No major incidents**: Contracts deployed and operating as designed

---

*For user guides and trading documentation, see [high_level.md](./high_level.md)*
*For protocol rules and parameters, see [rules.md](./rules.md)*
