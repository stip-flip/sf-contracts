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
        // the liquidity per shares ratio, it does change on each step, because swap fees accumulate
        uint128 pnl;
        // the current sharesPerTickX24 in range
        uint128 sharesPerTickX24;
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
            console.log('step');
            StepComputations memory step;

            step.frStart = state.fr;

            (step.tickNext) = tickBitmap.nextInitializedTick(
                state.tick,
                params.tickSpacing,
                false
            );

            console.logInt(step.tickNext);

            if (step.tickNext > TickMath.MAX_TICK) {
                step.tickNext = TickMath.MAX_TICK;
            }

            console.log(
                state.sharesPerTickX24,
                ticks[step.tickNext].ratioInside
            );

            int80 frNext = step.tickNext.iToFR();

            uint128 liquidityPerTickX24 = uint128(
                FixedPointMathLib.mulDivDown(
                    state.sharesPerTickX24,
                    ticks[step.tickNext].ratioInside,
                    RAY
                )
            );

            (state.pnl, ticks[step.tickNext].ratioInside) = computeStep(
                state,
                step,
                params,
                frNext,
                liquidityPerTickX24,
                ticks[step.tickNext].ratioInside,
                swapFees
            );

            // assign the swapfees to the feeGrowthInside of the next initialised tick, pro rata to the filling of the current range
            // and to the pnl, which is the PnL per amount of liquidity active
            // if (step.feeAmount > 0) {
            //     state.pnl = Shares.computeRatio(
            //         state.pnl,
            //         int96(step.feeAmount),
            //         state.totalLiquidities + step.liquidityMoved
            //     );
            //     ticks[step.tickNext].ratioInside = Shares.computeRatio(
            //         ticks[step.tickNext].ratioInside,
            //         int96(step.feeAmount),
            //         state.totalLiquidities + step.liquidityAvailable
            //     );
            // swapFees += step.feeAmount;
            // }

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

        if (slot1.sharesPerTickX24 != state.sharesPerTickX24) {
            slot1.sharesPerTickX24 = state.sharesPerTickX24;
        }

        liquidityMoved = params.amountToSwap - state.amountSpecifiedRemaining;

        slot0.totalLiquidities = state.totalLiquidities;
        slot0.pnl = state.pnl;

        emit Swap(liquidityMoved, state.fr, state.sharesPerTickX24, state.tick);
    }

    /// @notice Compute the loop step, update the state
    /// @param state The current swap state
    /// @param step The current step computations
    /// @param params The swap parameters
    /// @param frNext The fr of the next tick
    function computeStep(
        SwapState memory state,
        StepComputations memory step,
        SwapParams memory params,
        int80 frNext,
        uint128 liquidityPerTickX24,
        uint128 previousRatioInside,
        uint96 swapFees
    ) internal view returns (uint128 pnl, uint128 ratioInside) {
        step.liquidityMoved = LiquidityMath.liquidityDeltaFromFR(
            TickMath.deltaFR(
                state.fr,
                params.frLimit < frNext ? params.frLimit : frNext
            ),
            liquidityPerTickX24
        );

        step.liquidityMoved = step.liquidityMoved >
            state.amountSpecifiedRemaining
            ? state.amountSpecifiedRemaining
            : step.liquidityMoved;

        console.log(
            'sl: ',
            step.liquidityMoved,
            TickMath.deltaFR(
                state.fr,
                params.frLimit < frNext ? params.frLimit : frNext
            )
        );

        // step.liquidityMoved += step.feeAmount;

        step.liquidityAvailable = LiquidityMath.liquidityDeltaFromFR(
            TickMath.deltaFR(state.fr, frNext),
            liquidityPerTickX24
        );

        step.feeAmount = FixedPointMathLib
            .mulDivUp(
                step.liquidityMoved,
                swapFees,
                params.amountToSwap - swapFees
            )
            .u96();

        pnl = Shares.computeRatio(
            state.pnl,
            int96(step.feeAmount),
            state.totalLiquidities + step.liquidityMoved
        );

        ratioInside = Shares.computeRatio(
            previousRatioInside,
            int96(step.feeAmount),
            state.totalLiquidities + step.liquidityAvailable
        );

        // step.liquidityAvailable += step.feeAmount;

        if (
            state.amountSpecifiedRemaining >
            (step.liquidityMoved + step.feeAmount)
        ) {
            console.log('enter hey', step.liquidityMoved, step.feeAmount);
            console.logInt(state.fr);
            // we move all the way to the next active tick or the fr limit
            state.fr = params.frLimit < frNext ? params.frLimit : frNext;
            // amountSpecifiedRemaining decrease by the amount of liquidity moved
            state.amountSpecifiedRemaining -= (step.liquidityMoved +
                step.feeAmount);
        } else {
            console.log('enter hoy', step.liquidityMoved, step.feeAmount);
            console.logInt(state.fr);
            state.fr = LiquidityMath.addFRDelta(
                state.fr,
                LiquidityMath.deltaFR(
                    step.liquidityMoved,
                    uint128(
                        FixedPointMathLib.mulDivDown(
                            state.sharesPerTickX24,
                            ratioInside,
                            RAY
                        )
                    )
                )
            );
            state.amountSpecifiedRemaining = 0;
            // step.liquidityMoved -= step.feeAmount;
            console.logInt(state.fr);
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

            int netSharesPerTickX24 = ticks.cross(
                step.tickNext,
                state.pnl,
                false
            );

            state.sharesPerTickX24 = LiquidityMath
                .addDelta(state.sharesPerTickX24, netSharesPerTickX24)
                .u128();
        } else if (state.fr != step.frStart) {
            // recompute unless we're on a lower tick boundary (i.e. already transitioned ticks), and haven't moved
            state.tick = TickMath.getTickAtFR(state.fr);
        }
    }
}
