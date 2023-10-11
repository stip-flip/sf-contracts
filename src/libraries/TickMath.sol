// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0 <=0.8.20;

import './LiquidityMath.sol';

import 'forge-std/console.sol';

/// @title Math library for computing sqrt prices from ticks and vice versa
/// @notice Computes sqrt price for ticks of size 1.0001, i.e. sqrt(1.0001^tick) as fixed point Q64.96 numbers. Supports
/// prices between 2**-128 and 2**128
library TickMath {
    /// @dev The minimum tick that may be passed to #getSqrtRatioAtTick computed from log base 1.0001 of 2**-128
    int24 internal constant MIN_TICK = -887272;
    /// @dev The maximum tick that may be passed to #getSqrtRatioAtTick computed from log base 1.0001 of 2**128
    int24 internal constant MAX_TICK = -MIN_TICK;

    /// @dev The minimum value that can be returned from #getSqrtRatioAtTick. Equivalent to getSqrtRatioAtTick(MIN_TICK)
    uint160 internal constant MIN_SQRT_RATIO = 4295128739;
    /// @dev The maximum value that can be returned from #getSqrtRatioAtTick. Equivalent to getSqrtRatioAtTick(MAX_TICK)
    uint160 internal constant MAX_SQRT_RATIO =
        1461446703485210103287273052203988822378723970342;

    int internal constant Q24 = 2 ** 24;

    uint internal constant FR_PRECISION = 1e18;
    int160 internal constant IFR_PRECISION = 1e18;

    function sqrt(uint y) internal pure returns (uint z) {
        if (y > 3) {
            z = y;
            uint x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }

    function getTickAtFR(int160 fr) internal pure returns (int24 tick) {
        // fr precision is 9 decimals
        int frInt = (fr - (fr % IFR_PRECISION)) / IFR_PRECISION;
        tick = int24(frInt);
    }

    // function iToFR(int256 tick) internal pure returns (int256 fr) {
    //     // fr precision is 9 decimals
    //     fr = int256(tick) * 1e9;
    // }

    function iToFR(int tick) internal pure returns (int160 fr) {
        // fr precision is 9 decimals
        fr = int160(tick) * IFR_PRECISION;
    }

    function toFR(uint amount) internal pure returns (uint fr) {
        // fr precision is 9 decimals
        fr = amount * FR_PRECISION;
    }

    function iFromFR(int fr) internal pure returns (int tick) {
        tick = fr / IFR_PRECISION;
    }

    function fromFR(uint fr) internal pure returns (uint amount) {
        amount = fr / FR_PRECISION;
    }

    function deltaFR(int160 fr1, int160 fr2) internal pure returns (uint160) {
        return fr1 > fr2 ? uint160(fr1 - fr2) : uint160(fr2 - fr1);
    }

    /// @dev Returns the amount deposited below and above the currentTick, + the liquidity delta fo all impacted ticks.
    /// @param tickLower The lower tick of the range
    /// @param tickUpper The upper tick of the range
    /// @param liquidityDelta The amount of liquidity to add or remove
    /// @param fr The current tick
    /// @return amount0 The amount of token deposited below the current tick
    /// @return amount1 The amount of token deposited above the current tick
    /// @return liquidityDeltaPerTickX24 The amount of liquidity to add or remove per tick
    function getAmounts(
        int24 tickLower,
        int24 tickUpper,
        int liquidityDelta,
        int160 fr
    )
        public
        pure
        returns (int amount0, int amount1, int liquidityDeltaPerTickX24)
    {
        uint24 tickDelta = LiquidityMath.tickDelta(tickLower, tickUpper);
        // that division will have a rounding error, we need to take it into account when returning the amounts
        liquidityDeltaPerTickX24 = LiquidityMath.liquidityPerTickX24FromTick(
            liquidityDelta,
            tickDelta
        );
        int160 frLower = iToFR(tickLower);

        int160 frUpper = iToFR(tickUpper);

        if (fr < frLower) {
            amount1 = liquidityDelta;
        } else if (fr < frUpper) {
            amount0 = LiquidityMath.liquidityDeltaFromFR(
                LiquidityMath.frDelta(fr, frLower),
                liquidityDeltaPerTickX24
            );

            amount1 = LiquidityMath.liquidityDeltaFromFR(
                LiquidityMath.frDelta(frUpper, fr),
                liquidityDeltaPerTickX24
            );
        } else {
            amount0 = liquidityDelta;
        }
    }
}
