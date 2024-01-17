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
        // how much fee is being paid in this step, per amount of liquidity in the pool
        int96 feeAmount;
        // how much fee is being paid in this step, per amount of liquidity in the pool
        int previousFeeAmountPerLiquidity;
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

        // cache the amount of fees for this swap
        swapFees = FixedPointMathLib
            .mulDivUp(params.amountToSwap, params.fee, 1e4)
            .u96();

        // some of the swap fees needs to be reserved for the oracle
        oracleFees = FixedPointMathLib
            .mulDivUp(swapFees, params.oracleFee, 1e4)
            .u96();

        swapFees -= oracleFees;

        // continue swapping as long as we haven't used the entire input and haven't reached the price limit
        while (
            state.amountSpecifiedRemaining != 0 &&
            state.tick.iToFR() >= params.frLimit
        ) {
            console.log('step');

            uint128 sharesRatio = ticks[state.tick].ratioInside;

            (step.liquidityAvailable, step.upperLiquidity, ) = ticks
                .liquiditiesAvailable(sharesRatio, state.tickRatio, state.tick);

            console.log('la', step.liquidityAvailable);

            step.liquidityMoved = step.liquidityAvailable >
                state.amountSpecifiedRemaining
                ? state.amountSpecifiedRemaining
                : step.liquidityAvailable;

            step.feeAmount = int96(
                FixedPointMathLib
                    .mulDivDown(
                        step.liquidityMoved,
                        swapFees,
                        accumulateFees(
                            params.amountToSwap,
                            step.previousFeeAmountPerLiquidity
                        )
                    )
                    .u96()
            );
            if (params.pnlSnapshot > 0) {
                step.feeAmount -= params.pnlSnapshot;
                params.pnlSnapshot = 0;
            }

            state.pnl = Shares.computeRatioWithPnL(
                state.pnl,
                step.feeAmount,
                state.totalLiquidities
            );

            ticks[state.tick].ratioInside = Shares.computeRatioWithPnL(
                ticks[state.tick].ratioInside,
                FixedPointMathLib
                    .iMulDivDown(
                        step.feeAmount,
                        step.liquidityAvailable,
                        state.totalLiquidities
                    )
                    .i96(),
                // accumulateFees(
                step.liquidityAvailable + step.upperLiquidity
                // step.previousFeeAmountPerLiquidity
                // )
            );

            console.log(
                'ok',
                state.amountSpecifiedRemaining,
                step.liquidityAvailable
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
                console.log('aie');
                state.tickRatio = RAY.u128();
                // update the ratio inside of the tick we are "uncovering"
                ticks[tickNext].ratioInside = FixedPointMathLib
                    .mulDivDown(state.pnl, RAY, ticks[tickNext].ratioOutside)
                    .u128();

                // move on to the next tick
                state.tick = tickNext;

                step.previousFeeAmountPerLiquidity += FixedPointMathLib
                    .iMulDivDown(step.feeAmount, RAY, state.totalLiquidities);
            } else {
                console.log('hoy');
                state.amountSpecifiedRemaining = 0;
                // recompute the tickRatio
                state.tickRatio = ticks.newTickRatio(
                    ticks[state.tick].ratioInside,
                    state.tickRatio,
                    uint96(
                        int96(step.liquidityMoved) +
                            FixedPointMathLib
                                .iMulDivDown(
                                    step.feeAmount,
                                    step.liquidityAvailable,
                                    state.totalLiquidities
                                )
                                .i96()
                    ),
                    state.tick,
                    false
                );
            }
            console.log('oook');

            state.totalLiquidities -= step.liquidityMoved;

            state.totalLiquidities = accumulateFees(
                state.totalLiquidities,
                step.previousFeeAmountPerLiquidity
            );
        }
        // update slot0 and slot1 storage variables
        if (state.tick != slot1.tick) {
            slot1.tick = state.tick;
        }

        if (slot1.tickRatio != state.tickRatio) {
            slot1.tickRatio = state.tickRatio;
        }

        liquidityMoved = params.amountToSwap - state.amountSpecifiedRemaining;

        slot0.totalLiquidities -= liquidityMoved;
        slot0.pnl = state.pnl;

        console.log('ttl after exit', slot0.totalLiquidities);

        emit Swap(liquidityMoved, state.tick);
    }

    /// @notice fees accumulated for a given amount of liquidity during the exit process
    /// @param previousFeeAmountPerLiquidity The fee amount per liquidity accumulated before the exit
    /// @param liquidities The amount of liquidity exited (or not yet exited)
    function accumulateFees(
        uint96 liquidities,
        int previousFeeAmountPerLiquidity
    ) internal pure returns (uint96) {
        return
            uint96(
                int96(liquidities) +
                    FixedPointMathLib
                        .iMulDivDown(
                            previousFeeAmountPerLiquidity,
                            liquidities,
                            RAY
                        )
                        .i96()
            );
    }

    // function substractFees()
}
