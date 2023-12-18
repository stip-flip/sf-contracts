pragma solidity ^0.8.0;

import '../libraries/Tick.sol';
import '../interfaces/IPool.sol';
import '../libraries/Constants.sol';

/// @notice Swap logic lib enables the pool to swap without charging fees, it can goes left to right or right to left
/// depending on the sign of amountToSwap
library SwapLogic {
    using TickBitmap for mapping(int16 => uint);
    using Tick for mapping(int24 => Tick.Info);
    using TickMath for int24;

    using LiquidityMath for uint96;
    using LiquidityMath for uint;

    using SafeCast for uint;
    using SafeCast for int;

    event Swap(
        uint96 liquidityMoved,
        int80 frAfter,
        uint128 liquidityPerTickX24,
        int24 tick
    );

    // the top level state of the swap, the results of which are recorded in storage at the end
    struct SwapState {
        // the amount remaining to be swapped
        uint amountSpecifiedRemainingX24;
        // current funding rate
        int80 fr;
        // the tick associated with the current FR
        int24 tick;
        // the current total liquidities actives
        uint totalLiquiditiesX24;
        uint128 pnl;
        // the current sharesPerTickX24 in range
        uint128 sharesPerTickX24;
    }

    struct StepComputations {
        // the price at the beginning of the step
        int80 frStart;
        // the next tick to swap to from the current tick in the swap direction
        int24 tickNext;
        // how much is being swapped in in this step
        uint liquidityMovedX24;
        // for each step, the translation of sharesPerTickX24 to liquidityPerTickX24
        uint128 liquidityPerTickX24;
    }

    struct SwapParams {
        int96 amountToSwap;
        int80 frLimit;
        int24 tickSpacing;
    }

    function swap(
        IPool.Slot0 storage slot0,
        IPool.Slot1 storage slot1,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        SwapParams memory params
    ) internal returns (uint96 liquidityMoved) {
        bool enter = params.amountToSwap > 0;

        SwapState memory state = SwapState({
            fr: slot0.fr,
            tick: slot1.tick,
            totalLiquiditiesX24: slot0.totalLiquidities.x24(),
            sharesPerTickX24: slot1.sharesPerTickX24,
            pnl: slot0.pnl,
            amountSpecifiedRemainingX24: params.amountToSwap > 0
                ? uint96(params.amountToSwap).x24()
                : uint96(-params.amountToSwap).x24()
        });

        // continue swapping as long as we haven't used the entire input and haven't reached the fr limit
        while (
            state.amountSpecifiedRemainingX24 != 0 && state.fr != params.frLimit
        ) {
            StepComputations memory step;

            step.frStart = state.fr;

            step.tickNext = tickBitmap.nextInitializedTick(
                state.tick,
                params.tickSpacing,
                !enter
            );

            // ensure that we do not overshoot the min/max tick, as the tick bitmap is not aware of these bounds
            if (step.tickNext < TickMath.MIN_TICK) {
                step.tickNext = TickMath.MIN_TICK;
            } else if (step.tickNext > TickMath.MAX_TICK) {
                step.tickNext = TickMath.MAX_TICK;
            }

            int80 frNext = step.tickNext.iToFR();

            // when entering, tickNext is the uppertick, when exiting, tickNext is the previous tick
            // this is why we are only referring to ratioInside in enter, but use ratioInRange for exit
            step.liquidityPerTickX24 = uint128(
                FixedPointMathLib.mulDivDown(
                    state.sharesPerTickX24,
                    enter
                        ? ticks[step.tickNext].ratioInside
                        : Tick.ratioInRange(
                            ticks,
                            tickBitmap,
                            state.tick,
                            params.tickSpacing
                        ),
                    RAY
                )
            );

            step.liquidityMovedX24 = LiquidityMath.liquidityDeltaFromFRX24(
                TickMath.deltaFR(
                    state.fr,
                    (enter ? params.frLimit < frNext : params.frLimit > frNext)
                        ? params.frLimit
                        : frNext
                ),
                step.liquidityPerTickX24
            );

            // if liquidity remaining is higher than liquidity moved, FR after is equal to the next tick
            if (state.amountSpecifiedRemainingX24 >= step.liquidityMovedX24) {
                state.fr = (
                    enter ? params.frLimit < frNext : params.frLimit > frNext
                )
                    ? params.frLimit
                    : frNext;
                state.amountSpecifiedRemainingX24 -= step.liquidityMovedX24;
            }
            // if liquidity remaining is lower that liquidity moved, we compute the FR after the swap
            else {
                step.liquidityMovedX24 = state.amountSpecifiedRemainingX24;
                state.fr = enter
                    ? LiquidityMath.addFRDelta(
                        state.fr,
                        LiquidityMath.deltaFRFromX24(
                            step.liquidityMovedX24,
                            step.liquidityPerTickX24
                        )
                    )
                    : LiquidityMath.subFRDelta(
                        state.fr,
                        LiquidityMath.deltaFRFromX24(
                            step.liquidityMovedX24,
                            step.liquidityPerTickX24
                        )
                    );
                state.amountSpecifiedRemainingX24 = 0;
            }

            if (enter) {
                state.totalLiquiditiesX24 += step.liquidityMovedX24;
            } else {
                state.totalLiquiditiesX24 -= step.liquidityMovedX24;
            }
            computeCrossTickSwap(state, step, ticks, enter);
        }

        // update slot0 and slot1 storage variables
        if (state.tick != slot1.tick) {
            (slot0.fr, slot1.tick) = (state.fr, state.tick);
        } else {
            // otherwise just update the price
            slot0.fr = state.fr;
        }

        if (slot1.sharesPerTickX24 != state.sharesPerTickX24) {
            slot1.sharesPerTickX24 = state.sharesPerTickX24;
        }

        liquidityMoved = ((
            params.amountToSwap > 0
                ? uint96(params.amountToSwap)
                : uint96(-params.amountToSwap)
        ).x24() - state.amountSpecifiedRemainingX24).fromX24().u96();

        slot0.totalLiquidities = state.totalLiquiditiesX24.fromX24().u96();

        emit Swap(liquidityMoved, state.fr, state.sharesPerTickX24, state.tick);
    }

    struct PreviewSwapState {
        // the amount remaining to be swapped
        uint amountSpecifiedRemainingX24;
        // current funding rate
        int80 fr;
        // the tick associated with the current FR
        int24 tick;
        // the current sharesPerTickX24 in range
        uint128 sharesPerTickX24;
    }

    struct PreviewSwapParams {
        int96 amountToSwap;
        int80 frLimit;
        int24 tickSpacing;
    }

    function previewSwap(
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        PreviewSwapState memory state,
        PreviewSwapParams memory params
    ) external view returns (PreviewSwapState memory) {
        bool enter = params.amountToSwap > 0;
        state.amountSpecifiedRemainingX24 = (
            params.amountToSwap > 0
                ? uint96(params.amountToSwap)
                : uint96(-params.amountToSwap)
        ).x24();
        while (
            state.amountSpecifiedRemainingX24 != 0 && state.fr != params.frLimit
        ) {
            StepComputations memory step;

            step.frStart = state.fr;
            // @todo we can most probably further optimize here by using nextInitializedTick
            (step.tickNext) = tickBitmap.nextInitializedTick(
                state.tick, // @todo debug that issue when going backward in the ticks,
                params.tickSpacing,
                params.amountToSwap < 0
            );

            // ensure that we do not overshoot the min/max tick, as the tick bitmap is not aware of these bounds
            if (step.tickNext < TickMath.MIN_TICK) {
                step.tickNext = TickMath.MIN_TICK;
            } else if (step.tickNext > TickMath.MAX_TICK) {
                step.tickNext = TickMath.MAX_TICK;
            }

            int80 frNext = step.tickNext.iToFR();

            // when entering, tickNext is the uppertick, when exiting, tickNext is the previous tick
            // this is why we are only referring to ratioInside in enter, but use ratioInRange for exit
            step.liquidityPerTickX24 = uint128(
                FixedPointMathLib.mulDivDown(
                    state.sharesPerTickX24,
                    enter
                        ? ticks[step.tickNext].ratioInside
                        : Tick.ratioInRange(
                            ticks,
                            tickBitmap,
                            state.tick,
                            params.tickSpacing
                        ),
                    RAY
                )
            );

            step.liquidityMovedX24 = LiquidityMath.liquidityDeltaFromFRX24(
                TickMath.deltaFR(state.fr, params.frLimit),
                step.liquidityPerTickX24
            );

            // if liquidity remaining is higher than liquidity moved, FR after is equal to the next tick
            if (state.amountSpecifiedRemainingX24 >= step.liquidityMovedX24) {
                state.fr = params.frLimit < frNext ? params.frLimit : frNext;
                state.amountSpecifiedRemainingX24 -= step.liquidityMovedX24;
            }
            // if liquidity remaining is lower that liquidity moved, we compute the FR after the swap
            else {
                step.liquidityMovedX24 = state.amountSpecifiedRemainingX24;
                state.fr = enter
                    ? LiquidityMath.addFRDelta(
                        state.fr,
                        LiquidityMath.deltaFR(
                            state.amountSpecifiedRemainingX24,
                            step.liquidityPerTickX24
                        )
                    )
                    : LiquidityMath.subFRDelta(
                        state.fr,
                        LiquidityMath.deltaFR(
                            state.amountSpecifiedRemainingX24,
                            step.liquidityPerTickX24
                        )
                    );
                state.amountSpecifiedRemainingX24 = 0;
            }

            if (state.fr == step.tickNext.iToFR()) {
                state.tick = enter ? step.tickNext : step.tickNext - 1;
                int netSharesPerTickX24 = ticks[step.tickNext]
                    .netSharesPerTickX24;
                if (params.amountToSwap < 0) {
                    netSharesPerTickX24 = -netSharesPerTickX24;
                }
                state.sharesPerTickX24 = LiquidityMath
                    .addDelta(state.sharesPerTickX24, netSharesPerTickX24)
                    .u128();
            } else if (state.fr != step.frStart) {
                state.tick = TickMath.getTickAtFR(state.fr);
            }
        }
        return state;
    }

    /// @notice Computes the result of swapping some amount in and mark it as feeGrowthInside/Ouside on the crossed tick
    function computeCrossTickSwap(
        SwapState memory state,
        StepComputations memory step,
        mapping(int24 => Tick.Info) storage ticks,
        bool enter
    ) internal returns (SwapState memory) {
        // shift tick if we reached the next fr
        if (state.fr == step.tickNext.iToFR()) {
            state.tick = enter ? step.tickNext : step.tickNext - 1;
            int netSharesPerTickX24 = ticks.cross(
                step.tickNext,
                state.pnl,
                !enter
            );

            if (!enter) {
                // if we're moving leftward (exiting), we interpret liquidityNet as the opposite sign
                netSharesPerTickX24 = -netSharesPerTickX24;
            }
            state.sharesPerTickX24 = LiquidityMath
                .addDelta(state.sharesPerTickX24, netSharesPerTickX24)
                .u128();
        } else if (state.fr != step.frStart) {
            // recompute unless we're on a lower tick boundary (i.e. already transitioned ticks), and haven't moved
            state.tick = TickMath.getTickAtFR(state.fr);
        }
        return state;
    }
}
