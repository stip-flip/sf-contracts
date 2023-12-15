pragma solidity >=0.8.6;

import './Constants.sol';
import '@solmate/utils/FixedPointMathLib.sol';

import 'forge-std/console.sol';

library Shares {
    /// @notice for each unit of liquidity in the pool and given the pnl snapshot, compute the new shares ratio
    /// @param sharesRatio the current shares to liquidity ratio of the pool
    /// @param fees the fees or trader pnl used to compute the new ratio, from the perspective of the liquidity provider, a trader reporting gains need to pass a negative value and vice-versa
    /// @param totalLiquidities the total active liquidities of the pool
    function computeRatio(
        uint128 sharesRatio,
        int96 fees,
        uint96 totalLiquidities
    ) internal view returns (uint128) {
        console.log('computeRatio');
        console.log(totalLiquidities);
        if (fees == 0) return sharesRatio;
        uint newRatio = FixedPointMathLib.mulDivDown(
            uint96(int96(totalLiquidities) + fees),
            RAY,
            totalLiquidities
        );
        return
            uint128(FixedPointMathLib.mulDivDown(newRatio, sharesRatio, RAY));
    }
}
