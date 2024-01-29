### Async Entry

To avoid trader taking advantage of the latency of the network (oracle latency attack),
We register the amount of shares minted at a given round. The number of shares depends on the ratio between active liquidities and trader liquidities.

This ratio change both on FR accumulation and price swings.

The strategy is for the trader to enter at the previous price, moving the active and trader liquidities accordingly.

The trader will then need to claim the shares at the next round price.

The difference between the price when entering and the price at claim will result in a pro-rata increase of shares.
