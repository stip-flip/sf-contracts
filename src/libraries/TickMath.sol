// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0 <=0.8.20;

import './LiquidityMath.sol';
import './SafeCast.sol';

import 'forge-std/console.sol';

/// @title Math library for computing sqrt prices from ticks and vice versa
library TickMath {
    using SafeCast for int;

    int24 internal constant MIN_TICK = -8386047;
    int24 internal constant MAX_TICK = -MIN_TICK;

    uint internal constant FR_PRECISION = 1e18;
    int internal constant IFR_PRECISION = 1e18;

    using LiquidityMath for int96;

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
        int frInt = (fr - (fr % IFR_PRECISION)) / IFR_PRECISION;
        tick = int24(frInt);
    }

    // function iToFR(int256 tick) internal pure returns (int256 fr) {
    //     // fr precision is 9 decimals
    //     fr = int256(tick) * 1e9;
    // }

    function iToFR(int tick) internal pure returns (int80 fr) {
        // fr precision is 9 decimals
        fr = (tick * IFR_PRECISION).i80();
    }

    function toFR(uint tick) internal pure returns (uint fr) {
        // fr precision is 9 decimals
        fr = tick * FR_PRECISION;
    }

    function iFromFR(int80 fr) internal pure returns (int24 tick) {
        tick = (fr / IFR_PRECISION).i24();
    }

    function fromFR(uint fr) internal pure returns (uint tick) {
        tick = fr / FR_PRECISION;
    }

    function deltaFR(int80 fr1, int80 fr2) internal pure returns (uint80) {
        return
            uint80(
                fr1 > fr2
                    ? uint(int(fr1) - int(fr2))
                    : uint(int(fr2) - int(fr1))
            );
    }

    /// @dev Returns the amount deposited below and above the currentTick, + the liquidity delta fo all impacted ticks.
    /// @param tickLower The lower tick of the range
    /// @param tickUpper The upper tick of the range
    /// @param liquidityDelta The amount of liquidity to add or remove
    /// @param fr The current tick
    /// @return amount0X24 The amount of token deposited below the current tick
    /// @return amount1X24 The amount of token deposited above the current tick
    /// @return liquidityDeltaPerTickX24 The amount of liquidity to add or remove per tick
    function getAmounts(
        int24 tickLower,
        int24 tickUpper,
        int96 liquidityDelta,
        int80 fr
    )
        public
        pure
        returns (
            int amount0X24,
            int amount1X24,
            int128 liquidityDeltaPerTickX24
        )
    {
        uint24 tickDelta = LiquidityMath.tickDelta(tickLower, tickUpper);
        // that division will have a rounding error, we need to take it into account when returning the amounts
        liquidityDeltaPerTickX24 = LiquidityMath.liquidityPerTickX24FromTick(
            liquidityDelta,
            tickDelta
        );
        int80 frLower = iToFR(tickLower);

        int80 frUpper = iToFR(tickUpper);

        if (fr < frLower) {
            amount1X24 = liquidityDelta.x24();
        } else if (fr < frUpper) {
            amount0X24 = LiquidityMath.liquidityDeltaFromFRX24(
                LiquidityMath.frDelta(fr, frLower),
                liquidityDeltaPerTickX24
            );

            amount1X24 = LiquidityMath.liquidityDeltaFromFRX24(
                LiquidityMath.frDelta(frUpper, fr),
                liquidityDeltaPerTickX24
            );
        } else {
            amount0X24 = liquidityDelta.x24();
        }
    }
}
