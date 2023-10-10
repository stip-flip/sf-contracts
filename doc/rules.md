## Pools

Each market define 2 pools, a long and a short. Liquidities are not shared between pools, ie if I provide liquidity to the long pool, I will not earn fees from the short pool.
Each pool is isolated, ie if I swap for Stup-BTC, I will not affect the Flip-BTC pool.

## Swap fees

Swap fees accumulate at a given rate, ie 1% swap fees.
The swap fees mostly depends on the oracle frequency and sensibility, if the oracle update for each price variation of 1%, swap fees will be set to 1% to avoid oracle latency attack, well known in the defi space.
Swap fees are accumulated by ALL the liquiditie active in the pool, ie if I swap through 0.5 to 1% FR and the total liquidity active before swap is 1000, my swap add 1000 more active liquidities, the swap fees will then be shared by all 2000 liquidities pro-rata.

## Funding rate and active liquidities

Funding rate can varies from -800% up to 800%. It is considered a daily rate.
Funding rate obey a supply and demand mechanism. Each time a trader enter the pool, he will deposit x amount of collateral and secure x amount of LP liquidities.
The LP liquidities being deposited accross a funding rate range, the more liquidities are needed, the higher the funding rate will move.
On each price update, we need to secure or release some active liquidities, to account for the trader winning or loosing money. As a result the funding rate is moving as well.

## Positions

To take a position on a perpetual, you need to swap for a Flip(short) or Stup(long) token. S&F effectively mint the token in exchange for your collateral.
Tokens are fungible, you can send them to anyone, lock them as collateral etc. S&F also allow for leverage, you can swap for more tokens than your collateral, up to a given limit (depending on the swap fees and collateral ratio).
Leverage position have the particularity to keep a debt for a given user, ie if I swap for 2x leverage, I will have a debt of 1x, and I will need to swap back my tokens to repay my debt.
It also make my position liquidatable. As soon as my collateral + liquidation buffer is worth less than my S&F tokens, anyone can liquidate my position and take my collateral amount.
For leverage position, S&F will not allow the trader to send all of his tokens, the protocol will make sure that the trader keep a minimum amount of tokens to avoid liquidation.

## Stup and Flip token valuation

An S&F token is minted on each swap, and burn for each swap back. The value of the S&F token is a result of the ratio between the liquidities provided by LP, and the collateral locked by traders.
Since LP liquidities are updated on each price update, the ratio between the 2 always give us the total trader PnL since the pool inception.
Do not expect Stup-BTC to follow closely the value of 1 BTC for example, S&F tokens are comparable to aToken from Aave or even cToken from Compound, they are a representation of the underlying asset, but they are not the underlying asset.
