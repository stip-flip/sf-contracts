pragma solidity ^0.8.0;

// import '@solmate/utils/FixedPointMathLib.sol';
import '../libraries/SafeCast.sol';
import '../libraries/Tick.sol';
import '../interfaces/IPool.sol';
import '../constants/Constants.sol';

library Enter {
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

    // the top level state of the swap, the results of which are recorded in storage at the end
    struct SwapState {
        // the amount remaining to be swapped in/out of the input/output asset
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
        int160 frStart;
        // the next tick to swap to from the current tick in the swap direction
        int24 tickNext;
        // how much is being swapped in in this step
        uint96 liquidityMoved;
        // how much liquidity are available in that step
        uint96 liquidityAvailable;
        // how much fee is being paid in
        uint feeAmount;
    }

    struct SwapParams {
        uint96 amountToSwap;
        int80 frLimit;
        int24 tickSpacing;
        uint24 fee;
        uint24 oracleFee;
    }

    /// @notice To enter a trade means locking some liquidity in the pool, if done by a trader swap fees will apply, and will be removed from the trader liquidities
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
            fr: slot0.fr,
            tick: slot1.tick,
            totalLiquidities: slot0.totalLiquidities,
            pnl: slot0.pnl,
            liquidityPerTickX24: slot1.liquidityPerTickX24,
            amountSpecifiedRemaining: params.amountToSwap
        });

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

            int80 frNext = step.tickNext.iToFR();

            computeStep(state, step, params, frNext, swapFees);

            // assign the swapfees to the feeGrowthInside of the next initialised tick, pro rata to the filling of the current range
            // and to the pnl, which is the PnL per amount of liquidity active
            if (step.feeAmount > 0) {
                state.pnl += int(
                    FixedPointMathLib.mulDivUp(
                        step.feeAmount,
                        WAD,
                        state.totalLiquidities + step.liquidityMoved
                    )
                ).i80();
                ticks[step.tickNext].feeGrowthInside += int(
                    FixedPointMathLib.mulDivUp(
                        step.feeAmount,
                        WAD,
                        state.totalLiquidities + step.liquidityAvailable
                    )
                ).i80();
            }
            state.totalLiquidities += step.liquidityMoved;

            computeCrossTickSwap(ticks, state, step);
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

        liquidityMoved = params.amountToSwap - state.amountSpecifiedRemaining;

        slot0.totalLiquidities = state.totalLiquidities;
        slot0.pnl = state.pnl;

        emit Swap(
            liquidityMoved,
            state.fr,
            state.liquidityPerTickX24,
            state.tick
        );
    }

    /// @notice Compute the loop step, update the state
    /// @param state The current swap state
    /// @param step The current step computations
    /// @param params The swap parameters
    /// @param frNext The fr of the next tick
    /// @param totalFees The total fees of the swap
    function computeStep(
        SwapState memory state,
        StepComputations memory step,
        SwapParams memory params,
        int80 frNext,
        uint totalFees
    ) internal view {
        step.liquidityMoved = LiquidityMath.liquidityDeltaFromFR(
            TickMath.deltaFR(
                state.fr,
                params.frLimit < frNext ? params.frLimit : frNext
            ),
            state.liquidityPerTickX24
        );

        step.liquidityAvailable = LiquidityMath.liquidityDeltaFromFR(
            TickMath.deltaFR(state.fr, frNext),
            state.liquidityPerTickX24
        );

        if (state.amountSpecifiedRemaining > step.liquidityMoved) {
            // we move all the way to the next active tick or the fr limit
            state.fr = params.frLimit < frNext ? params.frLimit : frNext;
            // amountSpecifiedRemaining decrease by the amount of liquidity moved
            state.amountSpecifiedRemaining -= step.liquidityMoved;
        } else {
            step.liquidityMoved = state.amountSpecifiedRemaining;
            state.fr = LiquidityMath.addFRDelta(
                state.fr,
                LiquidityMath.deltaFR(
                    state.amountSpecifiedRemaining,
                    state.liquidityPerTickX24
                )
            );
            state.amountSpecifiedRemaining = 0;
        }

        if (totalFees > 0) {
            step.feeAmount = FixedPointMathLib.mulDivUp(
                step.liquidityMoved,
                totalFees,
                params.amountToSwap - totalFees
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

            state.liquidityPerTickX24 = LiquidityMath
                .addDelta(state.liquidityPerTickX24, netLiquidityPerTickX24)
                .u128();
        } else if (state.fr != step.frStart) {
            // recompute unless we're on a lower tick boundary (i.e. already transitioned ticks), and haven't moved
            state.tick = TickMath.getTickAtFR(state.fr);
        }
    }
}
