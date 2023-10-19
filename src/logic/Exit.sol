pragma solidity ^0.8.0;

import '../libraries/Tick.sol';
import '../constants/Constants.sol';

library Exit {
    using TickBitmap for mapping(int16 => uint);
    using Tick for mapping(int24 => Tick.Info);
    using TickMath for int24;

    struct SwapState {
        // the amount remaining to be swapped in/out of the input/output asset
        uint amountSpecifiedRemaining;
        // current funding rate
        int160 fr;
        // the tick associated with the current price
        int24 tick;
        // the current total liquidities actives
        uint totalLiquidities;
        // the current pnl, it does change on each step, because swap fees accumulate
        int pnl;
        // amount of input token paid as protocol fee
        uint128 protocolFee;
        // the current liquidityPerTickX24 in range
        uint liquidityPerTickX24;
        // fee taken for this swap as swap fees
        uint feeAmount;
    }

    struct StepComputations {
        // the FR at the beginning of the step
        int160 frStart;
        // the next tick to swap to from the current tick in the swap direction
        int24 tickNext;
        // how much is being swapped in in this step
        uint liquidityMoved;
        // how much fee is being paid in
        uint feeAmount;
    }

    struct SwapParams {
        int160 frLimit;
        int24 tickSpacing;
        uint24 fee;
        int pnlSnapshot;
    }

    function swap(
        SwapState memory state,
        SwapParams memory params,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap
    ) internal {
        uint swapFees;
        uint amountToSwap = state.amountSpecifiedRemaining;
        // cache the amount of fees for this swap
        if (params.fee != 0) {
            swapFees = FixedPointMathLib.mulDivUp(
                state.amountSpecifiedRemaining,
                params.fee,
                1e4
            );
        }

        // continue swapping as long as we haven't used the entire input and haven't reached the price limit
        while (
            state.amountSpecifiedRemaining != 0 && state.fr != params.frLimit
        ) {
            StepComputations memory step;

            step.frStart = state.fr;
            (step.tickNext) = tickBitmap.nextInitializedTick(
                state.tick,
                params.tickSpacing,
                true
            );

            if (params.pnlSnapshot != 0) {
                applyTraderPnl(tickBitmap, ticks, state, params);
            }

            // ensure that we do not overshoot the min/max tick, as the tick bitmap is not aware of these bounds
            if (step.tickNext < TickMath.MIN_TICK) {
                step.tickNext = TickMath.MIN_TICK;
            }

            int160 frNext = step.tickNext.iToFR();

            computeSwapStep(
                state,
                step,
                params.frLimit,
                frNext,
                params.fee,
                swapFees
            );

            if (step.feeAmount > 0) {
                // find the previous tick (upper tick in exit case)
                int24 upperTick = tickBitmap.nextInitializedTick(
                    state.tick,
                    params.tickSpacing,
                    false
                );

                state.pnl += int(
                    FixedPointMathLib.mulDivUp(
                        step.feeAmount,
                        WAD,
                        (state.totalLiquidities)
                    )
                );
                // we keep accounting of feeGrowthInside for the tick on the right of the range
                // since that range is not fully filled, we add the liquidity left in range to the totalLiquidities
                ticks[upperTick].feeGrowthInside += int(
                    FixedPointMathLib.mulDivDown(
                        step.feeAmount,
                        WAD,
                        state.totalLiquidities +
                            LiquidityMath.liquidityDeltaFromFR(
                                TickMath.deltaFR(
                                    upperTick.iToFR(),
                                    step.frStart
                                ),
                                state.liquidityPerTickX24
                            )
                    )
                );
            }
            state.totalLiquidities -= step.liquidityMoved;

            computeCrossTickSwap(ticks, state, step);
        }
    }

    function applyTraderPnl(
        mapping(int16 => uint) storage tickBitmap,
        mapping(int24 => Tick.Info) storage ticks,
        SwapState memory state,
        SwapParams memory params
    ) internal {
        // find the previous tick (upper tick in exit case)
        int24 upperTick = tickBitmap.nextInitializedTick(
            state.tick,
            params.tickSpacing,
            false
        );
        // increase the feeGrowthInside to the next initialised tick, pro rata to the filling of the current range
        ticks[upperTick].feeGrowthInside += params.pnlSnapshot > 0
            ? int(
                FixedPointMathLib.mulDivDown(
                    uint(params.pnlSnapshot),
                    WAD,
                    state.totalLiquidities +
                        LiquidityMath.liquidityDeltaFromFR(
                            uint160(upperTick.iToFR() - state.fr),
                            state.liquidityPerTickX24
                        )
                )
            )
            : -int(
                FixedPointMathLib.mulDivDown(
                    uint(-params.pnlSnapshot),
                    WAD,
                    state.totalLiquidities +
                        LiquidityMath.liquidityDeltaFromFR(
                            uint160(upperTick.iToFR() - state.fr),
                            state.liquidityPerTickX24
                        )
                )
            );
        params.pnlSnapshot = 0;
    }

    /// @notice Computes the result of swapping some amount in, or amount out, given the parameters of the swap
    /// @dev The fee, plus the amount in, will never exceed the amount remaining if the swap's `amountSpecified` is positive
    /// @param state The state
    /// @param step The swap step
    /// @param frLimit The FR that cannot be exceeded, from which the direction of the swap is inferred
    /// @param frNext the fr of the next tick
    /// @param amountToSwap The total amount we want to swap for the given totalFees passed in
    /// @param totalFees The total fees for the swap
    function computeSwapStep(
        SwapState memory state,
        StepComputations memory step,
        int160 frLimit,
        int160 frNext,
        uint amountToSwap,
        uint totalFees
    ) internal view {
        step.liquidityMoved = LiquidityMath.liquidityDeltaFromFR(
            TickMath.deltaFR(state.fr, frLimit),
            state.liquidityPerTickX24
        );

        // if liquidityRemaining is higher than liquidity moved ratio after is equal to the next tick
        if (state.amountSpecifiedRemaining > step.liquidityMoved) {
            // we move all the way to the next active tick or the fr limit
            state.fr = frLimit < frNext ? frLimit : frNext;
            // amountSpecifiedRemaining decrease by the amount of liquidity moved
            state.amountSpecifiedRemaining -= step.liquidityMoved;
        }
        // if liquidity remaining is lower that liquidity moved, we compute the price after the swap
        else {
            step.liquidityMoved = state.amountSpecifiedRemaining;
            state.fr -= LiquidityMath.deltaFR(
                state.amountSpecifiedRemaining,
                state.liquidityPerTickX24
            );

            state.amountSpecifiedRemaining = 0;
        }

        if (totalFees > 0) {
            step.feeAmount = FixedPointMathLib.mulDivUp(
                step.liquidityMoved,
                totalFees,
                amountToSwap
            );
        }
    }

    function computeCrossTickSwap(
        mapping(int24 => Tick.Info) storage ticks,
        SwapState memory state,
        StepComputations memory step
    ) internal {
        // shift tick if we reached the next fr
        if (state.fr == step.tickNext.iToFR()) {
            state.tick = step.tickNext - 1;

            // if the tick is initialized, run the tick transition
            int netLiquidityPerTickX24 = ticks.cross(
                step.tickNext,
                state.pnl,
                true
            );

            state.liquidityPerTickX24 = LiquidityMath.addDelta(
                state.liquidityPerTickX24,
                -netLiquidityPerTickX24
            );
        } else if (state.fr != step.frStart) {
            // recompute unless we're on a lower tick boundary (i.e. already transitioned ticks), and haven't moved
            state.tick = TickMath.getTickAtFR(state.fr);
        }
    }
}
