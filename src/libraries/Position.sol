// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.5.0 <=0.8.20;

import './FixedPoint128.sol';
import './LiquidityMath.sol';
import './Tick.sol';
import './TickBitmap.sol';

/// @title Position
/// @notice Positions represent an owner address' liquidity between a lower and upper tick boundary
/// @dev Positions store additional state for tracking fees owed to the position
library Position {
    using Tick for mapping(int24 => Tick.Info);
    using TickBitmap for mapping(int16 => uint);
    // info stored for each user's position
    struct Info {
        // the amount of liquidity owned by this position
        uint liquidity;
        // fee growth per unit of liquidity as of the last update to liquidity or fees owed
        // uint256 feeGrowthInside0LastX128;
        // uint256 feeGrowthInside1LastX128;
        int feeGrowthInsideLast;
        // the fees owed to the position owner
        int128 tokensOwed;
        // uint128 tokensOwed1;
    }

    /// @notice Returns the Info struct of a position, given an owner and position boundaries
    /// @param self The mapping containing all user positions
    /// @param owner The address of the position owner
    /// @param tickLower The lower tick boundary of the position
    /// @param tickUpper The upper tick boundary of the position
    /// @return position The position info struct of the given owners' position
    function get(
        mapping(bytes32 => Info) storage self,
        address owner,
        int24 tickLower,
        int24 tickUpper
    ) internal view returns (Position.Info storage position) {
        position = self[
            keccak256(abi.encodePacked(owner, tickLower, tickUpper))
        ];
    }

    /// @notice Credits accumulated fees to a user's position
    /// @param self The individual position to update
    /// @param liquidityDelta The change in pool liquidity as a result of the position update
    /// @param feeGrowthInside The all-time fee growth, per unit of liquidity, inside the position's tick boundaries
    function update(
        Info storage self,
        int liquidityDelta,
        int feeGrowthInside
    ) internal {
        Info memory _self = self;

        uint liquidityNext;
        if (liquidityDelta == 0) {
            require(_self.liquidity > 0, 'NP'); // disallow pokes for 0 liquidity positions
            liquidityNext = _self.liquidity;
        } else {
            liquidityNext = LiquidityMath.addDelta(
                _self.liquidity,
                liquidityDelta
            );
        }

        // calculate accumulated fees
        int128 tokensOwed = int128(feeGrowthInside - _self.feeGrowthInsideLast);

        // update the position
        if (liquidityDelta != 0) self.liquidity = liquidityNext;
        if (_self.liquidity > 0) {
            self.feeGrowthInsideLast =
                (feeGrowthInside * int(liquidityNext)) /
                int(_self.liquidity);
            // } else {
            //     self.feeGrowthInsideLast = feeGrowthInside;
        }
        if (tokensOwed > 0) {
            self.tokensOwed += tokensOwed;
        }
    }
}
