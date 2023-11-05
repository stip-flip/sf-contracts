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

    /// @notice Emitted when liquidity is minted for a given position
    /// @param sender The address that minted the liquidity
    /// @param owner The owner of the position and recipient of any minted liquidity
    /// @param tickLower The lower tick of the position
    /// @param tickUpper The upper tick of the position
    event Mint(
        address sender,
        address indexed owner,
        int24 indexed tickLower,
        int24 indexed tickUpper,
        int96 liquidityDelta
    );

    /// @notice Emitted when a position's liquidity is removed
    /// @dev Does not withdraw any fees earned by the liquidity position, which must be withdrawn via #collect
    /// @param owner The owner of the position for which liquidity is removed
    /// @param tickLower The lower tick of the position
    /// @param tickUpper The upper tick of the position
    event Burn(
        address indexed owner,
        int24 indexed tickLower,
        int24 indexed tickUpper,
        int96 liquidityDelta
    );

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

    struct MintPositionParams {
        // the address that owns the position
        address owner;
        // the lower and upper tick of the position
        int24 tickLower;
        int24 tickUpper;
        int24 tickSpacing;
        /// @notice the amount of liquidity to add/remove
        int96 liquidityDelta;
    }

    function mintPosition(
        IPoolState.Slot0 storage slot0,
        IPoolState.Slot1 storage slot1,
        mapping(bytes32 => Position.Info) storage positions,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        MintPositionParams memory params
    )
        external
        returns (
            Position.Info storage position,
            int96 liquidityActive,
            int96 liquidityInactive
        )
    {
        // check that the ticks are inside the max FR bound range for a pool
        checkTicks(params.tickLower, params.tickUpper);

        position = positions.get(
            params.owner,
            params.tickLower,
            params.tickUpper
        );

        // If it is a new position make sure the tick for this position are initalized
        if (position.liquidity == 0) {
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

        // if the position existed already, we need to account for the previous accrued PnL and report it to the liquidityDelta
        if (position.liquidity != 0) {
            // update the liquidity delta, accounting for the current position pnl
            params.liquidityDelta += position.pnl(feeGrowthInside);
            // if the liquidityDelta is not 0 update the ticks with the new liquidity delta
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
        }

        if (params.liquidityDelta != 0) {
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

            // update the current liquidity delta per tick if the minting is in range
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

        // update the position with the new liquidityDelta and/or the new feeGrowthInsideLast
        position.update(params.liquidityDelta, feeGrowthInside);

        emit Mint(
            msg.sender,
            params.owner,
            params.tickLower,
            params.tickUpper,
            params.liquidityDelta
        );
    }

    struct BurnPositionParams {
        // the address that owns the position
        address owner;
        // the lower and upper tick of the position
        int24 tickLower;
        int24 tickUpper;
        int24 tickSpacing;
        /// @notice the amount of liquidity to add/remove
        int96 liquidityDelta;
    }

    function burnPosition(
        IPoolState.Slot0 storage slot0,
        IPoolState.Slot1 storage slot1,
        mapping(bytes32 => Position.Info) storage positions,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        BurnPositionParams memory params
    )
        external
        returns (
            Position.Info storage position,
            int96 liquidityActive,
            int96 liquidityInactive
        )
    {
        // check that the ticks are inside the max FR bound range for a pool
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

        // apply to the liquidityDelta the position pnl so far
        params.liquidityDelta += position.pnl(feeGrowthInside);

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

            if (
                slot1.tick > params.tickLower && slot1.tick < params.tickUpper
            ) {
                // if the current tick is inside the passed range
                uint128 liquidityBeforeX24 = slot1.liquidityPerTickX24; // SLOAD for gas optimization
                slot1.liquidityPerTickX24 = LiquidityMath
                    .addDelta(liquidityBeforeX24, liquidityDeltaPerTickX24)
                    .u128();
            }
        }
        // update the position with the new liquidityDelta and/or the new feeGrowthInsideLast
        position.update(params.liquidityDelta, feeGrowthInside);

        emit Burn(
            params.owner,
            params.tickLower,
            params.tickUpper,
            params.liquidityDelta
        );
    }
}
