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

        // flip the ticks if not initialized yet
        if (!ticks[params.tickLower].initialized)
            tickBitmap.flipTick(params.tickLower, params.tickSpacing);
        if (!ticks[params.tickUpper].initialized)
            tickBitmap.flipTick(params.tickUpper, params.tickSpacing);

        // shares ratio inside the range per unit of liquidities and update each tick
        uint128 ratioInside = ticks.getSharesRatioInsideAndUpdate(
            tickBitmap,
            Tick.SharesRatioInsideAndUpdateParams({
                pnl: slot0.pnl,
                tick: slot1.tick,
                tickSpacing: params.tickSpacing,
                tickLower: params.tickLower,
                tickUpper: params.tickUpper,
                liquidity: uint96(params.liquidityDelta),
                mint: true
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
        // update the current liquidity delta per tick if the minting is in range
        if (slot1.tick > params.tickLower && slot1.tick < params.tickUpper) {
            uint128 ratioInRange = Tick.ratioInRange(
                ticks,
                tickBitmap,
                slot1.tick,
                params.tickSpacing
            );
            uint128 sharesBeforeX24 = slot1.sharesPerTickX24; // SLOAD for gas optimization
            slot1.sharesPerTickX24 = LiquidityMath
                .addDelta(
                    sharesBeforeX24,
                    int(
                        FixedPointMathLib.mulDivDown(
                            uint128(liquidityDeltaPerTickX24),
                            RAY,
                            ratioInRange
                        )
                    )
                )
                .u128();
        }

        console.logInt(slot1.tick);
        console.logInt(ticks[params.tickLower].netSharesPerTickX24);
        console.logInt(ticks[params.tickUpper].netSharesPerTickX24);
        console.log(slot1.sharesPerTickX24);

        // update the position with the new liquidityDelta and/or the new feeGrowthInsideLast
        position.update(params.liquidityDelta, ratioInside);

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
        /// @notice the amount of liquidity to add/remove, the pnl is already aggregated in the liquidityDelta
        int96 liquidityAndPnLDelta;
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
            int liquidityActiveX24,
            int liquidityInactiveX24
        )
    {
        position = positions.get(
            params.owner,
            params.tickLower,
            params.tickUpper
        );

        // update all the ticks inside the position
        uint128 ratioInRange = ticks.getSharesRatioInsideAndUpdate(
            tickBitmap,
            Tick.SharesRatioInsideAndUpdateParams({
                pnl: slot0.pnl,
                tick: slot1.tick,
                tickSpacing: params.tickSpacing,
                tickLower: params.tickLower,
                tickUpper: params.tickUpper,
                liquidity: uint96(-params.liquidityAndPnLDelta),
                mint: false
            })
        );

        //

        int128 liquidityDeltaPerTickX24;

        (
            liquidityActiveX24,
            liquidityInactiveX24,
            liquidityDeltaPerTickX24
        ) = TickMath.getAmounts(
            params.tickLower,
            params.tickUpper,
            params.liquidityAndPnLDelta,
            slot0.fr
        );

        // update the current liquidity delta per tick if the minting/burning is in range
        if (slot1.tick > params.tickLower && slot1.tick < params.tickUpper) {
            uint128 ratioInRange_ = Tick.ratioInRange(
                ticks,
                tickBitmap,
                slot1.tick,
                params.tickSpacing
            );
            uint128 sharesBeforeX24 = slot1.sharesPerTickX24; // SLOAD for gas optimization
            slot1.sharesPerTickX24 = LiquidityMath
                .addDelta(
                    sharesBeforeX24,
                    -int(
                        FixedPointMathLib.mulDivDown(
                            uint128(-liquidityDeltaPerTickX24),
                            RAY,
                            ratioInRange_
                        )
                    )
                )
                .u128();
            console.log(
                'sharesBeforeX24',
                sharesBeforeX24,
                'slot1.sharesPerTickX24',
                slot1.sharesPerTickX24
            );
        }

        // update the position with the new liquidityDelta
        position.liquidity = uint96(
            LiquidityMath.addDelta(
                position.liquidity,
                -int(
                    FixedPointMathLib.mulDivDown(
                        uint96(-params.liquidityAndPnLDelta),
                        RAY,
                        ratioInRange
                    )
                )
            )
        );

        emit Burn(
            params.owner,
            params.tickLower,
            params.tickUpper,
            params.liquidityAndPnLDelta
        );
    }
}
