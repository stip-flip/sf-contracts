// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.5.0 <=0.8.20;
import './LowGasSafeMath.sol';
import './SafeCast.sol';
import './TickMath.sol';
import './LiquidityMath.sol';
import './Position.sol';
import './TickBitmap.sol';
import './Constants.sol';

/// @title Tick
/// @notice Contains functions for managing tick processes and relevant calculations
library Tick {
    using TickBitmap for mapping(int16 => uint);
    using LowGasSafeMath for int;
    using SafeCast for int;

    // info stored for each initialized individual tick
    struct Info {
        // the total position liquidity that references this tick
        // uint liquidityGross;
        // amount of net liquidity added (subtracted) when tick is crossed from left to right (right to left),
        int128 netLiquidityPerTickX24;
        // fee growth accumulated after the tick went in range (useful when calculating fee accumulating for all tick above the current tick)
        // takes into account the case where that tick is partially filled
        // per unit of liquidity WAD
        int80 feeGrowthInside;
        // fee growth accumulated before the tick went in rangen(useful when calculating fee accumulating for all tick below the current tick)
        // per
        int80 feeGrowthOutside;
        // wether the tick is initialized and is used to compute the fee growth
        bool initialized;
    }

    /// @notice Derives max liquidity per tick from given tick spacing
    /// @dev Executed within the pool constructor
    /// @param tickSpacing The amount of required tick separation, realized in multiples of `tickSpacing`
    ///     e.g., a tickSpacing of 3 requires ticks to be initialized every 3rd tick i.e., ..., -6, -3, 0, 3, 6, ...
    /// @return maxLiquidityPerTick The maximum amount of liquidity that can be stored in a tick
    // function tickSpacingToMaxLiquidityPerTick(
    //     int24 tickSpacing
    // ) internal pure returns (uint128 maxLiquidityPerTick) {
    //     int24 minTick = (TickMath.MIN_TICK / tickSpacing) * tickSpacing;
    //     int24 maxTick = (TickMath.MAX_TICK / tickSpacing) * tickSpacing;
    //     uint24 numTicks = uint24((maxTick - minTick) / tickSpacing) + 1;
    //     maxLiquidityPerTick = type(uint128).max / numTicks;
    // }

    struct FeeGrowthInsideParams {
        int80 pnl;
        int24 tick;
        int24 tickSpacing;
        int24 tickLower;
        int24 tickUpper;
        uint96 liquidity; // the total liquidity of the position
    }

    /// @notice Retrieves fee growth data
    /// @param self The mapping containing all tick information for initialized ticks
    /// @param tickBitmap The mapping for initialised ticks
    /// @param params The parameters for calculating fee growth
    /// @return feeGrowthInside The all-time fee growth, inside the position's tick boundaries, per unit of liquidities
    function getFeeGrowthInside(
        mapping(int24 => Tick.Info) storage self,
        mapping(int16 => uint) storage tickBitmap,
        FeeGrowthInsideParams memory params
    ) internal view returns (int80 feeGrowthInside) {
        require(params.tickUpper > params.tickLower, 'TLU');
        uint24 tickDelta = uint24(params.tickUpper - params.tickLower);
        while (params.tickLower < params.tickUpper) {
            int24 tickNext = tickBitmap.nextInitializedTick(
                params.tickLower,
                params.tickSpacing,
                false
            );
            if (tickNext < params.tick) {
                // the tick delta is fully below the active tick, formula will be PnL - tickNext.feeGrowthOutside
                feeGrowthInside += (params.pnl -
                    self[tickNext].feeGrowthOutside) > 0
                    ? int(
                        FixedPointMathLib.mulDivDown(
                            uint24(tickNext - params.tickLower),
                            uint80(
                                params.pnl - self[tickNext].feeGrowthOutside
                            ),
                            tickDelta
                        )
                    ).i80()
                    : -int(
                        FixedPointMathLib.mulDivDown(
                            uint24(tickNext - params.tickLower) *
                                params.liquidity,
                            uint80(
                                self[tickNext].feeGrowthOutside - params.pnl
                            ),
                            tickDelta
                        )
                    ).i80();
            } else {
                // the tick delta is above or wrapping the current tick
                feeGrowthInside += self[tickNext].feeGrowthInside > 0
                    ? int(
                        FixedPointMathLib.mulDivDown(
                            uint24(tickNext - params.tickLower),
                            uint80(self[tickNext].feeGrowthInside),
                            tickDelta
                        )
                    ).i80()
                    : -int(
                        FixedPointMathLib.mulDivDown(
                            uint24(tickNext - params.tickLower),
                            uint80(-self[tickNext].feeGrowthInside),
                            tickDelta
                        )
                    ).i80();
            }
            params.tickLower = tickNext;
        }
    }

    struct UpdateParams {
        int24 tick;
        int24 currentTick;
        int24 tickSpacing;
        uint24 tickDelta;
        int96 liquidityDelta;
        int80 pnl;
        bool upper;
    }

    /// @notice Updates a tick and returns true if the tick was flipped from initialized to uninitialized, or vice versa
    /// @param self The mapping containing all tick information for initialized ticks
    /// @param tickBitmap the mapping for initialised ticks
    /// @param params The parameters for updating a tick
    /// @return flipped Whether the tick was flipped from initialized to uninitialized, or vice versa
    function update(
        mapping(int24 => Tick.Info) storage self,
        mapping(int16 => uint) storage tickBitmap,
        UpdateParams memory params
    ) internal returns (bool flipped) {
        Tick.Info storage info = self[params.tick];

        flipped = !info.initialized;
        // if that tick was never initialized, start accounting for the pnl
        if (!info.initialized) {
            if (params.pnl != 0) {
                int24 nextTick = tickBitmap.nextInitializedTick(
                    params.tick,
                    params.tickSpacing,
                    false
                );
                if (params.tick > params.currentTick) {
                    // if the tick is above the active tick, we take the feeGrowthInside of the next tick
                    info.feeGrowthInside = self[nextTick].feeGrowthInside;
                } else {
                    if (nextTick > params.currentTick) {
                        // if the tick is in the active range, do the accounting as if it was freshly swapped
                        info.feeGrowthOutside =
                            params.pnl -
                            self[nextTick].feeGrowthInside;
                    } else {
                        // if below the active range, we take the feeGrowthOutside of the next tick
                        info.feeGrowthOutside = self[nextTick].feeGrowthOutside;
                    }
                }
            }
            info.initialized = true;
        }

        // info.liquidityGross = liquidityGrossAfter;
        int netLiquidityPerTickX24 = LiquidityMath.liquidityPerTickX24FromTick(
            params.liquidityDelta,
            params.tickDelta
        );
        // when the lower (upper) tick is crossed left to right (right to left), liquidity must be added (removed)
        info.netLiquidityPerTickX24 = params.upper
            ? int(info.netLiquidityPerTickX24)
                .sub(netLiquidityPerTickX24)
                .i128()
            : int(info.netLiquidityPerTickX24)
                .add(netLiquidityPerTickX24)
                .i128();
    }

    /// @notice Clears tick data
    /// @param self The mapping containing all initialized tick information for initialized ticks
    /// @param tick The tick that will be cleared
    function clear(
        mapping(int24 => Tick.Info) storage self,
        int24 tick
    ) internal {
        delete self[tick];
    }

    /// @notice Transitions to next tick as needed by price movement
    /// @param self The mapping containing all tick information for initialized ticks
    /// @param tick The destination tick of the transition
    /// @param feeGrowthGlobal The all-time global fee growth, per unit of liquidity
    /// @param exit The direction of the transition, if true we are going right to left
    /// @return netLiquidityPerTickX24 The amount of liquidity added (subtracted) when tick is crossed from left to right (right to left)
    function cross(
        mapping(int24 => Tick.Info) storage self,
        int24 tick,
        int80 feeGrowthGlobal,
        bool exit
    ) internal returns (int netLiquidityPerTickX24) {
        Tick.Info storage info = self[tick];
        if (exit) {
            info.feeGrowthInside = feeGrowthGlobal - info.feeGrowthOutside;
        } else {
            info.feeGrowthOutside = feeGrowthGlobal - info.feeGrowthInside;
        }
        netLiquidityPerTickX24 = info.netLiquidityPerTickX24;
    }
}
