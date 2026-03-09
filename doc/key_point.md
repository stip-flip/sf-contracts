### Why Stip & Flip is Important

Bringing real-world assets into DeFi is crucial.

Currently, we rely on custodial stablecoins like USDC and USDT or synthetic assets like DAI and FRAX. Custodial stablecoins suffer from centralization issues: lack of censorship resistance and the need to trust custodians and the banking system, as highlighted by events like the Silicon Valley Bank scare affecting USDC's stability.

Synthetic assets typically do not rely on custodians but may be backed excessively by unstable or questionable assets, which can cause inefficiency and raise the risk of losing their peg to the underlying asset. Additionally, their lack of usage fees may imply indirect costs for users.

In contrast, Stip & Flip are fully backed by the network's native token (ETC) and impose a funding rate, offering a trustless and censorship-resistant alternative, with the potential for competitive rates on popular derivatives.

---

### Why Ethereum Classic (ETC)

ETC has a market cap of ~$3 billion and significant hashrate (largest GPU-mined chain). This makes ETC:

- **Secure**: PoW security with global mining distribution
- **Affordable**: Gas costs pennies compared to Ethereum mainnet
- **Sufficient collateral**: Large enough to back meaningful synthetic assets

Stip & Flip deploys on ETC because it is the most censorship-resistant smart contract platform with a truly immutable history. SF is:

- **Permissionless**: Anyone can deploy new pools tracking any asset
- **Pure**: No custodians, no center points of failure
- **Governance-free**: No token voting, no admin upgrades
- **Decentralized**: No reliance on centralized data providers

We cannot rely on bridges to bring assets to ETC—bridges are inherently centralized and dangerous, as demonstrated by numerous bridge hacks. If we want to bring different assets to ETC, synthetic derivatives are the best approach. That's what Stip & Flip achieves.

Stip & Flip learns from DeFi's mistakes and brings that knowledge to ETC. We hope SF can serve as a solid building block for a new kind of DeFi—one that prioritizes immutability, fairness, and true decentralization.

---

### Oracle Design

Blockchain oracles are currently centralized due to their isolated operation and lack of sustainable financial incentives.

Stip & Flip addresses this by funding its own oracle:
- **30% of swap fees** go to oracle data providers
- **Security scales with TVL**: As a pool gains traction and value, more revenue flows to the oracle
- **More value → More providers → More decentralization**

**How it works**:
1. Data providers stake ETC to submit prices
2. Providers accumulate MANA (reputation) for correct submissions
3. Consensus price = submission with most MANA backing
4. Wrong submissions get slashed (lose stake)
5. Rewards distributed pro-rata based on MANA

This creates a **positive flywheel**:
```
Pool TVL increases
        ↓
More trading fees generated
        ↓
More oracle rewards available
        ↓
More data providers attracted
        ↓
More decentralized and secure oracle
        ↓
More confidence in the protocol
        ↓
Pool TVL increases...
```

The oracle security is directly proportional to the pool's value. No external dependencies, no single points of failure.

---

### The "No Liquidation" Advantage

Traditional perpetuals force you to monitor your position 24/7:
- Market crashes 35% while you sleep → Liquidated
- Exchange glitch → Liquidated  
- Gas spike prevents adding margin → Liquidated

**Stip & Flip eliminates this**:
- Your position is a token you own
- Price can drop to zero
- You still own your tokens
- No forced closure, ever

This is possible through **power perpetuals** (BTC², BTC³) instead of margin borrowing. You trade maximum leverage (3x) for peace of mind.

---

### For the ETC Community

ETC has been the "underdog" chain since 2016. But underdogs have advantages:

1. **True immutability**: No DAO rollbacks, no hard fork bailouts
2. **Code is law**: The original Ethereum vision, maintained
3. **PoW security**: No staking centralization, no validator cartels
4. **Untapped potential**: First serious DeFi protocol on ETC

Stip & Flip chose ETC not despite its size, but because of its principles. The protocol aligns with ETC values: no admin keys, no upgradeability, no governance theater.

**This is ETC's DeFi opportunity**: While Ethereum chases L2 fragmentation and Solana chases speed, ETC can own the niche of **immutable, unstoppable finance**.

---

### Key Differentiators Summary

| Feature | Stip & Flip | Typical DeFi |
|---------|-------------|--------------|
| **Liquidation** | ❌ None | ✅ Yes |
| **Admin keys** | ❌ None | ⚠️ Often yes |
| **Upgradeable** | ❌ No | ✅ Usually |
| **Governance** | ❌ None | ✅ Token voting |
| **Custody** | ❌ None | ⚠️ Sometimes |
| **Chain** | ETC (PoW) | Various (mostly PoS) |

**Stip & Flip: Pure DeFi on the pure chain.**

---

*For technical architecture, see [intro.md](./intro.md)*
*For competitive comparison, see [comparison.md](./comparison.md)*
