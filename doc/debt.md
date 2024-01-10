A pool can become in debt.

What is a debt?

The pool is in debt when the LP liquidities are too low to cover all the trader PnL.
Imagine that all trader liquidities combined are worth 100 ETC, and the liquidity provider liquidities are only worth 90 ETC, there is not enough liquidity to cover all the trader PnL. The pool is in debt of 10 ETC.

Since the pools are designed around a free market funding rate, the natural way to solve the debt is to have a FR high enough in order to force trader to sell. On a long enough time frame, the debt should resolve itself via high funding rate. A debt is likely the result of a black swan event (price increase or decrease a lot instantly) or if an LP whale suddenly decide to withdraw all his liquidity and is only temporary.

What does that mean for the trader?

The fund invested by the trader are ALWAYS safe. A trader investing 10 ETC will always be able to withdraw his original amount if its position is in profit. The debt will only eat the profit side of the trade. For example the trader invest 10 ETC and the position is in profit of 5 ETC. But the pool debt is at 20%, the trader will be able to withdraw 15 - (5 \* 0.2) = 14 ETC.
Or the trader can decide to wait for the debt to be resolved and withdraw 15 ETC. But that might be unprofitable since FR during a debt crisis will likely be high.

What does that mean for the LP?

The LP will always be able to withdraw its liquidities. Since LP liquidities are auto-compounding (profit and loss automatically accrues in the LP position). The debt does not impact the LP liquidities.

---

Technical implications:

The debt get contracted on LP burn or on price swing.

The debt increase when LP liquidities get too low, we need to track the amount of debt in order to be able to recover it later using accumulated FR or new liquidity coming

Debt increase:

- ~~Trade Enter (new trade are disabled during a debt crisis)~~
- Burn
- Rebalance (price swing)

Debt decrease:

- Trader exit (accepting a loss)
- Mint
- Rebalance (FR accumulating)
