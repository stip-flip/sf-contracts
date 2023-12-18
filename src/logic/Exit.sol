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
        uint amountSpecifiedRemainingX24;
        // current funding rate
        int80 fr;
        // the tick associated with the current price
        int24 tick;
        // the current total liquidities actives
        uint totalLiquiditiesX24;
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
        // the previous tick (uppertick) of the swap, to compute the pnl and ratio inside
        int24 previousTick;
        // how much is being swapped in in this step
        uint liquidityMovedX24;
        // how much fee is being paid in this step
        uint feeAmountX24;
        // how much liquidity are available in that step
        // uint128 liquidityPerTickX24;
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
            amountSpecifiedRemainingX24: params.amountToSwap.x24(),
            fr: slot0.fr,
            tick: slot1.tick,
            totalLiquiditiesX24: slot0.totalLiquidities.x24(),
            pnl: slot0.pnl,
            sharesPerTickX24: slot1.sharesPerTickX24
        });

        StepComputations memory step;

        step.previousTick = tickBitmap.nextInitializedTick(
            state.tick,
            params.tickSpacing,
            false
        );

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
            (state.pnl, ticks[step.previousTick].ratioInside) = applyTraderPnl(
                state,
                params,
                ticks[step.previousTick].ratioInside,
                step.previousTick
            );
        }

        // continue swapping as long as we haven't used the entire input and haven't reached the price limit
        while (
            state.amountSpecifiedRemainingX24 != 0 && state.fr != params.frLimit
        ) {
            console.log('step');
            state.fr = state.fr;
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

            console.log('spt:', state.sharesPerTickX24);
            console.log('ratio:', ticks[step.previousTick].ratioInside);
            console.logInt(step.tickNext);
            console.logInt(step.previousTick);
            console.logInt(state.tick);

            uint128 liquidityPerTickX24 = uint128(
                FixedPointMathLib.mulDivDown(
                    state.sharesPerTickX24,
                    ticks[step.previousTick].ratioInside,
                    RAY
                )
            );

            (state.pnl, ticks[step.previousTick].ratioInside) = computeStep(
                state,
                step,
                params,
                frNext,
                liquidityPerTickX24,
                ticks[step.previousTick].ratioInside
            );

            state.totalLiquiditiesX24 -= step.liquidityMovedX24;

            console.log('done');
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

        liquidityMoved = (params.amountToSwap.x24() -
            state.amountSpecifiedRemainingX24).fromX24().u96();

        slot0.totalLiquidities = state.totalLiquiditiesX24.fromX24().u96();
        slot0.pnl = state.pnl;

        emit Swap(liquidityMoved, state.fr, state.sharesPerTickX24, state.tick);
    }

    function applyTraderPnl(
        SwapState memory state,
        SwapParams memory params,
        uint128 previousRatioInside,
        int24 upperTick
    ) internal view returns (uint128 pnl, uint128 ratioInside) {
        uint128 liquidityPerTickX24 = uint128(
            FixedPointMathLib.mulDivDown(
                state.sharesPerTickX24,
                previousRatioInside,
                RAY
            )
        );
        // this represent the amount of liquidity above the current FR in the current tick range
        uint upperLiquidityX24 = LiquidityMath.liquidityDeltaFromFRX24(
            uint80(upperTick.iToFR() - state.fr),
            liquidityPerTickX24
        );

        // increase the total pnl of the pool with the trader pnl
        pnl = Shares.computeRatioWithPnL(
            state.pnl,
            -params.pnlSnapshot.x24(),
            state.totalLiquiditiesX24
        );
        // increase the ratioInside to the next initialised tick, pro rata to the filling of the current range
        ratioInside = Shares.computeRatioWithPnL(
            previousRatioInside,
            -params.pnlSnapshot.x24(),
            state.totalLiquiditiesX24 + upperLiquidityX24
        );
    }

    /// @notice Computes the result of swapping some amount in, or amount out, given the parameters of the swap
    /// @dev The fee, plus the amount in, will never exceed the amount remaining if the swap's `amountSpecified` is positive
    /// @param state The swap global state
    /// @param step The swap step
    /// @param params The swap parameters
    /// @param frNext the fr of the next tick
    /// @param liquidityPerTickX24 The in range liquidityPerTick * 1e24
    /// @param previousRatioInside The ratio inside of the upper tick
    function computeStep(
        SwapState memory state,
        StepComputations memory step,
        SwapParams memory params,
        int80 frNext,
        uint128 liquidityPerTickX24,
        uint128 previousRatioInside
    ) internal view returns (uint128 pnl, uint128 ratioInside) {
        // step.liquidityMovedX24 = LiquidityMath.liquidityDeltaFromFRX24(
        //     TickMath.deltaFR(
        //         state.fr,
        //         params.frLimit > frNext ? params.frLimit : frNext
        //     ),
        //     liquidityPerTickX24
        // );
        step.liquidityMovedX24 = FixedPointMathLib.mulDivUp(
            TickMath.deltaFR(
                state.fr,
                params.frLimit > frNext ? params.frLimit : frNext
            ),
            liquidityPerTickX24,
            TickMath.FR_PRECISION
        );

        step.liquidityMovedX24 = step.liquidityMovedX24 >
            state.amountSpecifiedRemainingX24
            ? state.amountSpecifiedRemainingX24
            : step.liquidityMovedX24;

        step.feeAmountX24 = FixedPointMathLib
            .mulDivDown(step.liquidityMovedX24, params.fee, 1e4)
            .u96();

        if (step.feeAmountX24 > 0) {
            uint upperLiquidityX24 = LiquidityMath.liquidityDeltaFromFRX24(
                TickMath.deltaFR(step.previousTick.iToFR(), step.frStart),
                liquidityPerTickX24
            );

            pnl = Shares.computeRatio(
                state.pnl,
                step.feeAmountX24,
                state.totalLiquiditiesX24
            );

            // we keep accounting of ratioInside for the tick on the right of the range
            // since that range is not fully filled, we add the liquidity left in range to the totalLiquidities
            ratioInside = Shares.computeRatio(
                previousRatioInside,
                step.feeAmountX24,
                state.totalLiquiditiesX24 + upperLiquidityX24
            );
        }

        // if liquidityRemaining is higher than liquidity moved ratio after is equal to the next tick
        if (state.amountSpecifiedRemainingX24 > step.liquidityMovedX24) {
            // if (false) {
            console.log('exit hey', step.liquidityMovedX24, step.feeAmountX24);
            // we move all the way to the next active tick or the fr limit
            state.fr = params.frLimit > frNext ? params.frLimit : frNext;
            // amountSpecifiedRemaining decrease by the amount of liquidity moved
            console.log(
                'ok',
                state.amountSpecifiedRemainingX24,
                step.liquidityMovedX24
            );
            state.amountSpecifiedRemainingX24 -= step.liquidityMovedX24;
            console.log('not ok');
        }
        // if liquidity remaining is lower that liquidity moved, we compute the price after the swap
        else {
            console.log('exit hoy', step.liquidityMovedX24, step.feeAmountX24);
            state.fr = LiquidityMath.subFRDelta(
                state.fr,
                LiquidityMath.deltaFRFromX24(
                    step.liquidityMovedX24,
                    liquidityPerTickX24
                )
            );
            console.logInt(state.fr);
            // state.amountSpecifiedRemaining -= step.liquidityMoved;
            state.amountSpecifiedRemainingX24 -= step.liquidityMovedX24;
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
            // keep a memory of the previous tick for the next loop
            step.previousTick = step.tickNext;

            // if the tick is initialized, run the tick transition
            int netSharesPerTickX24 = ticks.cross(
                step.tickNext,
                state.pnl,
                true
            );

            state.sharesPerTickX24 = LiquidityMath
                .addDelta(state.sharesPerTickX24, -netSharesPerTickX24)
                .u128();
            console.log('hi');
        } else if (state.fr != step.frStart) {
            // recompute unless we're on a lower tick boundary (i.e. already transitioned ticks), and haven't moved
            console.log('oh');
            state.tick = TickMath.getTickAtFR(state.fr);
        }
    }
}
