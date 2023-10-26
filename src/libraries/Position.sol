// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.5.0 <=0.8.20;

import '../constants/Constants.sol';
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

    using SafeCast for uint;
    using SafeCast for int;

    // info stored for each user's position
    struct Info {
        // the amount of liquidity owned by this position
        uint96 liquidity;
        // fee growth per unit of liquidity as of the last update to liquidity or fees owed
        int80 feeGrowthInsideLast;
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

    /// @notice Returns the Profit and Loss of a position
    function pnl(
        Info storage self,
        int80 feeGrowthInside
    ) internal view returns (int96) {
        return
            feeGrowthInside - self.feeGrowthInsideLast > 0
                ? int(
                    FixedPointMathLib.mulDivDown(
                        uint80(feeGrowthInside - self.feeGrowthInsideLast),
                        self.liquidity,
                        WAD
                    )
                ).i96()
                : -int(
                    FixedPointMathLib.mulDivDown(
                        uint80(self.feeGrowthInsideLast - feeGrowthInside),
                        self.liquidity,
                        WAD
                    )
                ).i96();
    }

    /// @notice Returns the position's total value, taking into account the PnL on that position
    function value(
        Info storage self,
        int80 feeGrowthInside
    ) internal view returns (uint96) {
        int96 pnl_ = pnl(self, feeGrowthInside);
        return
            pnl_ > 0
                ? FixedPointMathLib
                    .mulDivDown(uint96(pnl_), self.liquidity, WAD)
                    .u96()
                : FixedPointMathLib
                    .mulDivDown(uint96(-pnl_), self.liquidity, WAD)
                    .u96();
    }

    /// @notice Update a position with the given liquidity delta, important note, the pnl is already applied to the liquidity delta
    /// @param self The individual position to update
    /// @param liquidityDelta The change in pool liquidity as a result of the position update
    /// @param feeGrowthInside The all-time fee growth, per unit of liquidity, inside the position's tick boundaries
    function update(
        Info storage self,
        int96 liquidityDelta,
        int80 feeGrowthInside
    ) internal {
        Info memory _self = self;

        uint96 liquidityNext;
        if (liquidityDelta == 0) {
            require(_self.liquidity > 0, 'NP'); // disallow pokes for 0 liquidity positions
            liquidityNext = _self.liquidity;
        } else {
            liquidityNext = LiquidityMath
                .addDelta(_self.liquidity, liquidityDelta)
                .u96();
        }

        int96 feeGrowth = feeGrowthInside - _self.feeGrowthInsideLast;

        // update the position
        if (liquidityDelta != 0) self.liquidity = liquidityNext;
        // mark a checkpoint in the fee growth inside the position's tick boundaries
        self.feeGrowthInsideLast = feeGrowthInside;
    }
}
