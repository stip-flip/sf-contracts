pragma solidity ^0.8.0;

import '../libraries/SafeCast.sol';
import '../libraries/Tick.sol';
import '../libraries/Shares.sol';
import '../interfaces/IPool.sol';
import '../libraries/Constants.sol';

import './Swap.sol';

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
        // how much liquidity is present in the other side of the tick ratio
        uint96 previousLiquidity;
        // how much liquidity is available in this step
        uint96 liquidityAvailable;
        // how much liquidity are present in this tick
        // uint96 liquidityInRange;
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
        // we swap the amount of liquidities minus the swap fees that will compound back into the liquidity swapped
        state.amountSpecifiedRemaining -= swapFees * 2;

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
            uint128 sharesRatio = ticks[state.tick].ratioInside;

            (step.previousLiquidity, step.liquidityAvailable, ) = ticks
                .liquiditiesAvailable(sharesRatio, state.tickRatio, state.tick);

            // if there is no liquidityAvailable, bail out and move on to the next tick
            if (step.liquidityAvailable == 0) {
                int24 tickNext = tickBitmap.nextInitializedTick(
                    state.tick,
                    params.tickSpacing,
                    false
                );

                state.tickRatio = 0;
                // update the ratio outside of the tick we are leaving with active liquidities
                ticks[state.tick].ratioOutside = FixedPointMathLib
                    .mulDivDown(state.pnl, RAY, ticks[state.tick].ratioInside)
                    .u128();
                // move on to the next tick
                state.tick = tickNext;
                continue;
            }

            step.liquidityMoved = step.liquidityAvailable >
                state.amountSpecifiedRemaining
                ? state.amountSpecifiedRemaining
                : step.liquidityAvailable;

            step.feeAmount = FixedPointMathLib
                .mulDivUp(
                    step.liquidityMoved,
                    swapFees,
                    params.amountToSwap - (swapFees * 2) - oracleFees
                )
                .u96();

            // feeAmount needs to be divided, one part goes to all active liquidities, and the other to the partially active liquidity
            uint96 inactiveFee = FixedPointMathLib
                .mulDivUp(
                    step.feeAmount,
                    step.previousLiquidity + step.liquidityMoved,
                    state.totalLiquidities + step.liquidityMoved
                )
                .u96();

            state.pnl = Shares.computeRatio(
                state.pnl,
                step.feeAmount,
                state.totalLiquidities + step.liquidityMoved
            );

            ticks[state.tick].ratioInside = Shares.computeRatio(
                ticks[state.tick].ratioInside,
                inactiveFee,
                step.previousLiquidity + step.liquidityAvailable
            );

            if (state.amountSpecifiedRemaining > step.liquidityAvailable) {
                state.amountSpecifiedRemaining -= step.liquidityAvailable;

                int24 tickNext = tickBitmap.nextInitializedTick(
                    state.tick,
                    params.tickSpacing,
                    false
                );

                state.tickRatio = 0;
                // update the ratio outside of the tick we are "leaving"
                ticks[state.tick].ratioOutside = FixedPointMathLib
                    .mulDivDown(state.pnl, RAY, ticks[state.tick].ratioInside)
                    .u128();

                // move on to the next tick
                state.tick = tickNext;
            } else {
                state.amountSpecifiedRemaining = 0;

                // recompute the tickRatio
                state.tickRatio = ticks.newTickRatio(
                    ticks[state.tick].ratioInside,
                    state.tickRatio,
                    step.liquidityMoved + inactiveFee,
                    state.tick,
                    true
                );
            }
            // the step fees have accumulated in the total liquidities
            state.totalLiquidities += step.liquidityMoved + step.feeAmount;
        }

        // update slot0 and slot1 storage variables
        if (state.tick != slot1.tick) {
            slot1.tick = state.tick;
        }

        if (slot1.tickRatio != state.tickRatio) {
            slot1.tickRatio = state.tickRatio;
        }
        liquidityMoved = state.totalLiquidities - slot0.totalLiquidities;

        slot0.totalLiquidities = state.totalLiquidities;
        slot0.pnl = state.pnl;

        emit Swap(liquidityMoved, state.tick);
    }

    struct PreviewParams {
        int swapIn;
        uint8 decimals;
        uint24 fee;
        int24 tickSpacing;
        uint64 price;
        uint64 lastPrice;
        int96 accFR;
    }

    struct PreviewState {
        bool derivative;
        int96 liquidityToMove;
        int liquidities;
    }

    struct PreviewResult {
        int swapOut;
        uint96 feeAmount;
        int80 frAfter;
    }

    function preview(
        IPoolState.Slot0 storage slot0,
        IPoolState.Slot1 storage slot1,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        PreviewParams memory params
    ) external view returns (PreviewResult memory r) {
        PreviewState memory state;
        // substract the swap fees from the swap amount and convert to an unsigned integer
        state.derivative = params.swapIn < 0;

        // if swapIn is expressed in underlying token, translate to liquidities at the last price
        if (state.derivative) {
            state.liquidities = int96(
                LiquidityMath.balanceToLiquidity(
                    FixedPointMathLib.mulDivDown(
                        uint(-params.swapIn),
                        1e4 + params.fee,
                        1e4
                    ), // apply the swap fees to swap in
                    params.price,
                    params.decimals
                )
            );
        } else {
            state.liquidities = params.swapIn;
        }

        r.feeAmount = FixedPointMathLib
            .mulDivDown(uint(state.liquidities), params.fee, 1e4)
            .u96();

        if (state.derivative) {
            // swapOut expressed as liquidities
            r.swapOut = state.liquidities;
        } else {
            // swapOut expressed as derivative
            r.swapOut = -int(
                LiquidityMath.liquidityToBalance(
                    uint(params.swapIn).u96() - r.feeAmount,
                    params.price,
                    params.decimals
                )
            );
        }

        SwapLogic.PreviewSwapState memory swapState = SwapLogic
            .PreviewSwapState({
                amountSpecifiedRemaining: 0, // setted up in the preview function
                tick: slot1.tick,
                tickRatio: slot1.tickRatio
            });

        state.liquidityToMove = LiquidityMath.rebalance(
            slot0.totalLiquidities,
            params.lastPrice,
            params.price
        );

        swapState = SwapLogic.previewSwap(
            ticks,
            tickBitmap,
            swapState,
            SwapLogic.PreviewSwapParams({
                pnl: slot0.pnl,
                amountToSwap: int96(state.liquidities) -
                    int96(r.feeAmount) +
                    state.liquidityToMove +
                    params.accFR,
                frLimit: type(int80).max,
                tickSpacing: 10
            })
        );

        r.frAfter = swapState.tick.iToFR();
    }
}
