pragma solidity ^0.8.0;

import '../libraries/Tick.sol';
import '../libraries/Shares.sol';
import '../interfaces/IPool.sol';
import '../libraries/Constants.sol';

library Exit {
    using TickBitmap for mapping(int16 => uint);
    using Tick for mapping(int24 => Tick.Info);
    using TickMath for int24;

    using SafeCast for uint;
    using SafeCast for int;

    /// @notice Emitted by the pool for any swaps between token0 and token1
    /// @param liquidityMoved The delta of the token0 balance of the pool
    /// @param frAfter The fr of the pool after the swap
    /// @param liquidityPerTickX24 The liquidityPerTickX24 of the pool after the swap
    /// @param tick The log base 1.0001 of price of the pool after the swap
    event Swap(
        uint96 liquidityMoved,
        int80 frAfter,
        uint128 liquidityPerTickX24,
        int24 tick
    );

    struct SwapState {
        // the amount remaining to be swapped in/out of the input/output asset
        uint96 amountSpecifiedRemaining;
        // current funding rate
        int80 fr;
        // the tick associated with the current price
        int24 tick;
        // the current total liquidities actives
        uint96 totalLiquidities;
        // the liquidity per shares ratio, it does change on each step, because swap fees accumulate
        uint128 pnl;
        // the current sharesPerTickX24 in range
        uint128 sharesPerTickX24;
        // the fee amount taken by this swap
        // uint96 feeAmount;
    }

    struct StepComputations {
        // the FR at the beginning of the step
        int80 frStart;
        // the next tick to swap to from the current tick in the swap direction
        int24 tickNext;
        // how much is being swapped in in this step
        uint96 liquidityMoved;
        // how much fee is being paid in this step
        uint96 feeAmount;
        // how much liquidity are available in that step
        uint128 liquidityPerTickX24;
    }

    struct SwapParams {
        // the amount remaining to be swapped
        uint96 amountToSwap;
        int80 frLimit;
        int24 tickSpacing;
        uint24 fee;
        uint24 oracleFee;
        int96 pnlSnapshot; // in this case the trader pnl
    }

    function swap(
        IPool.Slot0 storage slot0,
        IPool.Slot1 storage slot1,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        SwapParams memory params
    )
        internal
        returns (uint96 liquidityMoved, uint96 swapFees, uint96 oracleFees)
    {
        console.log('exit');
        console.log('amountToSwap: ', params.amountToSwap);
        SwapState memory state = SwapState({
            amountSpecifiedRemaining: params.amountToSwap,
            fr: slot0.fr,
            tick: slot1.tick,
            totalLiquidities: slot0.totalLiquidities,
            pnl: slot0.pnl,
            sharesPerTickX24: slot1.sharesPerTickX24
        });

        // cache the amount of fees for this swap
        swapFees = FixedPointMathLib
            .mulDivUp(params.amountToSwap, params.fee, 1e4)
            .u96();
        // some of the swap fees needs to be reserved for the oracle
        oracleFees = FixedPointMathLib
            .mulDivUp(swapFees, params.oracleFee, 1e4)
            .u96();

        swapFees -= oracleFees;

        if (params.pnlSnapshot != 0) {
            applyTraderPnl(state, tickBitmap, ticks, params);
        }

        // continue swapping as long as we haven't used the entire input and haven't reached the price limit
        while (
            state.amountSpecifiedRemaining != 0 && state.fr != params.frLimit
        ) {
            StepComputations memory step;

            step.frStart = state.fr;

            step.tickNext = tickBitmap.nextInitializedTick(
                state.tick,
                params.tickSpacing,
                true
            );

            // ensure that we do not overshoot the min/max tick, as the tick bitmap is not aware of these bounds
            if (step.tickNext < TickMath.MIN_TICK) {
                step.tickNext = TickMath.MIN_TICK;
            }

            int80 frNext = step.tickNext.iToFR();

            // find the previous tick (upper tick in exit case)
            int24 upperTick = tickBitmap.nextInitializedTick(
                state.tick,
                params.tickSpacing,
                false
            );

            uint128 liquidityPerTickX24 = uint128(
                FixedPointMathLib.mulDivDown(
                    state.sharesPerTickX24,
                    ticks[upperTick].ratioInside,
                    RAY
                )
            );

            computeStep(
                state,
                step,
                params,
                frNext,
                liquidityPerTickX24,
                swapFees
            );

            if (step.feeAmount > 0) {
                // find the previous tick (upper tick in exit case)
                int24 previousTick = tickBitmap.nextInitializedTick(
                    state.tick,
                    params.tickSpacing,
                    false
                );

                uint96 upperLiquidityInRange = LiquidityMath
                    .liquidityDeltaFromFR(
                        TickMath.deltaFR(previousTick.iToFR(), step.frStart),
                        liquidityPerTickX24
                    );
                state.pnl = Shares.computeRatio(
                    state.pnl,
                    int96(step.feeAmount),
                    state.totalLiquidities
                );
                // we keep accounting of ratioInside for the tick on the right of the range
                // since that range is not fully filled, we add the liquidity left in range to the totalLiquidities
                ticks[previousTick].ratioInside = Shares.computeRatio(
                    ticks[previousTick].ratioInside,
                    int96(step.feeAmount),
                    state.totalLiquidities + upperLiquidityInRange
                );
            }

            state.totalLiquidities -= step.liquidityMoved;

            computeCrossTickSwap(ticks, state, step);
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

        liquidityMoved = params.amountToSwap - state.amountSpecifiedRemaining;

        slot0.totalLiquidities = state.totalLiquidities;
        slot0.pnl = state.pnl;

        emit Swap(liquidityMoved, state.fr, state.sharesPerTickX24, state.tick);
    }

    function applyTraderPnl(
        SwapState memory state,
        mapping(int16 => uint) storage tickBitmap,
        mapping(int24 => Tick.Info) storage ticks,
        SwapParams memory params
    ) internal {
        // find the previous tick (upper tick in exit case)
        int24 upperTick = tickBitmap.nextInitializedTick(
            state.tick,
            params.tickSpacing,
            false
        );

        uint128 liquidityPerTickX24 = uint128(
            FixedPointMathLib.mulDivDown(
                state.sharesPerTickX24,
                ticks[upperTick].ratioInside,
                RAY
            )
        );
        // this represent the amount of liquidity above the current FR in the current tick range
        uint96 upperLiquidityInTick = LiquidityMath.liquidityDeltaFromFR(
            uint80(upperTick.iToFR() - state.fr),
            liquidityPerTickX24
        );

        // increase the total pnl of the pool with the trader pnl
        state.pnl = Shares.computeRatio(
            state.pnl,
            -params.pnlSnapshot,
            state.totalLiquidities
        );
        // increase the ratioInside to the next initialised tick, pro rata to the filling of the current range
        ticks[upperTick].ratioInside = Shares.computeRatio(
            ticks[upperTick].ratioInside,
            -params.pnlSnapshot,
            state.totalLiquidities + upperLiquidityInTick
        );
    }

    /// @notice Computes the result of swapping some amount in, or amount out, given the parameters of the swap
    /// @dev The fee, plus the amount in, will never exceed the amount remaining if the swap's `amountSpecified` is positive
    /// @param state The swap global state
    /// @param step The swap step
    /// @param params The swap parameters
    /// @param frNext the fr of the next tick
    /// @param liquidityPerTickX24 The in range liquidityPerTick * 1e24
    /// @param totalFees The total fees for the swap
    function computeStep(
        SwapState memory state,
        StepComputations memory step,
        SwapParams memory params,
        int80 frNext,
        uint128 liquidityPerTickX24,
        uint96 totalFees
    ) internal view {
        step.liquidityMoved = LiquidityMath.liquidityDeltaFromFR(
            TickMath.deltaFR(
                state.fr,
                params.frLimit > frNext ? params.frLimit : frNext
            ),
            liquidityPerTickX24
        );
        console.log(
            'sl: ',
            step.liquidityMoved,
            state.amountSpecifiedRemaining,
            TickMath.deltaFR(
                state.fr,
                params.frLimit > frNext ? params.frLimit : frNext
            )
        );

        step.liquidityMoved = step.liquidityMoved >
            state.amountSpecifiedRemaining
            ? state.amountSpecifiedRemaining
            : step.liquidityMoved;

        step.feeAmount = FixedPointMathLib
            .mulDivDown(step.liquidityMoved, params.fee, 1e4)
            .u96();

        // if liquidityRemaining is higher than liquidity moved ratio after is equal to the next tick
        if (
            state.amountSpecifiedRemaining >
            (step.liquidityMoved + step.feeAmount)
        ) {
            console.log('exit hey', step.liquidityMoved, step.feeAmount);
            // we move all the way to the next active tick or the fr limit
            state.fr = params.frLimit < frNext ? params.frLimit : frNext;
            // amountSpecifiedRemaining decrease by the amount of liquidity moved
            state.amountSpecifiedRemaining -= step.liquidityMoved;
        }
        // if liquidity remaining is lower that liquidity moved, we compute the price after the swap
        else {
            console.log('exit hoy', step.liquidityMoved, step.feeAmount);
            state.fr = LiquidityMath.subFRDelta(
                state.fr,
                LiquidityMath.deltaFR(
                    step.liquidityMoved,
                    liquidityPerTickX24
                    // FixedPointMathLib.mulDivDown(
                    //     liquidityPerTickX24,
                    //     1e4 + (params.fee / 2),
                    //     1e4
                    // )
                )
            );
            console.logInt(state.fr);
            // state.amountSpecifiedRemaining -= step.liquidityMoved;
            state.amountSpecifiedRemaining -= step.liquidityMoved;
        }
    }

    /// @notice Computes the result of swapping some amount in and mark it as feeGrowthInside/Ouside on the crossed tick
    function computeCrossTickSwap(
        mapping(int24 => Tick.Info) storage ticks,
        SwapState memory state,
        StepComputations memory step
    ) internal {
        // shift tick if we reached the next fr
        if (state.fr == step.tickNext.iToFR()) {
            state.tick = step.tickNext - 1;

            // if the tick is initialized, run the tick transition
            int netSharesPerTickX24 = ticks.cross(
                step.tickNext,
                state.pnl,
                true
            );

            state.sharesPerTickX24 = LiquidityMath
                .addDelta(state.sharesPerTickX24, -netSharesPerTickX24)
                .u128();
        } else if (state.fr != step.frStart) {
            // recompute unless we're on a lower tick boundary (i.e. already transitioned ticks), and haven't moved
            state.tick = TickMath.getTickAtFR(state.fr);
        }
    }
}
