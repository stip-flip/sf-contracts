# What is Stip & Flip?

**Stip & Flip (SF)** is a decentralized perpetual exchange where you can trade leveraged exposure to Bitcoin, Ethereum, and other assets - **without worrying about liquidations**.

Built on Ethereum Classic (ETC), SF offers a unique approach to derivatives trading that eliminates one of DeFi's biggest risks: getting liquidated.

---

## The Basics

### Stip = Go Long 📈
Think Bitcoin will go up? Buy **Stip-BTC**.

### Flip = Go Short 📉
Think Bitcoin will go down? Buy **Flip-BTC**.

Both are ERC-20 tokens you can:
- Hold in your wallet
- Transfer to anyone
- Use in other DeFi protocols
- Sell back for ETC anytime

---

## Why Trade on SF?

### ✅ No Liquidation Risk
Traditional perpetuals (GMX, Binance, dYdX) can liquidate you. Price drops 33% with 3x leverage? You're liquidated. Gone. Zero.

**SF is different.** You buy leveraged tokens (BTC², BTC³). If price drops, your tokens are worth less - **but you still own them**. No forced closure. Ever.

### ✅ Fair Settlement
All trades settle at the same price. No front-running. No MEV bots stealing your money. No one gets a speed advantage.

### ✅ True Ownership
Your position is a real token. Send it, save it, use it as collateral elsewhere. It's yours.

### ✅ Transparent Fees
No hidden costs. Funding rates are market-driven, not set by admins.

---

## How Trading Works

### 1. Connect Your Wallet
Use any ETC-compatible wallet (MetaMask, etc.)

### 2. Deposit ETC
This is your collateral. Minimum: 0.001 ETC

### 3. Choose Your Position
| Token | Type | Leverage | Best For |
|-------|------|----------|----------|
| Stip-BTC | Long | 1x (BTC¹) | Bitcoin believers |
| Stip-BTC² | Long | 2x (BTC²) | Bullish, no liquidation worry |
| Stip-BTC³ | Long | 3x (BTC³) | Very bullish, high risk tolerance |
| Flip-BTC | Short | 1x (BTC¹) | Bitcoin skeptics |
| Flip-BTC² | Short | 2x (BTC²) | Bearish, no liquidation worry |
| Flip-BTC³ | Short | 3x (BTC³) | Very bearish |

*Same options available for ETH, USD, DOGE, and more*

### 4. Submit Your Trade
Your order is queued for the next oracle round (usually minutes, depending on the market).

### 5. Claim Your Tokens
After one round, claim your Stip/Flip tokens. Now you own them outright.

### 6. Close When Ready
Sell your tokens back to the pool anytime. Your profit (or loss) is the price change minus funding fees.

---

## Example Trade

**Scenario**: You think Bitcoin will rise 20%.

### Traditional Perp (GMX, etc.)
- Deposit: $1,000
- Leverage: 3x
- Position: $3,000
- **Risk**: If BTC drops 33%, you're liquidated. Lose everything.
- **Result after 20% gain**: $600 profit (minus fees)

### SF with Stip-BTC³
- Deposit: $1,000
- Token: Stip-BTC³ (3x power perpetual)
- **Risk**: If BTC drops 50%, tokens worth less, but you still own them. No liquidation.
- **Result after 20% gain**: ~$600 profit (minus funding fees)

**Same upside. Different downside.**

---

## What Does It Cost?

### Trading Fees
- **Swap fee**: 0.5% - 1% (varies by market)
- Charged once when entering/exiting

### Funding Rate
- Variable cost based on market demand
- If many traders are long, longs pay shorts
- If many traders are short, shorts pay longs
- Updates with each oracle round

### Example Costs
For a $1,000 position held for 1 week:
- Entry fee: ~$5-10
- Exit fee: ~$5-10  
- Funding (estimated): ~$5-20 (depends on market conditions)
- **Total**: ~$15-40

---

## Providing Liquidity (For Advanced Users)

Want to earn fees instead of trading? Become a Liquidity Provider (LP).

### How LPing Works
1. Deposit ETC into a specific funding rate range
2. Earn 70% of trading fees + funding payments from traders
3. Withdraw anytime (subject to round settlement)

### LP Risks
- **Trader PnL**: If traders win, LPs lose (and vice versa)
- **Impermanent loss**: Similar to Uniswap, but based on funding rates
- **Debt scenarios**: Rare, but possible in extreme markets

### Example LP Strategy
- Deposit: $10,000 ETC
- Range: 2% - 5% funding rate
- Only active when FR is above 2%
- Earn fees when FR is in your range

---

## Risks

### For Traders
- **Funding rate volatility**: Costs can vary significantly
- **Debt haircuts**: In extreme scenarios, profits may be reduced (principal always safe)
- **Smart contract risk**: Audited but not bug-proof
- **Oracle risk**: Custom oracle design, though battle-tested for 1.5+ years

### For LPs
- **Trader wins**: LPs take the opposite side of all trades
- **Impermanent loss**: Active liquidity management required
- **Debt absorption**: LPs cover trader wins when liquidity is insufficient

---

## Why Ethereum Classic?

ETC isn't the biggest chain, but it's the **purest**:

- ✅ **Immutable**: Code is law. No admin can change the rules.
- ✅ **Censorship-resistant**: No central authority can freeze your funds.
- ✅ **Proof of Work**: Decentralized security, no staking centralization.
- ✅ **Cheap**: Gas costs pennies, not dollars.

SF chose ETC because these values align: **no admin keys, no upgradeability, no governance**. The protocol is what it is.

---

## Getting Started

### What You Need
1. An ETC wallet (MetaMask configured for ETC)
2. Some ETC for trading + gas
3. The pool address for your desired market

### Quick Start
```
1. Go to [interface URL]
2. Connect wallet
3. Choose market (BTC, ETH, etc.)
4. Choose direction (Stip = long, Flip = short)
5. Choose leverage (¹, ², or ³)
6. Enter amount
7. Submit → Wait 1 round → Claim tokens
```

---

## Comparison: SF vs Alternatives

| | SF | GMX | Binance | dYdX |
|---|-----|-----|---------|------|
| **Liquidation risk** | ❌ None | ✅ Yes | ✅ Yes | ✅ Yes |
| **Decentralized** | ✅ Fully | ✅ Mostly | ❌ No | ⚠️ Hybrid |
| **Token ownership** | ✅ Yes | ❌ No | ❌ No | ❌ No |
| **KYC required** | ❌ No | ❌ No | ✅ Yes | ✅ Yes |
| **Fees** | Medium | Medium | Low | Low |
| **Chain** | ETC | Arbitrum | Centralized | L2 |

---

## Learn More

- **Technical design**: [intro.md](./intro.md)
- **Protocol rules**: [rules.md](./rules.md)
- **Debt mechanism**: [debt.md](./debt.md)
- **Oracle design**: [oracle.md](./oracle.md)

---

*Stip & Flip: Leverage without liquidation. Trade without fear.*
