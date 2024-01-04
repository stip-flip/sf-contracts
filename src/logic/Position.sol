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
    /// @param positionTick The tick of the position
    /// @param liquidityDelta The amount of liquidity minted
    event Mint(
        address sender,
        address indexed owner,
        int24 indexed positionTick,
        uint96 liquidityDelta
    );

    /// @notice Emitted when a position's liquidity is removed
    /// @dev Does not withdraw any fees earned by the liquidity position, which must be withdrawn via #collect
    /// @param owner The owner of the position for which liquidity is removed
    /// @param positionTick The lower tick of the position
    /// @param liquidityDelta The amount of liquidity that was removed
    event Burn(
        address indexed owner,
        int24 indexed positionTick,
        uint96 liquidityDelta
    );

    /// @dev Common checks for valid tick inputs.
    function checkTicks(int24 tickLower, int24 tickUpper) internal pure {
        require(tickLower < tickUpper, 'TLU');
        require(tickLower >= TickMath.MIN_TICK, 'TLM');
        require(tickUpper <= TickMath.MAX_TICK, 'TUM');
    }

    function checkTick(int24 tick) internal pure {
        require(tick >= TickMath.MIN_TICK, 'TLM');
        require(tick <= TickMath.MAX_TICK, 'TUM');
    }

    struct MintPositionParams {
        // the address that owns the position
        address owner;
        // the lower and upper tick of the position
        int24 positionTick;
        int24 tickSpacing;
        /// @notice the amount of liquidity to add/remove
        uint96 liquidityDelta;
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
        // check that the tick is inside the max FR bound range for a pool
        checkTick(params.positionTick);

        if (
            slot0.totalLiquidities == 0 &&
            slot1.leftMostInitializedTick > params.positionTick
        ) {
            slot1.tick = params.positionTick;
        }

        position = positions.get(params.owner, params.positionTick);

        // flip the ticks if not initialized yet
        if (!ticks[params.positionTick].initialized)
            tickBitmap.flipTick(params.positionTick, params.tickSpacing);

        // shares ratio inside
        uint128 ratioInside = ticks.update(
            tickBitmap,
            Tick.UpdateParams({
                pnl: slot0.pnl,
                positionTick: params.positionTick,
                currentTick: slot1.tick,
                tickSpacing: params.tickSpacing,
                rightMostInitializedTick: slot1.rightMostInitializedTick,
                liquidityDelta: params.liquidityDelta,
                mint: true
            })
        );

        (liquidityActive, liquidityInactive) = TickMath.getAmounts(
            params.positionTick,
            slot1.tick,
            int96(params.liquidityDelta), // @todo check this casting out
            slot1.tickRatio
        );
        console.log(ratioInside);
        // update the position with the new liquidityDelta and/or the new feeGrowthInsideLast
        position.update(int96(params.liquidityDelta), ratioInside);

        emit Mint(
            msg.sender,
            params.owner,
            params.positionTick,
            params.liquidityDelta
        );
    }

    struct BurnPositionParams {
        // the address that owns the position
        address owner;
        // the tick of the position
        int24 positionTick;
        int24 tickSpacing;
        /// @notice the amount of liquidity to add/remove, the pnl is already aggregated in the liquidityDelta
        uint96 liquidityAndPnLDelta;
    }

    function burnPosition(
        IPoolState.Slot0 storage slot0,
        IPoolState.Slot1 storage slot1,
        mapping(bytes32 => Position.Info) storage positions,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        BurnPositionParams memory params
    ) external returns (int96 liquidityActive, int96 liquidityInactive) {
        Position.Info storage position = positions.get(
            params.owner,
            params.positionTick
        );

        // update all the ticks inside the position
        uint128 ratioInRange = ticks.update(
            tickBitmap,
            Tick.UpdateParams({
                pnl: slot0.pnl,
                positionTick: params.positionTick,
                currentTick: slot1.tick,
                tickSpacing: params.tickSpacing,
                rightMostInitializedTick: slot1.rightMostInitializedTick,
                liquidityDelta: params.liquidityAndPnLDelta,
                mint: false
            })
        );

        (liquidityActive, liquidityInactive) = TickMath.getAmounts(
            params.positionTick,
            slot1.tick,
            -int96(params.liquidityAndPnLDelta),
            slot1.tickRatio
        );

        // update the position with the new liquidityDelta
        position.liquidity = uint96(
            LiquidityMath.addDelta(
                position.liquidity,
                -int(
                    FixedPointMathLib.mulDivDown(
                        params.liquidityAndPnLDelta,
                        position.liquidity,
                        position.value(ratioInRange)
                    )
                )
            )
        );

        emit Burn(
            params.owner,
            params.positionTick,
            params.liquidityAndPnLDelta
        );
    }
}
