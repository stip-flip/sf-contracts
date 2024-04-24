pragma solidity >=0.8.6;

import '../libraries/LiquidityMath.sol';
import '../libraries/SafeCast.sol';
import '../libraries/TickMath.sol';
import './Swap.sol';

library Preview {
    using SafeCast for uint;
    using TickMath for int24;

    struct EnterParams {
        int swapIn;
        uint8 decimals;
        uint24 fee;
        int24 tickSpacing;
        int96 accFR;
        uint64 price;
    }

    function Enter(
        ISynthState.Slot0 storage slot0,
        ISynthState.Slot1 storage slot1,
        ISynthState.Slot2 storage slot2,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        EnterParams memory params
    ) internal view returns (int swapOut, uint96 feeAmount, int80 frAfter) {
        // substract the swap fees from the swap amount and convert to an unsigned integer
        bool derivative = params.swapIn < 0;

        int liquidities;
        // if swapIn is expressed in underlying token, translate to liquidities at the last price
        if (derivative) {
            liquidities = int96(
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
            liquidities = params.swapIn;
        }

        feeAmount = FixedPointMathLib
            .mulDivDown(uint(liquidities), params.fee, 1e4)
            .u96();

        if (derivative) {
            // swapOut expressed as liquidities
            swapOut = liquidities;
        } else {
            // swapOut expressed as derivative
            swapOut = -int(
                LiquidityMath.liquidityToBalance(
                    uint(params.swapIn).u96() - feeAmount,
                    params.price,
                    params.decimals
                )
            );
        }

        SwapLogic.PreviewSwapState memory state = SwapLogic.PreviewSwapState({
            amountSpecifiedRemaining: 0, // setted up in the preview function
            tick: slot1.tick,
            tickRatio: slot1.tickRatio
        });

        int96 liquidityToMove = LiquidityMath.rebalance(
            slot0.totalLiquidities,
            slot2.lastPrice,
            params.price
        );

        state = SwapLogic.previewSwap(
            ticks,
            tickBitmap,
            state,
            SwapLogic.PreviewSwapParams({
                pnl: slot0.pnl,
                amountToSwap: int96(liquidities) -
                    int96(feeAmount) +
                    liquidityToMove +
                    params.accFR,
                frLimit: type(int80).max,
                tickSpacing: params.tickSpacing
            })
        );

        frAfter = state.tick.iToFR();
    }
}
