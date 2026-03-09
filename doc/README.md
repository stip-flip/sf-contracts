# Stip & Flip Documentation

Welcome to the Stip & Flip (SF) documentation. SF is a decentralized perpetual exchange on Ethereum Classic with no liquidation risk.

## 📚 Documentation Index

### For Users
| Document | Description |
|----------|-------------|
| **[high_level.md](./high_level.md)** | Start here! What is SF, how to trade, fees, risks |
| **[comparison.md](./comparison.md)** | SF vs GMX, dYdX, Binance, Squeeth |
| **[key_point.md](./key_point.md)** | Why SF matters, why ETC, oracle design |

### For Developers & Advanced Users
| Document | Description |
|----------|-------------|
| **[intro.md](./intro.md)** | Technical design, share formulas, mechanics |
| **[rules.md](./rules.md)** | Protocol parameters, fees, token valuation |
| **[block.md](./block.md)** | Round-based settlement design |
| **[debt.md](./debt.md)** | Pool debt mechanism |
| **[mev.md](./mev.md)** | MEV protection design |
| **[oracle.md](./oracle.md)** | Incentivized oracle system |

### Design Rationale
| Document | Description |
|----------|-------------|
| **[async_entry.md](./async_entry.md)** | Why entry is 2-step |
| **[async-exit.md](./async-exit.md)** | Why exit is 2-step |

---

## 🚀 Quick Start

**New to SF?** → Read [high_level.md](./high_level.md)

**Want to understand the tech?** → Read [intro.md](./intro.md)

**Comparing to other perps?** → Read [comparison.md](./comparison.md)

**Providing liquidity?** → Read [rules.md](./rules.md) + [debt.md](./debt.md)

---

## 🎯 Key Concepts

### Stip = Long 📈
Buy Stip-BTC if you think Bitcoin will go up.

### Flip = Short 📉  
Buy Flip-BTC if you think Bitcoin will go down.

### Leverage Types
- **¹** = Linear (1x spot exposure)
- **²** = Squared (~2x effective, no liquidation)
- **³** = Cubed (~3x effective, no liquidation)

### No Liquidation Risk
Unlike GMX, Binance, or dYdX, SF cannot liquidate you. Your position is a token you own outright.

### Round-Based Settlement
All trades settle at oracle price rounds (not instantly). This prevents front-running and MEV.

---

## 📊 Protocol Stats

- **Live since**: 2022 (1.5+ years)
- **Chain**: Ethereum Classic (ETC)
- **Test coverage**: 153 comprehensive tests
- **Markets**: BTC, ETH, USD, DOGE, and more
- **Leverage**: Up to 3x (power perpetuals)

---

## 🔗 Links

- **Contracts**: See `src/` directory
- **Tests**: See `test/` directory  
- **Deployments**: See `addresses/` directory

---

## ⚠️ Important Notes

1. **Positions are tokens**: Stip-BTC is an ERC-20, not a margin position
2. **Not 1:1 pegged**: Token value ≠ underlying price (it's a power perpetual)
3. **Round settlement**: Must claim positions after 1 oracle round
4. **Funding rates**: Variable, market-driven
5. **Debt possible**: Rare, but profits can be reduced during extreme events

---

*Last updated: March 2025*
