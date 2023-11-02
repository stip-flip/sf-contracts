pragma solidity ^0.8.0;

import '../libraries/Position.sol';
import '../libraries/SafeCast.sol';
import '../libraries/TickMath.sol';
import '../libraries/TickBitmap.sol';
import '../libraries/LiquidityMath.sol';

import '../interfaces/pool/IPoolState.sol';

library PositionLogic {
    using Position for mapping(bytes32 => Position.Info);
    using Position for Position.Info;
    using Tick for mapping(int24 => Tick.Info);
    /// @inheritdoc IPoolState
    using TickBitmap for mapping(int16 => uint);

    using SafeCast for uint;

    /// @dev Common checks for valid tick inputs.
    function checkTicks(int24 tickLower, int24 tickUpper) internal pure {
        require(tickLower < tickUpper, 'TLU');
        require(tickLower >= TickMath.MIN_TICK, 'TLM');
        require(tickUpper <= TickMath.MAX_TICK, 'TUM');
    }

    struct UpdateTickParams {
        // the lower and upper tick of the position
        int24 tickLower;
        int24 tickUpper;
        int24 tickSpacing;
        /// @notice the amount of liquidity to add/remove
        int96 liquidityDelta;
        int24 tick;
        int80 pnl;
    }

    function updateTicks(
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        UpdateTickParams memory params
    ) internal {
        uint24 tickDelta = uint24(params.tickUpper - params.tickLower);

        bool flipped = ticks.update(
            tickBitmap,
            Tick.UpdateParams({
                tick: params.tickLower,
                currentTick: params.tick,
                tickSpacing: params.tickSpacing,
                liquidityDelta: params.liquidityDelta,
                tickDelta: tickDelta,
                upper: false,
                // maxLiquidity: maxLiquidityPerTick,
                pnl: params.pnl
            })
        );
        if (flipped) {
            tickBitmap.flipTick(params.tickLower, params.tickSpacing);
        }
        flipped = ticks.update(
            tickBitmap,
            Tick.UpdateParams({
                tick: params.tickUpper,
                currentTick: params.tick,
                tickSpacing: params.tickSpacing,
                liquidityDelta: params.liquidityDelta,
                tickDelta: tickDelta,
                upper: true,
                // maxLiquidity: maxLiquidityPerTick,
                pnl: params.pnl
            })
        );
        if (flipped) {
            tickBitmap.flipTick(params.tickUpper, params.tickSpacing);
        }
    }

    struct ModifyPositionParams {
        // the address that owns the position
        address owner;
        // the lower and upper tick of the position
        int24 tickLower;
        int24 tickUpper;
        int24 tickSpacing;
        /// @notice the amount of liquidity to add/remove
        int96 liquidityDelta;
    }

    /// @notice Updates a position for a given amount of liquidity, mark a checkpoint in the fee growth
    /// @param slot0 The storage slot containing pool state
    /// @param slot1 The storage slot containing pool state
    /// @param positions The mapping containing all user positions
    /// @param ticks The mapping containing all initialized ticks
    /// @param tickBitmap The mapping that let us navigate all initialized ticks
    /// @param params The parameters of the position update
    function modifyPosition(
        IPoolState.Slot0 storage slot0,
        IPoolState.Slot1 storage slot1,
        mapping(bytes32 => Position.Info) storage positions,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        ModifyPositionParams memory params
    )
        internal
        returns (
            Position.Info storage position,
            int96 liquidityActive,
            int96 liquidityInactive
        )
    {
        checkTicks(params.tickLower, params.tickUpper);

        position = positions.get(
            params.owner,
            params.tickLower,
            params.tickUpper
        );
        // fee growth inside the range per unit of liquidities
        int80 feeGrowthInside = ticks.getFeeGrowthInside(
            tickBitmap,
            Tick.FeeGrowthInsideParams({
                pnl: slot0.pnl,
                tick: slot1.tick,
                tickSpacing: params.tickSpacing,
                tickLower: params.tickLower,
                tickUpper: params.tickUpper,
                liquidity: position.liquidity
            })
        );
        if (params.liquidityDelta < 0) {
            // ensure that the liquidity delta is below the position total value
            require(
                int96(position.liquidity) + params.liquidityDelta <=
                    int96(position.value(feeGrowthInside)),
                'LDP'
            );
        }

        if (position.liquidity != 0) {
            // update the liquidity delta, accounting for the current position pnl
            params.liquidityDelta += position.pnl(feeGrowthInside);
        }

        if (params.liquidityDelta != 0) {
            updateTicks(
                ticks,
                tickBitmap,
                UpdateTickParams({
                    tickLower: params.tickLower,
                    tickUpper: params.tickUpper,
                    tickSpacing: params.tickSpacing,
                    liquidityDelta: params.liquidityDelta,
                    tick: slot1.tick,
                    pnl: slot0.pnl
                })
            );
        }

        int128 liquidityDeltaPerTickX24;

        (
            liquidityActive,
            liquidityInactive,
            liquidityDeltaPerTickX24
        ) = TickMath.getAmounts(
            params.tickLower,
            params.tickUpper,
            params.liquidityDelta,
            slot0.fr
        );

        if (params.liquidityDelta != 0) {
            if (
                slot1.tick > params.tickLower && slot1.tick < params.tickUpper
            ) {
                // current tick is inside the passed range
                uint128 liquidityBeforeX24 = slot1.liquidityPerTickX24; // SLOAD for gas optimization
                slot1.liquidityPerTickX24 = LiquidityMath
                    .addDelta(liquidityBeforeX24, liquidityDeltaPerTickX24)
                    .u128();
            }
        }

        position.update(params.liquidityDelta, feeGrowthInside);
    }
}
