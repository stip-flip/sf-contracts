pragma solidity ^0.8.0;

import '../libraries/Tick.sol';
import '../libraries/Shares.sol';
import '../interfaces/IPool.sol';
import '../libraries/Constants.sol';

library Exit {
    using TickBitmap for mapping(int16 => uint);
    using Tick for mapping(int24 => Tick.Info);
    using TickMath for int24;

    using LiquidityMath for uint96;
    using LiquidityMath for uint;
    using LiquidityMath for int96;

    using SafeCast for uint;
    using SafeCast for int;

    /// @notice Emitted by the pool for any swaps between token0 and token1
    /// @param liquidityMoved The delta of the token0 balance of the pool
    /// @param tick The log base 1.0001 of price of the pool after the swap
    event Swap(uint96 liquidityMoved, int24 tick);

    struct SwapState {
        // the amount remaining to be swapped in/out of the input/output asset
        uint96 amountSpecifiedRemaining;
        // the tick associated with the current price
        int24 tick;
        // the current total liquidities actives
        uint96 totalLiquidities;
        // the liquidity per shares ratio, it does change on each step, because swap fees accumulate
        uint128 pnl;
        // the current tickRatio in range
        uint128 tickRatio;
    }

    struct StepComputations {
        // how much is being swapped in in this step
        uint96 liquidityMoved;
        uint96 upperLiquidity;
        // how much liquidity is available in this step
        uint96 liquidityAvailable;
        // how much fee is being paid in this step
        uint96 feeAmount;
        uint96 actualTTL;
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
        SwapState memory state = SwapState({
            amountSpecifiedRemaining: params.amountToSwap,
            tick: slot1.tick,
            totalLiquidities: slot0.totalLiquidities,
            tickRatio: slot1.tickRatio,
            pnl: slot0.pnl
        });

        StepComputations memory step;

        step.actualTTL = slot0.totalLiquidities;

        // cache the amount of fees for this swap
        swapFees = FixedPointMathLib
            .mulDivUp(params.amountToSwap, params.fee, 1e4)
            .u96();
        // some of the swap fees needs to be reserved for the oracle
        oracleFees = FixedPointMathLib
            .mulDivUp(swapFees, params.oracleFee, 1e4)
            .u96();

        swapFees -= oracleFees;

        // // fees will be accumulated BEFORE we swap, so amountSpecifiedRemaining needs to be increased by the swapfees
        // state.amountSpecifiedRemaining += swapFees;

        // continue swapping as long as we haven't used the entire input and haven't reached the price limit
        while (
            state.amountSpecifiedRemaining != 0 &&
            state.tick.iToFR() >= params.frLimit
        ) {
            console.log('step', state.tickRatio);
            // use a sharesRatio intact from the fees accumulating during the exit
            uint128 sharesRatio = state.tickRatio == RAY
                ? FixedPointMathLib
                    .mulDivDown(slot0.pnl, RAY, ticks[state.tick].ratioOutside)
                    .u128()
                : ticks[state.tick].ratioInside;
            // uint128 sharesRatio = ticks[state.tick].ratioInside;

            (step.liquidityAvailable, step.upperLiquidity, ) = ticks
                .liquiditiesAvailable(sharesRatio, state.tickRatio, state.tick);
            console.log('la', step.liquidityAvailable, step.upperLiquidity);

            if (params.pnlSnapshot != 0) {
                console.log('pnlSnapshot');
                // PnL needs to be divided, one part goes to all active liquidities, and the other to the partially active liquidity
                int96 inactivePnL = FixedPointMathLib
                    .iMulDivUp(
                        params.pnlSnapshot,
                        step.liquidityAvailable,
                        state.totalLiquidities
                    )
                    .i96();

                state.pnl = Shares.computeRatioWithPnL(
                    state.pnl,
                    -params.pnlSnapshot,
                    state.totalLiquidities
                );

                ticks[state.tick].ratioInside = Shares.computeRatioWithPnL(
                    ticks[state.tick].ratioInside,
                    -inactivePnL,
                    step.upperLiquidity + step.liquidityAvailable
                );

                params.pnlSnapshot = 0;
            }

            step.liquidityMoved = step.liquidityAvailable >
                state.amountSpecifiedRemaining
                ? state.amountSpecifiedRemaining
                : step.liquidityAvailable;

            step.feeAmount = FixedPointMathLib
                .mulDivUp(step.liquidityMoved, swapFees, params.amountToSwap)
                .u96();

            step.actualTTL += step.feeAmount;

            console.log('fa', step.feeAmount);
            console.logInt(state.tick);
            // feeAmount needs to be divided, one part goes to all active liquidities, and the other to the partially active liquidity
            uint96 inactiveFee = FixedPointMathLib
                .mulDivUp(
                    step.feeAmount,
                    step.liquidityMoved,
                    state.totalLiquidities
                )
                .u96();

            state.pnl = Shares.computeRatio(
                state.pnl,
                step.feeAmount,
                step.actualTTL
            );

            ticks[state.tick].ratioInside = Shares.computeRatio(
                ticks[state.tick].ratioInside,
                inactiveFee,
                step.liquidityAvailable + step.upperLiquidity
            );

            if (state.amountSpecifiedRemaining > step.liquidityAvailable) {
                console.log('hey');
                state.amountSpecifiedRemaining -= step.liquidityAvailable;
                // we need to get to the next tick
                int24 tickNext = tickBitmap.nextInitializedTick(
                    state.tick - 1,
                    params.tickSpacing,
                    true
                );

                state.tickRatio = RAY.u128();
                console.logInt(tickNext);
                console.log(ticks[tickNext].ratioOutside);
                // update the ratio inside of the tick we are "uncovering"
                ticks[tickNext].ratioInside = FixedPointMathLib
                    .mulDivDown(state.pnl, RAY, ticks[tickNext].ratioOutside)
                    .u128();

                // move on to the next tick
                state.tick = tickNext;
            } else {
                console.log('ho');
                state.amountSpecifiedRemaining = 0;

                // recompute the tickRatio
                state.tickRatio = ticks.newTickRatio(
                    sharesRatio,
                    state.tickRatio,
                    step.liquidityMoved,
                    state.tick,
                    false
                );
            }

            state.totalLiquidities -= step.liquidityMoved;
            step.actualTTL -= step.liquidityMoved;
        }
        // update slot0 and slot1 storage variables
        if (state.tick != slot1.tick) {
            slot1.tick = state.tick;
        }

        if (slot1.tickRatio != state.tickRatio) {
            slot1.tickRatio = state.tickRatio;
        }

        liquidityMoved = params.amountToSwap - state.amountSpecifiedRemaining;

        slot0.totalLiquidities = state.totalLiquidities;
        slot0.pnl = state.pnl;

        emit Swap(liquidityMoved, state.tick);
    }
}
