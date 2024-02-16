### Exit and Claim

There is 5 scenarios possible.

1. Exit all the shares on exit, with the last price. Then adjust the PnL by settling it to the liquidityProvider.
   pros: simple, the pool always account correctly.
   cons: the pnl adjustment might fail, if totalLiquidities in the pool is lower than the adjusted PnL, (if the PnL is a win for the trader). We would not be able to settle the PnL. It might also be a hard pill to swallow for the liquidityProvider. It is not a fair accounting.

2. Exit all the shares on exit, with the last price. Then adjust the PnL by settling it to the dataProvider.
   pros: simple, the pool always account correctly.
   cons: We might have a temporary negative accounting in the pool, if the oracle fees can't cover the pnl adjustment. Also it transform the oracle fees into a liability, a treasury that needs to be managed. It is not "capital efficient".

3. On Exit settle only the temporary PnL, Do not burn any shares. On claim, burn the shares and settle the adjusted PnL.
   pros: no temporary negative accounting, no treasury to manage.
   cons: Complex, particularly with the pool debt management. The PnL settling might increase the debt, that will then impact other exiting traders incorectly. FR keeps accumulating until claim.

4. On exit, burn all the shares, settle the temporary PnL, have a shared funds among all liquidityProvider that will be exposed to the PnL adjustment. On claim, settle the adjusted PnL to that common funds.
   pros: Accounting is good at all times
   cons: increased complexity, have another kind of accounting among all liquidityProvider, even those that were inactive at the time.

5. On exit, burn all the shares, settle the temporary PnL, have a shared funds among all dataProvider (it exist already) that will be exposed to the PnL adjustment. On claim, settle the adjusted PnL to that common funds.
   pros: Accounting is good at all times
   cons: The data provider might have some loss on some rounds, which is not ideal, but so do have liquidity providers.

6. On Exit, lock the shares that you wish to exit. On claim, burn the shares and settle the PnL at the current pool ratio, the claim will need to be done at the next round, if not, the Exit will be canceled.
   pros: Simple, the pool always account correctly.
   cons: The PnL is settled at the next round, which give the liquidity provider the opportunity to exit BEFORE a bad PnL is settled.
   The trader will need to claim **at the next round**, or its exit will be canceled. This is not ideal for the trader, but it is best for the pool accounting.
