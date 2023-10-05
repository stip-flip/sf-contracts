- test scenario where funding rate is negative, make sure the LP are loosing money
- when a trader pnl is negative, make sure he is loosing money, and the LP are gaining money
- when there is price variation, it seems like we are not back to the intitial funding rate
- ~~when there is 2 subsequents LP minting, the FR seems off~~

### LAST IN

When burning liquidity, that accumulated some fees, the FR is impacted, and the pool accounting seems to be messed up after that.

Fees on simple swap on enter, are twice what they should be

In some cases, PNL and fees accumulated shows very strange numbers
