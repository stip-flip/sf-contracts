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
        int128 netSharesPerTickX24;
        // liquidity to shares (ratio = liquidity / shares) ratio accumulated after the tick went in range
        // takes into account the case where that tick is partially filled
        // per unit of shares RAY
        uint128 ratioInside;
        // shares to liquidity ratio accumulated before the tick went in range
        // per unit of shares RAY
        uint128 ratioOutside;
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

    struct SharesRatioInsideParams {
        uint128 pnl;
        int24 tick;
        int24 tickSpacing;
        int24 tickLower;
        int24 tickUpper;
        uint96 liquidity; // the total liquidity of the position
    }

    /// @notice Retrieves the average shares ratio accross the full range of liquidities deposited in a position
    /// @param self The mapping containing all tick information for initialized ticks
    /// @param tickBitmap The mapping for initialised ticks
    /// @param params The parameters for calculating fee growth
    /// @return sharesRatio The average shares ratio accross the full range of liquidities deposited in a position
    function getSharesRatioInside(
        mapping(int24 => Tick.Info) storage self,
        mapping(int16 => uint) storage tickBitmap,
        SharesRatioInsideParams memory params
    ) external view returns (uint128 sharesRatio) {
        require(params.tickUpper > params.tickLower, 'TLU');
        uint24 tickDelta = uint24(params.tickUpper - params.tickLower);
        while (params.tickLower < params.tickUpper) {
            int24 tickNext = tickBitmap.nextInitializedTick(
                params.tickLower,
                params.tickSpacing,
                false
            );
            // the "weight" of the current aggregated ratio
            uint24 ratioWeight = tickDelta -
                uint24(params.tickUpper - params.tickLower);
            if (tickNext < params.tick) {
                // the tick delta is fully below the active tick, formula will be PnL / tickNext.ratioOutside
                uint128 ratioInRange_ = uint128(
                    FixedPointMathLib.mulDivDown(
                        params.pnl,
                        RAY,
                        self[tickNext].ratioOutside
                    )
                );
                if (ratioWeight == 0) {
                    sharesRatio = ratioInRange_;
                } else {
                    sharesRatio = uint128(
                        ((sharesRatio * ratioWeight) +
                            (ratioInRange_ *
                                uint24(tickNext - params.tickLower))) /
                            (ratioWeight + uint24(tickNext - params.tickLower))
                    );
                }
            } else {
                // the tick delta is above or wrapping the current tick, we just take the ratioInside of the next tick
                if (ratioWeight == 0) {
                    sharesRatio = self[tickNext].ratioInside;
                } else {
                    sharesRatio = uint128(
                        ((sharesRatio * ratioWeight) +
                            (self[tickNext].ratioInside *
                                uint24(params.tickUpper - tickNext))) /
                            (ratioWeight + uint24(params.tickUpper - tickNext))
                    );
                }
            }
            params.tickLower = tickNext;
        }
    }

    struct SharesRatioInsideAndUpdateParams {
        uint128 pnl;
        int24 tick;
        int24 tickSpacing;
        int24 tickLower;
        int24 tickUpper;
        uint96 liquidity; // the total liquidity of the position
        bool mint; // this function might be called for a mint or a burn
    }

    function getSharesRatioInsideAndUpdate(
        mapping(int24 => Tick.Info) storage self,
        mapping(int16 => uint) storage tickBitmap,
        SharesRatioInsideAndUpdateParams memory params
    ) internal returns (uint128 sharesRatio) {
        require(params.tickUpper > params.tickLower, 'TLU');
        uint24 tickDelta = uint24(params.tickUpper - params.tickLower);
        uint128 previousRatioInRange;

        while (params.tickLower < params.tickUpper) {
            int24 tickNext = tickBitmap.nextInitializedTick(
                params.tickLower,
                params.tickSpacing,
                false
            );
            // the "weight" of the current aggregated ratio
            uint24 ratioWeight = tickDelta -
                uint24(params.tickUpper - params.tickLower);
            uint128 ratioInRange_;
            if (tickNext < params.tick) {
                // the tick delta is fully below the active tick, formula will be PnL / tickNext.ratioOutside
                ratioInRange_ = uint128(
                    FixedPointMathLib.mulDivDown(
                        params.pnl,
                        RAY,
                        self[tickNext].ratioOutside == 0
                            ? uint128(RAY)
                            : self[tickNext].ratioOutside
                    )
                );
                if (ratioWeight == 0) {
                    sharesRatio = ratioInRange_;
                } else {
                    sharesRatio = uint128(
                        ((sharesRatio * ratioWeight) +
                            (ratioInRange_ *
                                uint24(tickNext - params.tickLower))) /
                            (ratioWeight + uint24(tickNext - params.tickLower))
                    );
                }
            } else {
                // the tick delta is above or wrapping the current tick, we just take the ratioInside of the next tick
                ratioInRange_ = self[tickNext].ratioInside == 0
                    ? uint128(RAY)
                    : self[tickNext].ratioInside;
                if (ratioWeight == 0) {
                    sharesRatio = ratioInRange_;
                } else {
                    sharesRatio = uint128(
                        ((sharesRatio * ratioWeight) +
                            (ratioInRange_ *
                                uint24(tickNext - params.tickLower))) /
                            (ratioWeight + uint24(tickNext - params.tickLower))
                    );
                }
            }
            update(
                self,
                tickBitmap,
                UpdateParams({
                    pnl: params.pnl,
                    tick: params.tickLower,
                    currentTick: params.tick,
                    tickSpacing: params.tickSpacing,
                    tickDelta: tickDelta,
                    sharesDelta: params.mint
                        ? int128(
                            (int(
                                int128(ratioInRange_) -
                                    int128(previousRatioInRange)
                            ) * int96(params.liquidity)) / int(RAY)
                        )
                        : int128(
                            (int(
                                int128(ratioInRange_) -
                                    int128(previousRatioInRange)
                            ) * -int96(params.liquidity)) / int(RAY)
                        ),
                    upper: false
                })
            );

            params.tickLower = tickNext;
            previousRatioInRange = ratioInRange_;
        }

        // update the last tick
        update(
            self,
            tickBitmap,
            UpdateParams({
                pnl: params.pnl,
                tick: params.tickLower,
                currentTick: params.tick,
                tickSpacing: params.tickSpacing,
                tickDelta: tickDelta,
                sharesDelta: int128(
                    params.mint
                        ? (int(int128(previousRatioInRange)) *
                            int96(params.liquidity)) / int(RAY)
                        : (int(-int128(previousRatioInRange)) *
                            int96(params.liquidity)) / int(RAY)
                ),
                upper: true
            })
        );
    }

    /// @notice return the current shareRatio in range
    /// always return the upper tick ratioInside because we are always in the active tick when we swap
    function ratioInRange(
        mapping(int24 => Tick.Info) storage self,
        mapping(int16 => uint) storage tickBitmap,
        int24 tick,
        int24 tickSpacing
    ) internal view returns (uint128) {
        int24 tickNext = tickBitmap.nextInitializedTick(
            tick,
            tickSpacing,
            false
        );
        return self[tickNext].ratioInside;
    }

    struct UpdateParams {
        uint128 pnl;
        int24 tick;
        int24 currentTick;
        int24 tickSpacing;
        uint24 tickDelta;
        int128 sharesDelta;
        bool upper;
    }

    /// @notice Updates a tick and returns true if the tick was flipped from initialized to uninitialized, or vice versa
    /// @param self The mapping containing all tick information for initialized ticks
    /// @param tickBitmap the mapping for initialised ticks
    /// @param params The parameters for updating a tick
    function update(
        mapping(int24 => Tick.Info) storage self,
        mapping(int16 => uint) storage tickBitmap,
        UpdateParams memory params
    ) internal {
        Tick.Info storage info = self[params.tick];
        // if that tick was never initialized, start accounting for the pnl
        if (!info.initialized) {
            // checking pnl != 0 because no fees could have accumulated otherwise
            if (params.pnl != 0) {
                int24 nextTick = tickBitmap.nextInitializedTick(
                    params.tick,
                    params.tickSpacing,
                    false
                );
                if (params.tick > params.currentTick) {
                    // if the tick is above the active tick, we take the ratioInside of the next tick
                    info.ratioInside = self[nextTick].ratioInside == 0
                        ? uint128(RAY)
                        : self[nextTick].ratioInside;
                    info.ratioOutside = uint128(RAY);
                } else {
                    if (nextTick > params.currentTick) {
                        // if the tick is in the active range, do the accounting as if it was freshly swapped
                        info.ratioOutside = self[nextTick].ratioInside == 0
                            ? params.pnl
                            : uint128(
                                FixedPointMathLib.mulDivDown(
                                    params.pnl,
                                    RAY,
                                    self[nextTick].ratioInside
                                )
                            );
                    } else {
                        // if below the active range, we take the feeGrowthOutside of the next tick
                        info.ratioOutside = self[nextTick].ratioOutside == 0
                            ? uint128(RAY)
                            : self[nextTick].ratioOutside;
                    }
                    info.ratioInside = uint128(RAY);
                }
            } else {
                // if pnl of the pool is zero, just initialize the ticks with ratio to 1
                info.ratioInside = uint128(RAY);
                info.ratioOutside = uint128(RAY);
            }
            info.initialized = true;
        }

        // info.liquidityGross = liquidityGrossAfter;
        int netSharesPerTickX24 = LiquidityMath.liquidityPerTickX24FromTick(
            params.sharesDelta,
            params.tickDelta
        );
        console.log('shares delta');
        console.logInt(params.sharesDelta);
        // when the lower (upper) tick is crossed left to right (right to left), liquidity must be added (removed)
        info.netSharesPerTickX24 = params.upper
            ? int(info.netSharesPerTickX24).sub(netSharesPerTickX24).i128()
            : int(info.netSharesPerTickX24).add(netSharesPerTickX24).i128();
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
    /// @param pnl The all-time liquidity/shares ratio, per unit of liquidity
    /// @param exit The direction of the transition, if true we are going right to left
    /// @return netSharesPerTickX24 The amount of shares added (subtracted) when tick is crossed from left to right (right to left)
    function cross(
        mapping(int24 => Tick.Info) storage self,
        int24 tick,
        uint128 pnl,
        bool exit
    ) internal returns (int netSharesPerTickX24) {
        Tick.Info storage info = self[tick];
        if (exit) {
            info.ratioInside = uint128(
                FixedPointMathLib.mulDivDown(pnl, RAY, info.ratioOutside)
            );
        } else {
            info.ratioOutside = uint128(
                FixedPointMathLib.mulDivDown(pnl, RAY, info.ratioInside)
            );
        }
        netSharesPerTickX24 = info.netSharesPerTickX24;
    }
}
