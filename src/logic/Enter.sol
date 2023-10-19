pragma solidity ^0.8.0;

import '../libraries/Tick.sol';
import '../constants/Constants.sol';

library Enter {
    using TickBitmap for mapping(int16 => uint);
    using Tick for mapping(int24 => Tick.Info);
    using TickMath for int24;

    struct SwapCache {
        uint amountSpecified;
        // the protocol fee for the input token
        uint8 feeProtocol;
        // liquidityPerTickX24 at the beginning of the swap
        uint liquidityPerTickX24;
    }

    // the top level state of the swap, the results of which are recorded in storage at the end
    struct SwapState {
        // the amount remaining to be swapped in/out of the input/output asset
        uint amountSpecifiedRemaining;
        // current funding rate
        int160 fr;
        // the tick associated with the current FR
        int24 tick;
        // the current total liquidities actives
        uint totalLiquidities;
        // the current pnl, it does change on each step, because swap fees accumulate
        int pnl;
        // the current liquidityPerTickX24 in range
        uint liquidityPerTickX24;
    }

    struct StepComputations {
        // the price at the beginning of the step
        int160 frStart;
        // the next tick to swap to from the current tick in the swap direction
        int24 tickNext;
        // how much is being swapped in in this step
        uint liquidityMoved;
        // how much liquidity are available in that step
        uint liquidityAvailable;
        // how much fee is being paid in
        uint feeAmount;
    }

    struct SwapParams {
        int160 frLimit;
        int24 tickSpacing;
        uint24 fee;
    }

    /// @notice To enter a trade means locking some liquidity in the pool, if done by a trader swap fees will apply, and will be removed from the trader liquidities
    function swap(
        SwapState memory state,
        SwapParams memory params,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap
    ) internal {
        uint swapFees;
        uint amountToSwap;

        // cache the amount of fees for this swap
        if (params.fee != 0) {
            swapFees = FixedPointMathLib.mulDivUp(
                state.amountSpecifiedRemaining,
                params.fee,
                1e4
            );
        }

        state.amountSpecifiedRemaining -= swapFees;
        amountToSwap = state.amountSpecifiedRemaining;

        // continue swapping as long as we haven't used the entire input/output and haven't reached the price limit
        while (
            state.amountSpecifiedRemaining != 0 && state.fr != params.frLimit
        ) {
            StepComputations memory step;

            step.frStart = state.fr;
            (step.tickNext) = tickBitmap.nextInitializedTick(
                state.tick,
                params.tickSpacing,
                false
            );

            if (step.tickNext > TickMath.MAX_TICK) {
                step.tickNext = TickMath.MAX_TICK;
            }

            int160 frNext = step.tickNext.iToFR();

            computeStep(
                state,
                step,
                params.frLimit,
                frNext,
                amountToSwap,
                swapFees
            );
            // assign the swapfees to the feeGrowthInside of the next initialised tick, pro rata to the filling of the current range
            // and to the pnl, which is the PnL per amount of liquidity active
            if (step.feeAmount > 0) {
                state.pnl += int(
                    FixedPointMathLib.mulDivUp(
                        step.feeAmount,
                        WAD,
                        state.totalLiquidities + step.liquidityMoved // @todo pretty sure this should be liquidityAvailable
                    )
                );
                ticks[step.tickNext].feeGrowthInside += int(
                    FixedPointMathLib.mulDivDown(
                        step.feeAmount,
                        WAD,
                        state.totalLiquidities + step.liquidityAvailable
                    )
                );
            }
            state.totalLiquidities += step.liquidityMoved;

            computeCrossTickSwap(ticks, state, step);
        }
    }

    /// @notice Compute the loop step, update the state
    function computeStep(
        SwapState memory state,
        StepComputations memory step,
        int160 frLimit,
        int160 frNext,
        uint amountToSwap,
        uint totalFees
    ) internal pure {
        step.liquidityMoved = LiquidityMath.liquidityDeltaFromFR(
            TickMath.deltaFR(state.fr, frLimit),
            state.liquidityPerTickX24
        );

        step.liquidityAvailable = LiquidityMath.liquidityDeltaFromFR(
            TickMath.deltaFR(state.fr, frNext),
            state.liquidityPerTickX24
        );

        if (state.amountSpecifiedRemaining > step.liquidityMoved) {
            // we move all the way to the next active tick or the fr limit
            state.fr = frLimit < frNext ? frLimit : frNext;
            // amountSpecifiedRemaining decrease by the amount of liquidity moved
            state.amountSpecifiedRemaining -= step.liquidityMoved;
        } else {
            step.liquidityMoved = state.amountSpecifiedRemaining;
            state.fr += LiquidityMath.deltaFR(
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
            state.tick = step.tickNext;

            int netLiquidityPerTickX24 = ticks.cross(
                step.tickNext,
                state.pnl,
                false
            );

            state.liquidityPerTickX24 = LiquidityMath.addDelta(
                state.liquidityPerTickX24,
                netLiquidityPerTickX24
            );
        } else if (state.fr != step.frStart) {
            // recompute unless we're on a lower tick boundary (i.e. already transitioned ticks), and haven't moved
            state.tick = TickMath.getTickAtFR(state.fr);
        }
    }
}
