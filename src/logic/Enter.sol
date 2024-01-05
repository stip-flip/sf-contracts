pragma solidity ^0.8.0;

// import '@solmate/utils/FixedPointMathLib.sol';
import '../libraries/SafeCast.sol';
import '../libraries/Tick.sol';
import '../libraries/Shares.sol';
import '../interfaces/IPool.sol';
import '../libraries/Constants.sol';

library Enter {
    using TickBitmap for mapping(int16 => uint);
    using Tick for mapping(int24 => Tick.Info);
    using TickMath for int24;

    using LiquidityMath for uint96;
    using LiquidityMath for uint;

    using SafeCast for uint;
    using SafeCast for int;

    /// @notice Emitted by the pool for any swaps between token0 and token1
    /// @param liquidityMoved The delta of the token0 balance of the pool
    /// @param tick The log base 1.0001 of price of the pool after the swap
    event Swap(uint96 liquidityMoved, int24 tick);

    // the top level state of the swap, the results of which are recorded in storage at the end
    struct SwapState {
        // the amount remaining to be swapped in/out of the input/output asset
        uint96 amountSpecifiedRemaining;
        // the tick associated with the current FR
        int24 tick;
        // the current total liquidities actives
        uint96 totalLiquidities;
        // the liquidity per shares ratio, it does change on each step, because swap fees accumulate
        uint128 pnl;
        // the current tick ratio of active/inactive liquidity, all liquidity active is RAY 1e27
        uint128 tickRatio;
    }

    struct StepComputations {
        // how much is being swapped in in this step
        uint96 liquidityMoved;
        // how much liquidity is available in this step
        uint96 liquidityAvailable;
        // how much fee is being paid in this step
        uint96 feeAmount;
    }

    struct SwapParams {
        uint96 amountToSwap;
        int80 frLimit;
        int24 tickSpacing;
        uint24 fee;
        uint24 oracleFee;
    }

    /// @notice To enter a trade means locking some liquidity in the pool,
    /// swap fees will apply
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

        state.amountSpecifiedRemaining -= swapFees;

        // some of the swap fees needs to be reserved for the oracle
        oracleFees = FixedPointMathLib
            .mulDivUp(swapFees, params.oracleFee, 1e4)
            .u96();

        swapFees -= oracleFees;

        // continue swapping as long as we haven't used the entire input/output and haven't reached the price limit
        while (
            state.amountSpecifiedRemaining != 0 &&
            state.tick.iToFR() <= params.frLimit
        ) {
            uint128 sharesRatio = FixedPointMathLib
                .mulDivDown(state.pnl, RAY, ticks[state.tick].ratioOutside)
                .u128();

            console.log('sr', sharesRatio, ticks[state.tick].ratioOutside);

            (, step.liquidityAvailable, ) = ticks.liquiditiesAvailable(
                sharesRatio,
                state.tickRatio,
                state.tick
            );

            step.liquidityMoved = step.liquidityAvailable >
                state.amountSpecifiedRemaining
                ? state.amountSpecifiedRemaining
                : step.liquidityAvailable;

            step.feeAmount = FixedPointMathLib
                .mulDivUp(
                    step.liquidityMoved,
                    swapFees,
                    params.amountToSwap - swapFees - oracleFees
                )
                .u96();

            state.pnl = Shares.computeRatio(
                state.pnl,
                step.feeAmount,
                state.totalLiquidities + step.liquidityMoved
            );

            ticks[state.tick].ratioOutside = FixedPointMathLib
                .mulDivDown(
                    state.pnl,
                    RAY,
                    Shares.computeRatio(
                        sharesRatio,
                        step.feeAmount,
                        state.totalLiquidities + step.liquidityAvailable
                    )
                )
                .u128();

            if (state.amountSpecifiedRemaining > step.liquidityAvailable) {
                state.amountSpecifiedRemaining -= step.liquidityAvailable;

                int24 tickNext = tickBitmap.nextInitializedTick(
                    state.tick,
                    params.tickSpacing,
                    false
                );
                console.log('hi enter', ticks[tickNext].ratioInside);
                console.logInt(tickNext);

                state.tickRatio = 0;
                // update the ratio outside of the tick we are "covering" with active liquidities
                ticks[tickNext].ratioOutside = FixedPointMathLib
                    .mulDivDown(state.pnl, RAY, ticks[tickNext].ratioInside)
                    .u128();

                // move on to the next tick
                state.tick = tickNext;
            } else {
                console.log('ho enter');
                state.amountSpecifiedRemaining = 0;

                // recompute the tickRatio
                state.tickRatio = ticks.newTickRatio(
                    sharesRatio,
                    state.tickRatio,
                    step.liquidityMoved,
                    state.tick,
                    true
                );
            }
            state.totalLiquidities += step.liquidityMoved + step.feeAmount;
        }

        // update slot0 and slot1 storage variables
        if (state.tick != slot1.tick) {
            slot1.tick = state.tick;
        }

        if (slot1.tickRatio != state.tickRatio) {
            slot1.tickRatio = state.tickRatio;
        }

        liquidityMoved = params.amountToSwap - state.amountSpecifiedRemaining;

        slot0.totalLiquidities += liquidityMoved;
        slot0.pnl = state.pnl;

        emit Swap(liquidityMoved, state.tick);
    }
}
