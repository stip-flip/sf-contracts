Thanks for joining, I'll try to expose a design I came up with while tinkering on the uniV3 code. We'll call that design v3perp.

GMX shortcoming are about the risk management. It seems like GMX is deciding on the funding rate unilaterally (might be wrong).
Providing Liquidity to GMX expose you to all markets, you might want to provide liquidity for only a bunch of them.

The design I came up with is an improvement over GMX risk management. Liquidity provider does not have to be exposed to all the assets at once, they can also define a funding rate under which they will not lend their liquidity, on a per market basis. They can also choose to provide liquidity for shorts or longs, or both (delta neutral?).

The design I'm showing you is covered, most of the design decisions are ultimately driven by technical limitations. They are not supposition, they are all feasibles.

Important points:

You can't have long and short of the same asset under one pool. That is the mistake other perp AMM are making. This is why UniV3 math does not work for perpetuals, at least for the kind of perpetual offered by GMX.

UniV3 is interesting for us not for the math, but for the way they organise liquidities. Having liquidity in ticks and being able to account for fees for each ticks while crossing them.

Here is how we could use some of uniV3 technologies for a new kind of perpetuals. I will use a pool liquidity chart from UniV3. We will use it to illustrate my design and show the difference we have with UniV3.

Take the WBTC/ETH pool here, you can see which tick is active atm, in red. That would be the current FR. on the axis, we would not have the price, we would have the funding rate. In UnI-V3 each tick is a variation of one basis point in price. For us it would be the same but for the FR.

Liquidity active in v3perp, refer to all liquidities below the current FR. They accrue in FR and in swap fees equally. (in UNiV3 only liquidity in the current active tick accrue in fees)

1/ In UniV3, the liquidity active are the one in the red zone. For us liquidity active are all on the left of the red tick, or below the current FR. All the liquidities active have the same funding rate. You can deposit your liquidity at an FR below 0.5, what that effectively means is that your liquidity will be idle below that FR, you won't take the risk to lend your liquidity below that FR. You will however be exposed to the best funding rate if the red tick is way above 0.5.

2/ Trader A would take a position, enter at the current FR, and swap through liquidities, making the FR increase gradually. Let's say trader A took a 1000$ position.

We track TOTAL_TAKER_POSITION and TOTAL_LIQUIDITY_ACTIVE variable in the pool, increasing both by 1000$.
We track FEES_PER_LIQUIDITY and increase it by the swap fee amount from that swap, divided by the freshly increased TOTAL_LIQUIDITY_ACTIVE.

3/ An oracle update will need to secure or release liquidities for the traders. Imagine the price went up 1% between 2 oracle updates. In that case the engine will need to swap through liquidity to secure those liquidities for traders, the liquidity moved by the engine will be worth 1% of the total trader positions or 10$.
The dynamic of a pool would be to have FR increased gradually when trader are winning, and decrease gradually when trader are loosing.
Each swap trigger an FR update checkpoint. 
We track FEES_PER_LIQUIDITY, we increase it by the FR accumulated since the last update (10$), and divide it by TOTAL_LIQUIDITY_ACTIVE. The FR accumulated is added or removed from the amount swapped to secure liquidities, depending if FR is positive or negative.
We track TOTAL_LIQUIDITY_ACTIVE, and increase it by 10$.

4/ In step 2 when trader A minted his position, we gave him an amount of shares. Those shares are minted as follow:

$$
sharesMinted = amount * TOTAL_TAKER_POSITION/TOTAL_LIQUIDITY_ACTIVE.
$$

When the trader exit his position, and the price increased by 1%. The shares he has are worth 1% more.

$$
amount = sharesMinted * TOTAL_LIQUIDITY_ACTIVE/TOTAL_TAKER_POSITION.
$$

So if TOTAL_LIQUIDITY_ACTIVE increase (as in step 3), the shares also increase in value, and vice versa. In effect the trader is 100% exposed to the price of the asset + the swap(premium?) and FR fees.
In step 2 when a trader swap through the liquidities, TOTAL_TAKER_POSITION and TOTAL_LIQUIDITY_ACTIVE are increased equally. However when the engine secure liquidities, only TOTAL_LIQUIDITY_ACTIVE are increased. So we have a difference.

5/Liquidity provider can eventually be liquidated as well. We track FEE_GROWTH_OUTSIDE on each initialized tick. we get fees growth inside a tick by subtracting FEES_PER_LIQUIDITY with FEE_GROWTH_OUTSIDE. It the fees goes too much against the liquidity provider, they might reach 0 and be liquidated, as we can't afford
