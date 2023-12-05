# Block

The reason to come up with block is because of the oracle latency attack issue.

S&F is meant to replicate any kind of financial instrument, and as such, it needs to be able to handle any kind of oracle frequency. Most commodity price are only available once a day. Real Estate for example is even worse. We might want to follow any indecator onchain, such as presidential polls or any other kind of data, for which the frequency is not known in advance.

Blockchain embed their own latency in the form of block time. This means that no matter how fast an oracle might be, the oracle latency attack will always be present. Except if you use a block, in which all transactions are finalised at a given block interval, following the oracle frequency.

## The problem

An Oracle Latency attack is when for example a trader want to take advantage of the old price while knowing that the new price coming will be higher/lower.
Same is true for LP, if they know that the new price will be against them, they will try to leave the pool before the price updates.
There is different angle to tackle this problem:

1/
We try to keep each transaction happening in real time and synchronous. And have the price update in the next block change the amount of liquidity/shares available to claim/deposit.
For traders, we definitely can track the PnL and give them their right amount of shares/liquidities.
For LP though, it is more difficult, because a trader leaving the pool will report a PnL to the appropriate ticks of the pool in the form of a "FeeGrowthInside".
That trader PnL is incorrect at the time of the trade though, since the price variation is not taken into account, and there is no easy way to rewrite the tick at the time of block mining.

2/
We run all the transactions in the block, disregarding the transaction order completely.
The block would run the transaction in that order:

- Rebalance the pool with the new price and accumulated FR since the last block.
- Execute all the trader transactions, entry and exit in one swap, marking the total swap fees and trader PnL in that swap.
- Execute all the liquidity provider transactions, entry and exit. This is guaranteed to be expensive if we need to compute the position PnL for each of them.

## Trader transaction execution

There is 2 kind of trader transaction:

- Entering the pool
- Exiting the pool

When entering the pool, an amount of shares is minted, according to the pool ratio at the time of the transaction. However, the new price needs to be reported to the shares minted. This is done thanks to the block, in which is embeded the price before and after the block is mined, this price variation will be reported 1:1 to the pool ratio and gives us the exact amount of shares owed to the new entrant.

The same thing is true for exitee, the pool ratio is used to translate the amount of shares burned to the amount of liquidities to be sent to the trader. However, this pool ratio needs to be adjusted with the new price, which is done thanks to the block price before and after the mining.

Another thing that we need to pay attention for exitee is the trader PnL that will be reported in the pool.
Since each exit transaction is executed before the price update, the PnL reported in the pool is done at the previous price. (Even though the FR is reported as well).
This means that the PnL reported in the pool is not the PnL of the trader at the time of the transaction, but the PnL of the trader at the price of the previous block with the FR accumulated.

## Liquidity provider transaction execution

The story is a little more complicated for liquidity provider.

Liquidity are added or removed from the pool at the time of the transaction. In the form of shares.

But the total PnL of the pool, of which the shares price depends, needs to be adjusted with the new price, in both case, entrant/sortant.

To do so we need to know what the previous PnL was at the time of entry/exit, we cannot use the total PnL in the pool, we need to recompute this value with the traderPnL accumulated **so far** in the block and adjust that traderPnL with the new price as well.

Another thing we need to know is the average feeGrowthOutside of all the active liquidities. And the tick at which the transaction was submitted (in order to know how much liquidities where active at the time of the transaction).

With all these static information, we can compute the amount of shares actually minted for a new entrant, and the amount of liquidities to be sent to a sortant.
