# Stip & Flip vs Competitors

A detailed comparison of Stip & Flip against leading perpetual protocols.

---

## Quick Comparison Table

| Feature | SF | GMX | dYdX | Binance Futures | Squeeth |
|---------|-----|-----|------|-----------------|---------|
| **Liquidation Risk** | ❌ None | ✅ Yes | ✅ Yes | ✅ Yes | ❌ None |
| **Leverage Type** | Power perp (², ³) | Margin | Margin | Margin | Power perp (²) |
| **Max Leverage** | 3x effective | 50x | 20x | 125x | 2x effective |
| **Settlement** | Round-based | Instant | Instant | Instant | Instant |
| **Chain** | ETC | Arbitrum/AVAX | dYdX Chain | Centralized | Ethereum |
| **Decentralized** | ✅ Fully | ✅ Mostly | ⚠️ Hybrid | ❌ No | ✅ Fully |
| **KYC Required** | ❌ No | ❌ No | ✅ Yes | ✅ Yes | ❌ No |
| **Token Ownership** | ✅ ERC-20 | ❌ Position | ❌ Position | ❌ Account | ✅ ERC-20 |
| **LP Model** | Concentrated ticks | Shared GLP pool | N/A (orderbook) | N/A | Single pool |
| **Funding Rate** | Market-driven | Admin-set | Market-driven | Admin-set | Market-driven |
| **Oracle** | Custom incentivized | Chainlink | Off-chain STARKs | Internal | Chainlink |
| **Live Since** | 2022 | 2021 | 2020 | 2017 | 2022 |

---

## Detailed Breakdown

### 1. Liquidation Risk

**The Problem with Traditional Perps**

| Scenario | Traditional (GMX, Binance) | SF |
|----------|---------------------------|-----|
| You have | $1,000 | $1,000 |
| You trade | 3x long BTC | Stip-BTC³ |
| BTC drops 35% | 💥 **Liquidated** | 😐 Tokens worth less |
| Your result | $0 | Still own tokens |

**Why SF Has No Liquidations**
- You don't borrow money
- You buy a token (Stip-BTC³) that represents leveraged exposure
- Token value goes up/down with BTC³
- You own it outright - no one can take it

**Trade-off**: 
- Traditional: Higher max leverage (50x+) but liquidation risk
- SF: Lower max leverage (3x) but sleep soundly

---

### 2. Leverage Mechanics

#### Traditional Margin (GMX, dYdX, Binance)
```
You deposit: $1,000
You borrow: $2,000
Position size: $3,000

If value drops 33% → Your collateral = $0 → Liquidated
```

#### Power Perpetual (SF, Squeeth)
```
You deposit: $1,000
You receive: Stip-BTC³ tokens
Token value: BTC³ exposure

If BTC drops 33% → Tokens worth ~70% less → You still own them
```

**Key difference**: 
- Margin = borrowed money (can be force-closed)
- Power perp = synthetic asset (you own it)

---

### 3. Settlement Speed

| Protocol | Speed | Trade-off |
|----------|-------|-----------|
| **Binance** | Instant | Centralized, can freeze |
| **GMX** | ~1 block | Fast but MEV possible |
| **dYdX** | ~1 block | Fast but L2 sequencers |
| **SF** | 1-2 rounds (minutes-hours) | Slow but fair, no MEV |

**SF's Round-Based Settlement**
- Pro: No front-running, no MEV, fair price for all
- Con: Can't trade instantly, must wait for oracle round

**Best for**: Position traders, not scalpers

---

### 4. LP (Liquidity Provider) Model

#### GMX: Shared Pool (GLP)
- LPs deposit into one big pool
- Exposed to ALL markets on GMX
- Pro: Simple, diversified
- Con: Can't choose risk, exposed to meme coins

#### SF: Concentrated Ticks
- LPs choose specific funding rate ranges
- Choose specific markets
- Pro: Custom risk/reward, no unwanted exposure
- Con: Requires active management

**Example**: 
- On GMX, if SHIB goes crazy, all LPs take the risk
- On SF, you only LP for BTC and ETH, ignore SHIB

---

### 5. Funding Rate Mechanism

| Protocol | How Set | Frequency |
|----------|---------|-----------|
| **GMX** | Admin parameters | Every hour |
| **Binance** | Exchange internal | Every 8 hours |
| **dYdX** | Market (premium to spot) | Continuous |
| **SF** | Market (utilization) | Every oracle round |
| **Squeeth** | Market (rebalancing) | Continuous |

**SF's Approach**: Funding Rate is a direct measure of pool utilization
- Many longs, few shorts → High FR (longs pay)
- Balanced → Low FR
- Many shorts, few longs → Negative FR (shorts pay)

---

### 6. Oracle Design

| Protocol | Oracle | Trust Model |
|----------|--------|-------------|
| **Binance** | Internal | Fully trusted |
| **GMX** | Chainlink + aggregators | Semi-trusted |
| **dYdX** | Off-chain STARK proofs | Cryptographic |
| **SF** | Custom incentivized | Economic game theory |
| **Squeeth** | Chainlink | Semi-trusted |

**SF's Custom Oracle**
- Anyone can submit prices (with stake)
- MANA (reputation) determines "correct" price
- Slashing for wrong prices
- Security scales with pool value (more TVL = more fees = more providers)

**Trade-off**:
- Chainlink: Proven, but centralized signers
- SF: Fully decentralized, but newer design

---

### 7. Token Ownership

| Protocol | What You Own |
|----------|-------------|
| **SF** | ERC-20 token (transferable, fungible) |
| **Squeeth** | ERC-20 token (transferable, fungible) |
| **GMX** | Internal position (IOU in contract) |
| **dYdX** | Internal position (account-based) |
| **Binance** | Database entry (exchange-controlled) |

**SF/Squeeth advantage**: Your position is a real token. Send it, use it as collateral, save it for years.

---

## When to Use Each

### Use Stip & Flip If:
- ✅ You want leverage WITHOUT liquidation risk
- ✅ You hold positions for days/weeks (not minutes)
- ✅ You value true ownership (ERC-20 tokens)
- ✅ You believe in ETC or want cheap fees
- ✅ You're providing liquidity and want to choose your risk

### Use GMX If:
- ✅ You want high leverage (10x-50x)
- ✅ You accept liquidation risk for more upside
- ✅ You want instant execution
- ✅ You're on Arbitrum/AVAX ecosystem

### Use dYdX If:
- ✅ You want orderbook experience
- ✅ You're OK with KYC
- ✅ You want fast, cheap L2 execution
- ✅ You're doing sophisticated strategies

### Use Binance If:
- ✅ You want lowest fees
- ✅ You're OK with centralization/KYC
- ✅ You want instant liquidity
- ⚠️ But remember: Not your keys, not your coins

### Use Squeeth If:
- ✅ You're on Ethereum mainnet
- ✅ You want ETH² specifically
- ✅ You accept higher gas costs

---

## Summary: SF's Unique Position

Stip & Flip sits in a unique niche:

```
Decentralized ←———————————————————————→ Centralized
     SF, Squeoth    GMX    dYdX    Binance
        ↑
   No liquidation
   Power perpetuals
   Concentrated LP
   Round settlement
```

**SF is the ONLY protocol offering**:
1. ✅ No liquidation risk (power perpetuals)
2. ✅ Fully decentralized (no admin keys)
3. ✅ On PoW chain (ETC)
4. ✅ Concentrated LP ticks (Uniswap V3-style)
5. ✅ Custom incentivized oracle

**Trade-offs**:
- ⚠️ Lower max leverage (3x vs 50x)
- ⚠️ Slower settlement (round-based)
- ⚠️ Smaller ecosystem (ETC vs Ethereum L2s)

---

*For technical details, see [intro.md](./intro.md)*
*For user guides, see [high_level.md](./high_level.md)*
