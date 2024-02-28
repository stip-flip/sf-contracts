### MEV issues

The problem:
Since trader post their accumulated FR and PnL when they exit the pool, a liquidity provider will be tempted to deposit some liquidity in the active range in order to pocket the loss of a trader.
A trader exit is done in 2 steps, first the shares are locked, then the PnL is settled at the next round (at the next price).
Locked shares gives LP an overview of which trader are about to leave at the next round (locking shares is not a guaranteed exit), that can be used as an incentive to deposit/withdraw liquidity in the active range. Even worse, when the trader decide to claim, the LP can front-run the transaction in order to pocket (or not pocket) the PnL of the trader.

The solution:

I see 2 scenarios.

1. Give trader a MEV-safe window to claim their PnL, where LP will not be able to withdraw/deposit liquidities. The window would start 10 minutes before the end of a round (to hide the shares locking) and end 10 minutes after the end of the round (to hide the PnL settling).
   pros: simple, let LP deposit/withdraw in one transaction
   cons: LP are not free to withdraw/deposit at any time. MEV is still possible during non MEV-safe window.

2. Give the LP a 2-step process to deposit/withdraw like the trader.
   pros: This would virtually eliminate "short term" MEV. But not totally as an LP could still try to front-run a trader settlement.
   cons: complex, LP are not free to withdraw/deposit at any time. MEV is still possible on the claim transaction.

The perfect solution might need to combine the 2 scenarios, a MEV-safe window + a 2-step process for LP. However, if we combine both, the MEV-safe window can be reduced to 10 minutes at the beginning of each round, and drop the 10 minutes at the end of a round. Since LP will not be able to front-run any exit settlement, hence breaking the incentive to lock shares depending on the current shares-locking of the traders.
