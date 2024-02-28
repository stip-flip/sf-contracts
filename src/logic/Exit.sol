pragma solidity ^0.8.0;

import '../libraries/Tick.sol';
import '../libraries/Shares.sol';
import '../interfaces/IPool.sol';
import '../libraries/Constants.sol';

import './Swap.sol';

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
    }

    struct SwapParams {
        // the amount remaining to be swapped
        uint96 amountToSwap;
        int80 frLimit;
        int24 tickSpacing;
        uint24 fee;
        uint24 oracleFee;
        int96 traderPnL;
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
        StepComputations memory step;

        // cache the amount of fees for this swap
        swapFees = FixedPointMathLib
            .mulDivDown(params.amountToSwap, params.fee, 1e4)
            .u96();
        // some of the swap fees needs to be reserved for the oracle
        oracleFees = FixedPointMathLib
            .mulDivUp(swapFees, params.oracleFee, 1e4)
            .u96();

        swapFees -= oracleFees;

        int96 liquidityProviderPnL = int96(swapFees) - params.traderPnL;

        accumulatePnL(slot0, slot1, ticks, liquidityProviderPnL);

        SwapState memory state = SwapState({
            // amountToSwap adjust for the pnl as well, less swap if pnl is negative, and vice versa
            amountSpecifiedRemaining: uint96(
                int96(params.amountToSwap) + liquidityProviderPnL
            ),
            tick: slot1.tick,
            // once the pnl is settled, we report that pnl to the total liquidities
            totalLiquidities: uint96(
                int96(slot0.totalLiquidities) + liquidityProviderPnL
            ),
            tickRatio: slot1.tickRatio
        });

        state.totalLiquidities -= state.amountSpecifiedRemaining;

        // continue swapping as long as we haven't used the entire input and haven't reached the price limit
        while (
            state.amountSpecifiedRemaining != 0 &&
            state.tick.iToFR() >= params.frLimit
        ) {
            // use a sharesRatio intact from the fees accumulating during the exit
            uint128 sharesRatio = ticks[state.tick].ratioInside;

            (step.liquidityAvailable, step.upperLiquidity, ) = ticks
                .liquiditiesAvailable(sharesRatio, state.tickRatio, state.tick);

            if (state.amountSpecifiedRemaining > step.liquidityAvailable) {
                state.amountSpecifiedRemaining -= step.liquidityAvailable;

                // we need to get to the next tick
                int24 tickNext = tickBitmap.nextInitializedTick(
                    state.tick - 1,
                    params.tickSpacing,
                    true
                );

                state.tickRatio = RAY.u128();
                // update the ratio inside of the tick we are "uncovering"
                ticks[tickNext].ratioInside = FixedPointMathLib
                    .mulDivDown(slot0.pnl, RAY, ticks[tickNext].ratioOutside)
                    .u128();

                // move on to the next tick
                state.tick = tickNext;
            } else {
                // recompute the tickRatio
                state.tickRatio = ticks.newTickRatio(
                    sharesRatio,
                    state.tickRatio,
                    state.amountSpecifiedRemaining,
                    state.tick,
                    false
                );
                state.amountSpecifiedRemaining = 0;
            }
        }
        // update slot0 and slot1 storage variables
        if (state.tick != slot1.tick) {
            slot1.tick = state.tick;
        }

        if (slot1.tickRatio != state.tickRatio) {
            slot1.tickRatio = state.tickRatio;
        }
        state.totalLiquidities += state.amountSpecifiedRemaining;

        liquidityMoved = slot0.totalLiquidities - state.totalLiquidities;

        slot0.totalLiquidities = state.totalLiquidities;

        emit Swap(liquidityMoved, state.tick);
    }

    /// @notice accumulate fees in the pool once and for all
    /// slot0.totoLiquidities will be updated accordingly, as the pnl is compounded into existing active liquidities
    function accumulatePnL(
        IPool.Slot0 storage slot0,
        IPool.Slot1 storage slot1,
        mapping(int24 => Tick.Info) storage ticks,
        int96 liquidityProviderPnL
    ) internal {
        // if totalLIquidities is zero return
        if (slot0.totalLiquidities == 0) return;
        (uint96 liquidityAvailable, uint96 upperLiquidity, ) = ticks
            .liquiditiesAvailable(
                ticks[slot1.tick].ratioInside,
                slot1.tickRatio,
                slot1.tick
            );

        slot0.pnl = Shares.computeRatioWithPnL(
            slot0.pnl,
            liquidityProviderPnL,
            slot0.totalLiquidities
        );

        ticks[slot1.tick].ratioInside = Shares.computeRatioWithPnL(
            ticks[slot1.tick].ratioInside,
            FixedPointMathLib
                .iMulDivDown(
                    liquidityProviderPnL,
                    liquidityAvailable,
                    slot0.totalLiquidities
                )
                .i96(),
            liquidityAvailable + upperLiquidity
        );

        // we also need to update the tickRatio,
        // to have the fee accumulate on the liquidityAvailable side
        // and not on the upper liquidity side

        // how much fees accumulated in the current tick
        int96 tickFees = FixedPointMathLib
            .iMulDivDown(
                liquidityProviderPnL,
                liquidityAvailable,
                slot0.totalLiquidities
            )
            .i96();

        // how much fees accumulated in the upper tick
        int96 upperTickFees = FixedPointMathLib
            .iMulDivUp(
                tickFees,
                upperLiquidity,
                liquidityAvailable + upperLiquidity
            )
            .i96();

        if (upperTickFees == 0) return;
        // move the tick ratio
        if (upperTickFees > 0) {
            slot1.tickRatio = ticks.newTickRatio(
                ticks[slot1.tick].ratioInside,
                slot1.tickRatio,
                uint96(upperTickFees),
                slot1.tick,
                true
            );
        } else {
            slot1.tickRatio = ticks.newTickRatio(
                ticks[slot1.tick].ratioInside,
                slot1.tickRatio,
                uint96(-upperTickFees),
                slot1.tick,
                false
            );
        }

        // once the pnl is settled, we report that pnl to the total liquidities
        slot0.totalLiquidities = uint96(
            int96(slot0.totalLiquidities) + liquidityProviderPnL
        );
    }

    struct PreviewParams {
        int swapIn;
        uint sharesBalance;
        uint balance;
        uint averageSharesValue;
        uint128 pnl;
        uint24 fee;
        uint64 price;
        int96 accFR;
        uint96 poolDebt;
        uint96 totalLiquidities;
    }

    struct PreviewResult {
        int swapOut;
        uint96 feeAmount;
        int80 frAfter;
    }

    function preview(
        IPoolState.Slot1 storage slot1,
        IPoolState.Slot2 storage slot2,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        PreviewParams memory params
    ) external view returns (PreviewResult memory r) {
        if (params.swapIn == 0) params.swapIn = int(params.sharesBalance);
        // substract the swap fees from the swap amount and convert to an unsigned integer

        // int traderPnL_ = liquidities -
        //     int(
        //         FixedPointMathLib.mulDivUp(
        //             shares_,
        //             params.averageSharesValue,
        //             WAD
        //         )
        //     );

        int liquidities = _liquidities(slot2, params, params.swapIn > 0);

        r.feeAmount = FixedPointMathLib
            .mulDivDown(uint(liquidities), params.fee, 1e4)
            .u96();

        if (params.swapIn > 0) {
            // swapIn expressed as liquidities
            // @todo remove the fee amount
            r.swapOut = -liquidities;
        } else {
            // swapIn expressed as derivative
            // @todo remove the fee amount
            r.swapOut = int(
                LiquidityMath.liquidityToBalance(
                    uint(-params.swapIn).u96(),
                    params.price
                )
            );
        }

        int96 priceRebalance = LiquidityMath.rebalance(
            params.totalLiquidities,
            slot2.lastPrice,
            params.price
        );

        r.frAfter = previewSwap(
            slot1,
            ticks,
            tickBitmap,
            params,
            FixedPointMathLib
                .iMulDivDown(
                    -priceRebalance - params.accFR - liquidities,
                    params.totalLiquidities,
                    params.totalLiquidities + params.poolDebt
                )
                .i96()
        );
    }

    function previewSwap(
        IPoolState.Slot1 storage slot1,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        PreviewParams memory params,
        int96 amountToSwap
    ) internal view returns (int80) {
        // compute the fr after such a swap
        SwapLogic.PreviewSwapState memory state = SwapLogic.PreviewSwapState({
            amountSpecifiedRemaining: 0, // setted up in the preview function
            tick: slot1.tick,
            tickRatio: slot1.tickRatio
        });

        return
            SwapLogic
                .previewSwap(
                    ticks,
                    tickBitmap,
                    state,
                    SwapLogic.PreviewSwapParams({
                        pnl: params.pnl,
                        amountToSwap: amountToSwap,
                        frLimit: type(int80).min,
                        tickSpacing: 10
                    })
                )
                .tick
                .iToFR();
    }

    function _liquidities(
        IPoolState.Slot2 storage slot2,
        PreviewParams memory params,
        bool derivative
    ) internal view returns (int liquidities) {
        uint shares_;

        if (derivative) {
            shares_ = FixedPointMathLib.mulDivDown(
                uint(params.swapIn),
                params.sharesBalance,
                params.balance
            );

            liquidities = int(sharesValueWithRebalance(slot2, params, shares_));
        } else {
            liquidities = -params.swapIn;
            shares_ = FixedPointMathLib.mulDivDown(
                uint(liquidities),
                slot2.totalShares,
                params.totalLiquidities + params.poolDebt
            );
        }
    }

    /// @notice get the shares value, while applying a virtual rebalancing to the pool before, ie updating the accumulated FR and price change
    function sharesValueWithRebalance(
        IPoolState.Slot2 storage slot2,
        PreviewParams memory params,
        uint shares_
    ) internal view returns (uint) {
        if (slot2.totalShares == 0) return 0;
        int96 liquidityToMove = LiquidityMath.rebalance(
            params.totalLiquidities + params.poolDebt,
            slot2.lastPrice,
            params.price
        );

        uint96 ttl = params.totalLiquidities +
            (
                liquidityToMove > 0
                    ? uint96(liquidityToMove)
                    : uint96(-liquidityToMove)
            ) +
            (params.accFR > 0 ? uint96(params.accFR) : uint96(-params.accFR)) +
            params.poolDebt;

        return FixedPointMathLib.mulDivDown(shares_, ttl, slot2.totalShares);
    }
}
