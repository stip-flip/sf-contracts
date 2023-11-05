pragma solidity ^0.8.0;

import '../libraries/Tick.sol';
import '../interfaces/IPool.sol';
import '../constants/Constants.sol';

/// @notice Swap logic lib enables the pool to swap without charging fees, it can goes left to right or right to left
/// depending on the sign of amountToSwap
library SwapLogic {
    using TickBitmap for mapping(int16 => uint);
    using Tick for mapping(int24 => Tick.Info);
    using TickMath for int24;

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
        uint96 amountSpecifiedRemaining;
        // current funding rate
        int80 fr;
        // the tick associated with the current FR
        int24 tick;
        // the current total liquidities actives
        uint96 totalLiquidities;
        // the current pnl, it does change on each step, because swap fees accumulate
        int80 pnl;
        // the current liquidityPerTickX24 in range
        uint128 liquidityPerTickX24;
    }

    struct StepComputations {
        // the price at the beginning of the step
        int80 frStart;
        // the next tick to swap to from the current tick in the swap direction
        int24 tickNext;
        // how much is being swapped in in this step
        uint96 liquidityMoved;
    }

    struct SwapParams {
        int96 amountToSwap;
        int80 frLimit;
        int24 tickSpacing;
        int96 pnlSnapshot; // in this case the funding rate pnl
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
            totalLiquidities: slot0.totalLiquidities,
            pnl: slot0.pnl,
            liquidityPerTickX24: slot1.liquidityPerTickX24,
            amountSpecifiedRemaining: params.amountToSwap > 0
                ? uint96(params.amountToSwap)
                : uint96(-params.amountToSwap)
        });

        if (params.pnlSnapshot != 0) {
            applyPnl(state, tickBitmap, ticks, params);
        }

        // continue swapping as long as we haven't used the entire input and haven't reached the fr limit
        while (
            state.amountSpecifiedRemaining != 0 && state.fr != params.frLimit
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

            step.liquidityMoved = LiquidityMath.liquidityDeltaFromFR(
                TickMath.deltaFR(
                    state.fr,
                    (enter ? params.frLimit < frNext : params.frLimit > frNext)
                        ? params.frLimit
                        : frNext
                ),
                state.liquidityPerTickX24
            );

            // if liquidity remaining is higher than liquidity moved, FR after is equal to the next tick
            if (state.amountSpecifiedRemaining >= step.liquidityMoved) {
                state.fr = (
                    enter ? params.frLimit < frNext : params.frLimit > frNext
                )
                    ? params.frLimit
                    : frNext;
                state.amountSpecifiedRemaining -= step.liquidityMoved;
            }
            // if liquidity remaining is lower that liquidity moved, we compute the FR after the swap
            else {
                step.liquidityMoved = state.amountSpecifiedRemaining;
                state.fr = enter
                    ? LiquidityMath.addFRDelta(
                        state.fr,
                        LiquidityMath.deltaFR(
                            state.amountSpecifiedRemaining,
                            state.liquidityPerTickX24
                        )
                    )
                    : LiquidityMath.subFRDelta(
                        state.fr,
                        LiquidityMath.deltaFR(
                            state.amountSpecifiedRemaining,
                            state.liquidityPerTickX24
                        )
                    );
                state.amountSpecifiedRemaining = 0;
            }

            if (enter) {
                state.totalLiquidities += step.liquidityMoved;
            } else {
                state.totalLiquidities -= step.liquidityMoved;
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

        if (slot1.liquidityPerTickX24 != state.liquidityPerTickX24) {
            slot1.liquidityPerTickX24 = state.liquidityPerTickX24;
        }

        liquidityMoved =
            (
                params.amountToSwap > 0
                    ? uint96(params.amountToSwap)
                    : uint96(-params.amountToSwap)
            ) -
            state.amountSpecifiedRemaining;

        slot0.totalLiquidities = state.totalLiquidities;
        slot0.pnl = state.pnl;

        emit Swap(
            liquidityMoved,
            state.fr,
            state.liquidityPerTickX24,
            state.tick
        );
    }

    struct PreviewSwapState {
        // the amount remaining to be swapped
        uint96 amountSpecifiedRemaining;
        // current funding rate
        int80 fr;
        // the tick associated with the current FR
        int24 tick;
        // the current liquidityPerTickX24 in range
        uint128 liquidityPerTickX24;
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
        state.amountSpecifiedRemaining = params.amountToSwap > 0
            ? uint96(params.amountToSwap)
            : uint96(-params.amountToSwap);
        while (
            state.amountSpecifiedRemaining != 0 && state.fr != params.frLimit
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
            step.liquidityMoved = LiquidityMath.liquidityDeltaFromFR(
                TickMath.deltaFR(state.fr, params.frLimit),
                state.liquidityPerTickX24
            );

            // if liquidity remaining is higher than liquidity moved, FR after is equal to the next tick
            if (state.amountSpecifiedRemaining >= step.liquidityMoved) {
                state.fr = params.frLimit < frNext ? params.frLimit : frNext;
                state.amountSpecifiedRemaining -= step.liquidityMoved;
            }
            // if liquidity remaining is lower that liquidity moved, we compute the FR after the swap
            else {
                step.liquidityMoved = state.amountSpecifiedRemaining;
                state.fr = enter
                    ? LiquidityMath.addFRDelta(
                        state.fr,
                        LiquidityMath.deltaFR(
                            state.amountSpecifiedRemaining,
                            state.liquidityPerTickX24
                        )
                    )
                    : LiquidityMath.subFRDelta(
                        state.fr,
                        LiquidityMath.deltaFR(
                            state.amountSpecifiedRemaining,
                            state.liquidityPerTickX24
                        )
                    );
                state.amountSpecifiedRemaining = 0;
            }

            if (state.fr == step.tickNext.iToFR()) {
                state.tick = enter ? step.tickNext : step.tickNext - 1;
                int netLiquidityPerTickX24 = ticks[step.tickNext]
                    .netLiquidityPerTickX24;
                if (params.amountToSwap < 0) {
                    netLiquidityPerTickX24 = -netLiquidityPerTickX24;
                }
                state.liquidityPerTickX24 = LiquidityMath
                    .addDelta(state.liquidityPerTickX24, netLiquidityPerTickX24)
                    .u128();
            } else if (state.fr != step.frStart) {
                state.tick = TickMath.getTickAtFR(state.fr);
            }
        }
        return state;
    }

    function applyPnl(
        SwapState memory state,
        mapping(int16 => uint) storage tickBitmap,
        mapping(int24 => Tick.Info) storage ticks,
        SwapParams memory params
    ) internal {
        // find the upper tick of the range
        int24 upperTick = tickBitmap.nextInitializedTick(
            state.tick,
            params.tickSpacing,
            false
        );
        // this represent the amount of liquidity above the current FR in the current tick range
        uint upperLiquidityInTick = LiquidityMath.liquidityDeltaFromFR(
            uint80(upperTick.iToFR() - state.fr),
            state.liquidityPerTickX24
        );

        // increase the total pnl of the pool with the funding rate pnl
        state.pnl -= params.pnlSnapshot > 0
            ? int(
                FixedPointMathLib.mulDivUp(
                    uint96(params.pnlSnapshot),
                    WAD,
                    state.totalLiquidities + upperLiquidityInTick
                )
            ).i80()
            : -int(
                FixedPointMathLib.mulDivUp(
                    uint96(-params.pnlSnapshot),
                    WAD,
                    state.totalLiquidities + upperLiquidityInTick
                )
            ).i80();
        // increase the feeGrowthInside to the next initialised tick, pro rata to the filling of the current range
        ticks[upperTick].feeGrowthInside += params.pnlSnapshot > 0
            ? int(
                FixedPointMathLib.mulDivDown(
                    uint96(params.pnlSnapshot),
                    WAD,
                    state.totalLiquidities + upperLiquidityInTick
                )
            ).i80()
            : -int(
                FixedPointMathLib.mulDivDown(
                    uint96(-params.pnlSnapshot),
                    WAD,
                    state.totalLiquidities + upperLiquidityInTick
                )
            ).i80();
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
            int netLiquidityPerTickX24 = ticks.cross(
                step.tickNext,
                state.pnl,
                !enter
            );

            if (!enter) {
                // if we're moving leftward (exiting), we interpret liquidityNet as the opposite sign
                netLiquidityPerTickX24 = -netLiquidityPerTickX24;
            }
            state.liquidityPerTickX24 = LiquidityMath
                .addDelta(state.liquidityPerTickX24, netLiquidityPerTickX24)
                .u128();
        } else if (state.fr != step.frStart) {
            // recompute unless we're on a lower tick boundary (i.e. already transitioned ticks), and haven't moved
            state.tick = TickMath.getTickAtFR(state.fr);
        }
        return state;
    }
}
