# Stip & Flip (SF)

**Leveraged trading without liquidation risk. Built on Ethereum Classic.**

[![Tests](https://img.shields.io/badge/tests-153%20passing-brightgreen)]()
[![License](https://img.shields.io/badge/license-BUSL--1.1-blue)]()
[![Solidity](https://img.shields.io/badge/solidity-0.8.x-blue)]()

---

## What is Stip & Flip?

Stip & Flip is a decentralized perpetual exchange where you can trade leveraged exposure to Bitcoin, Ethereum, and other assets - **without worrying about liquidations**.

Unlike traditional perpetuals (GMX, dYdX, Binance), SF uses **power perpetuals**:
- **Stip-BTC²** = ~2x long exposure (no liquidation)
- **Stip-BTC³** = ~3x long exposure (no liquidation)
- **Flip-BTC** = Short exposure (no liquidation)

Your position is an ERC-20 token you own outright. Price drops 50%? You still own your tokens. No forced closure. Ever.

---

## Key Features

| Feature | Stip & Flip | Traditional Perps |
|---------|-------------|-------------------|
| **Liquidation risk** | ❌ None | ✅ Yes |
| **Leverage** | Up to 3x (power perp) | Up to 50x+ (margin) |
| **Token ownership** | ✅ ERC-20 | ❌ Position IOU |
| **Settlement** | Round-based (fair) | Instant (MEV risk) |
| **LP model** | Concentrated ticks | Shared pool |
| **Oracle** | Custom incentivized | Chainlink |

---

## How It Works

### For Traders

1. **Deposit ETC** as collateral
2. **Choose position**: Stip (long) or Flip (short)
3. **Choose leverage**: ¹ (1x), ² (~2x), or ³ (~3x)
4. **Submit trade**: Queued for next oracle round
5. **Claim tokens**: Own them outright after 1 round
6. **Close anytime**: Sell back to pool for profit/loss

### For Liquidity Providers

1. **Deposit ETC** at specific funding rate ranges
2. **Earn 70%** of trading fees
3. **Earn funding** payments from traders
4. **Choose your risk**: Provide liquidity only at FR > 5%, etc.

---

## Contracts

| Contract | Purpose | Lines |
|----------|---------|-------|
| `Synth.sol` | Main perpetual pool | ~1,000 |
| `SynthFactory.sol` | Deploys new pools | ~50 |
| `Oracle.sol` | Incentivized price oracle | ~450 |
| `TraderPeriphery.sol` | Batch claim helper | ~50 |

---

## Test Coverage

**153 comprehensive tests** covering:

- ✅ Core mechanics (41 tests)
- ✅ Invariant testing (15 tests, 128k calls each)
- ✅ Edge cases & boundaries (71 tests)
- ✅ Economic stress tests (20 tests)
- ✅ Fuzz testing (6 tests)

**All tests passing.**

```bash
forge test
```

---

## Documentation

| Doc | Description |
|-----|-------------|
| [doc/high_level.md](./doc/high_level.md) | User guide |
| [doc/intro.md](./doc/intro.md) | Technical design |
| [doc/comparison.md](./doc/comparison.md) | vs GMX, dYdX, etc. |
| [doc/rules.md](./doc/rules.md) | Protocol parameters |
| [doc/README.md](./doc/README.md) | Full doc index |

---

## Quick Start

### Prerequisites
- Foundry (`forge`)
- ETC for gas and trading

### Install
```bash
git clone <repo>
cd sf-contracts
forge install
```

### Run Tests
```bash
forge test
```

### Deploy (local)
```bash
forge script script/SynthFactory.s.sol --fork-url http://localhost:8545
```

---

## Why Ethereum Classic?

1. **Immutability**: Code is law. No admin can change the rules.
2. **Censorship-resistance**: No central authority can freeze funds.
3. **PoW security**: Decentralized, no staking centralization.
4. **Affordable**: Gas costs pennies.

Stip & Flip aligns with ETC values: **no admin keys, no upgradeability, no governance**.

---

## Safety

- **Live for 1.5+ years** without incidents
- **153 tests** including invariant fuzzing
- **No admin keys**: Immutable contracts
- **Custom oracle**: Decentralized, economic security

**Risks**: See [doc/high_level.md](./doc/high_level.md#risks)

---

## License

Business Source License 1.1 (BUSL-1.1)

See [LICENSE](./LICENSE)

---

**Trade without fear. Stip & Flip.**
