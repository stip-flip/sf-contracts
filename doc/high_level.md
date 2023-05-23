What is Stup & Flip ?

Stup & Flip is a perpetual protocol, built around concentrated liquidities and pool isolation. It is similar to univ3 as each pool is isolated, trader swap between 2 fully fungible assets, and it address both trader and liquidity provider needs separately.

As a liquidity provider, I will provide liquidity accross a funding rate range, I will be able to earn fees in the whole range, ie my liquidities are available from 0 to 1% funding rate, I will earn fees as soon as the funding rate is above 0%. My liquidity will remain fully or partially active as long as the funding rate is above 0%, it can also be 2 or 10% in which case my profit will accumulate at the current funding rate, no matter in which range my liquidity are provided as long as the current funding is above my range.

As a trader, you will have the choice to swap between 2 assets.
Stup & Flip use the same token for all its pools. The network native token it is deployed on.
A stup token is a token shorting the underlying perpetual, a flip token is a token longing the underlying perpetual, ie I want to short the bitcoin price on the ethereum network, I will swap my ETH for Stup-BTC.
Stup-BTC is a plain full ERC-20 token, meaning you can send it to anyone, lock is as collateral etc. To close my position, I will swap back my Stup-BTC for ETH.
Stup & Flip tokens are exposed to the price of the underlying asset and the funding rate.
When swapping for an S&F token, I will pay swap fees to the liquidity providers, and move the funding rate up.
As a trader, swapping to an S&F token essentially means minting the token in exchange for my ETH as collateral. Since a perpetual is made of 2 parties taking each side of a bet, I need to secure the same amount of ETH from the liquidity provider, that are in effect taking the other side of the bet for a given funding rate. Since liquidity are provided around a funding rate range, the more liquidity I need, the higher the funding rate will move as a result.
So entering a pool will increase the funding rate, and exiting a pool will decrease the funding rate. The funding rate is then a result of supply and demand, as it should be.
