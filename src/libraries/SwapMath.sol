// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.5.0;

import './TickMath.sol';
import './Tick.sol';
import './Constants.sol';

import '@solmate/utils/FixedPointMathLib.sol';

/// @title Computes the result of a swap within ticks
/// @notice Contains methods for computing the result of a swap within a single tick price range, i.e., a single tick.
library SwapMath {
    using TickMath for int24;
    using TickMath for uint160;
    using TickMath for uint;
    using Tick for mapping(int24 => Tick.Info);
    using TickBitmap for mapping(int16 => uint);

    struct SwapCache {
        uint amountSpecified;
        // the protocol fee for the input token
        uint8 feeProtocol;
        // liquidityPerTickX24 at the beginning of the swap
        uint liquidityStartX24;
    }

    // the top level state of the swap, the results of which are recorded in storage at the end
    struct SwapState {
        // the amount remaining to be swapped in/out of the input/output asset
        uint amountSpecifiedRemaining;
        // current funding rate
        int160 fr;
        // the tick associated with the current price
        int24 tick;
        // the current total liquidities actives
        uint totalLiquidities;
        // the current pnl, it does change on each step, because swap fees accumulate
        int pnl;
        // amount of input token paid as protocol fee
        uint128 protocolFee;
        // the current liquidityPerTickX24 in range
        uint liquidityPerTickX24;
        // fee taken for this swap as swap fees
        uint feeAmount;
    }

    struct StepComputations {
        // the price at the beginning of the step
        int160 frStart;
        // the next tick to swap to from the current tick in the swap direction
        int24 tickNext;
        // whether tickNext is initialized or not
        bool initialized;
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
        int pnlSnapshot;
        bool zeroForOne;
    }

    function swap(
        SwapState memory state,
        SwapParams memory params,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap
    ) internal {
        uint totalFees;

        // cache the amount of fees for this swap
        if (params.fee != 0) {
            totalFees = FixedPointMathLib.mulDivUp(
                state.amountSpecifiedRemaining,
                params.fee,
                1e4
            );
        }
        // continue swapping as long as we haven't used the entire input/output and haven't reached the price limit
        while (
            state.amountSpecifiedRemaining != 0 && state.fr != params.frLimit
        ) {
            StepComputations memory step;

            step.frStart = state.fr;
            (step.tickNext) = tickBitmap.nextInitializedTick(
                state.tick,
                params.tickSpacing,
                params.zeroForOne
            );

            // Mark trader pnl if any,
            // @todo might be able to wrap it in the if statement below, as pnlSnapshot are passed only when fees are on
            // pnlSnapshot also occur only when swap is zeroforOne(<<) (trader exit)
            if (params.pnlSnapshot != 0) {
                // find the previous tick (upper tick in zeroForOne)
                int24 upperTick = tickBitmap.nextInitializedTick(
                    state.tick,
                    params.tickSpacing,
                    false
                );
                // increase the feeGrowthInside to the next initialised tick, pro rata to the filling of the current range
                ticks[upperTick].feeGrowthInside +=
                    int(params.pnlSnapshot * PRECISION) /
                    int(
                        state.totalLiquidities +
                            LiquidityMath.liquidityDeltaFromFR(
                                uint160(upperTick.iToFR() - step.frStart),
                                state.liquidityPerTickX24
                            )
                    );
                params.pnlSnapshot = 0;
            }

            // ensure that we do not overshoot the min/max tick, as the tick bitmap is not aware of these bounds
            if (step.tickNext < TickMath.MIN_TICK) {
                step.tickNext = TickMath.MIN_TICK;
            } else if (step.tickNext > TickMath.MAX_TICK) {
                step.tickNext = TickMath.MAX_TICK;
            }

            int160 frNext = int160(step.tickNext.iToFR());
            // compute values to swap to the target tick, price limit, or point where input/output amount is exhausted
            (
                step.liquidityMoved,
                step.liquidityAvailable,
                step.feeAmount
            ) = computeSwapStep(
                state,
                (
                    !params.zeroForOne
                        ? frNext > params.frLimit
                        : frNext < params.frLimit
                )
                    ? params.frLimit
                    : int160(step.tickNext.iToFR()),
                params.fee,
                totalFees
            );
            state.feeAmount += step.feeAmount;
            // assign the swapfees to the feeGrowthInside of the next initialised tick, pro rata to the filling of the current range
            if (step.feeAmount > 0) {
                if (params.zeroForOne) {
                    // find the previous tick, you might be able to optimize here, by using the previous tickNext
                    int24 previousTick = tickBitmap.nextInitializedTick(
                        state.tick, // @todo debug that issue when going backward in the ticks,
                        params.tickSpacing,
                        false
                    );
                    state.pnl += int(
                        FixedPointMathLib.mulDivUp(
                            step.feeAmount,
                            uint(PRECISION),
                            (state.totalLiquidities)
                        )
                    );
                    // we keep accounting of feeGrowthInside for the tick on the right of the range
                    // since that range is not fully filled, we add the liquidity left in range to the totalLiquidities
                    ticks[previousTick].feeGrowthInside += int(
                        FixedPointMathLib.mulDivDown(
                            step.feeAmount,
                            uint(PRECISION),
                            state.totalLiquidities +
                                LiquidityMath.liquidityDeltaFromFR(
                                    uint160(
                                        previousTick.iToFR() - step.frStart
                                    ),
                                    state.liquidityPerTickX24
                                )
                        )
                    );
                } else {
                    state.pnl += int(
                        FixedPointMathLib.mulDivUp(
                            step.feeAmount,
                            uint(PRECISION),
                            (state.totalLiquidities + step.liquidityMoved)
                        )
                    );

                    ticks[step.tickNext].feeGrowthInside += int(
                        FixedPointMathLib.mulDivDown(
                            step.feeAmount,
                            uint(PRECISION),
                            (state.totalLiquidities + step.liquidityAvailable)
                        )
                    );
                }
            }
            if (params.zeroForOne) {
                state.totalLiquidities -= step.liquidityMoved;
            } else {
                state.totalLiquidities += step.liquidityMoved;
            }
            state = computeCrossTickSwap(state, step, ticks, params.zeroForOne);
        }
        if (!params.zeroForOne) {
            // } else {
            // @todo handle the case where we do have some remaining liquidity, which invalidate the current FR
            state.totalLiquidities -= state.feeAmount;
        }
    }

    function previewSwap(
        SwapState memory state,
        SwapParams memory params,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap
    ) internal view returns (SwapState memory) {
        // preview swap is always used with fees on
        uint totalFees = FixedPointMathLib.mulDivUp(
            state.amountSpecifiedRemaining,
            params.fee,
            1e4
        );

        // continue swapping as long as we haven't used the entire input/output and haven't reached the price limit
        while (
            state.amountSpecifiedRemaining != 0 && state.fr != params.frLimit
        ) {
            StepComputations memory step;

            step.frStart = state.fr;
            // @todo we can most probably further optimize here by using nextInitializedTick
            (step.tickNext) = tickBitmap.nextInitializedTick(
                state.tick, // @todo debug that issue when going backward in the ticks,
                params.tickSpacing,
                params.zeroForOne
            );

            // ensure that we do not overshoot the min/max tick, as the tick bitmap is not aware of these bounds
            if (step.tickNext < TickMath.MIN_TICK) {
                step.tickNext = TickMath.MIN_TICK;
            } else if (step.tickNext > TickMath.MAX_TICK) {
                step.tickNext = TickMath.MAX_TICK;
            }

            int160 frNext = int160(step.tickNext.iToFR());
            // compute values to swap to the target tick, price limit, or point where input/output amount is exhausted
            (
                step.liquidityMoved,
                step.liquidityAvailable,
                step.feeAmount
            ) = computeSwapStep(
                state,
                (
                    !params.zeroForOne
                        ? frNext > params.frLimit
                        : frNext < params.frLimit
                )
                    ? params.frLimit
                    : int160(step.tickNext.iToFR()),
                params.fee,
                totalFees
            );
            state.feeAmount += step.feeAmount;
            if (params.zeroForOne) {
                state.totalLiquidities -= step.liquidityMoved;
            } else {
                state.totalLiquidities += step.liquidityMoved;
            }
            if (state.fr == step.tickNext.iToFR()) {
                state.tick = params.zeroForOne
                    ? step.tickNext - 1
                    : step.tickNext;
                int netLiquidityPerTickX24 = ticks[step.tickNext]
                    .netLiquidityPerTickX24;
                if (params.zeroForOne) {
                    netLiquidityPerTickX24 = -netLiquidityPerTickX24;
                }
                state.liquidityPerTickX24 = LiquidityMath.addDelta(
                    state.liquidityPerTickX24,
                    netLiquidityPerTickX24
                );
            } else if (state.fr != step.frStart) {
                state.tick = TickMath.getTickAtFR(state.fr);
            }
        }
        if (!params.zeroForOne) {
            state.totalLiquidities -= state.feeAmount;
        }
        return state;
    }

    /// @notice Computes the result of swapping some amount in, or amount out, given the parameters of the swap
    /// @dev The fee, plus the amount in, will never exceed the amount remaining if the swap's `amountSpecified` is positive
    /// @param state The state
    /// @param frTarget The FR that cannot be exceeded, from which the direction of the swap is inferred
    /// @param feePips The fee taken from the input amount, expressed in hundredths of a bip
    /// @return liquidityMoved The amount of liquidity swapped
    /// @return liquidityAvailable The amount of liquidity available to swap in that step
    /// @return feeAmount The amount of input that will be taken as a fee
    function computeSwapStep(
        SwapState memory state,
        int160 frTarget,
        uint24 feePips,
        uint totalFees
    )
        internal
        pure
        returns (uint liquidityMoved, uint liquidityAvailable, uint feeAmount)
    {
        // we move from 0 to 1, or from 1 to 0
        bool zeroForOne = state.fr >= frTarget;

        uint160 deltaFR = zeroForOne
            ? uint160(state.fr - frTarget)
            : uint160(frTarget - state.fr);

        liquidityMoved = LiquidityMath.liquidityDeltaFromFR(
            deltaFR,
            state.liquidityPerTickX24
        );
        liquidityAvailable = liquidityMoved;

        // @todo see if we can optimize
        feeAmount = FixedPointMathLib.mulDivUp(
            liquidityMoved > state.amountSpecifiedRemaining
                ? state.amountSpecifiedRemaining
                : liquidityMoved,
            feePips,
            1e4
        );
        // if liquidityRemaining is higher than liquidity moved ratio after is equal to the next tick
        if (
            (state.amountSpecifiedRemaining - (zeroForOne ? 0 : totalFees)) >=
            liquidityMoved
        ) {
            state.fr = frTarget;
            state.amountSpecifiedRemaining -= liquidityMoved;
        }
        // if liquidity remaining is lower that liquidity moved, we compute the price after the swap
        else {
            liquidityMoved = state.amountSpecifiedRemaining;
            state.fr = zeroForOne
                ? state.fr -
                    LiquidityMath.deltaFR(
                        state.amountSpecifiedRemaining,
                        state.liquidityPerTickX24
                    )
                : state.fr +
                    LiquidityMath.deltaFR(
                        state.amountSpecifiedRemaining - totalFees,
                        state.liquidityPerTickX24
                    );
            state.amountSpecifiedRemaining = 0;
        }
    }

    // function computeFeeStep()

    /// @dev Decrease amount specified remaining and aggregate trader and total liquidities

    function computeCrossTickSwap(
        SwapState memory state,
        StepComputations memory step,
        mapping(int24 => Tick.Info) storage ticks,
        bool zeroForOne
    ) internal returns (SwapState memory) {
        // shift tick if we reached the next price
        if (state.fr == step.tickNext.iToFR()) {
            state.tick = zeroForOne ? step.tickNext - 1 : step.tickNext;
            // if the tick is initialized, run the tick transition
            // if (step.initialized) {
            int netLiquidityPerTickX24 = ticks.cross(
                step.tickNext,
                state.pnl,
                zeroForOne
            );

            if (zeroForOne) {
                // if we're moving leftward, we interpret liquidityNet as the opposite sign
                // safe because liquidityNet cannot be type(int128).min
                netLiquidityPerTickX24 = -netLiquidityPerTickX24;
            }
            state.liquidityPerTickX24 = LiquidityMath.addDelta(
                state.liquidityPerTickX24,
                netLiquidityPerTickX24
            );
            // }
        } else if (state.fr != step.frStart) {
            // recompute unless we're on a lower tick boundary (i.e. already transitioned ticks), and haven't moved
            state.tick = TickMath.getTickAtFR(state.fr);
        }
        return state;
    }
}
