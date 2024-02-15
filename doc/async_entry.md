### Async Entry

1. On Enter, mint the shares at the current pool ratio, do not send the shares to the enteree.
   On claim, burn/mint the shares difference depending on the pool ratio at the time of the claim. Mint the resulting shares to the enteree.
   pros: Simple
   cons: This will mess up the pool accounting. The pool will virtually rebalance, create debt or accumulate funding rate on a fake TVL until the claim is done, which might happen sooner or later. The problem really is the DEBT.

2. On Enter, mint the shares at the current pool ratio, do not send the shares to the enteree.
   On claim, adjust the averageSharesValue of the enteree then mint the shares to the enteree.
   pros: Simple
   cons: This will mess up the accounting as well. The pool will rebalance and create debt on a fake TVL. The difference will be settled on exit, thanks to the averageSharesValue difference, but until then, the pool will be accounting incorrectly. The problem really is the DEBT.

3. On Enter, lock the amount sent by the trader in the pool.
   On claim, mint the shares at the current pool ratio, the claim will need to be done at the next round, if not, the Enter will be canceled.
   pros: Simple, the pool always account correctly.
   cons: The trader will need to claim AT the next round, or his enter will be canceled. This is not ideal for the trader, but it is the best for the pool accounting.
