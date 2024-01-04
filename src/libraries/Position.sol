// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.5.0 <=0.8.20;

import './Constants.sol';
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
        // the average shares ratio accross all ticks for the liquidity deposited
        uint128 sharesRatio;
    }

    /// @notice Returns the Info struct of a position, given an owner and position boundaries
    /// @param self The mapping containing all user positions
    /// @param owner The address of the position owner
    /// @param positionTick The tick at which this position becomes active
    /// @return position The position info struct of the given owners' position
    function get(
        mapping(bytes32 => Info) storage self,
        address owner,
        int24 positionTick
    ) internal view returns (Position.Info storage position) {
        position = self[keccak256(abi.encodePacked(owner, positionTick))];
    }

    /// @notice Returns the Profit and Loss of a position
    function pnl(
        Info storage self,
        uint128 sharesRatio
    ) internal view returns (int96) {
        if (self.sharesRatio == sharesRatio) {
            return 0;
        }
        console.log('sharesRatio', sharesRatio);
        console.log('self.sharesRatio', self.sharesRatio);
        return
            int128(sharesRatio) - int128(self.sharesRatio) > 0
                ? int(
                    FixedPointMathLib.mulDivDown(
                        self.liquidity,
                        sharesRatio - self.sharesRatio,
                        RAY
                    )
                ).i96()
                : -int(
                    FixedPointMathLib.mulDivDown(
                        self.liquidity,
                        self.sharesRatio - sharesRatio,
                        RAY
                    )
                ).i96();
    }

    /// @notice Returns the total value of a position
    function value(
        Info storage self,
        uint128 sharesRatio
    ) internal view returns (uint) {
        // hom much shares the position has
        uint shares = FixedPointMathLib.mulDivDown(
            self.liquidity,
            RAY,
            self.sharesRatio
        );
        return uint(FixedPointMathLib.mulDivDown(shares, sharesRatio, RAY));
    }

    /// @notice Update a position with the given liquidity delta, important note, the pnl is already applied to the liquidity delta
    /// @param self The individual position to update
    /// @param liquidityDelta The change in pool liquidity as a result of the position update
    /// @param sharesRatio The average shares ratio accross all ticks for the liquidity deposited
    function update(
        Info storage self,
        int96 liquidityDelta,
        uint128 sharesRatio
    ) internal {
        Info memory _self = self;
        console.log('s.sr', self.sharesRatio);
        console.log('sr', sharesRatio);
        // recompute the average sharesRatio of the positions liquidity given the new influx of liquidity
        if (liquidityDelta > 0) {
            self.sharesRatio = uint128(
                ((uint(_self.liquidity) * uint(_self.sharesRatio)) +
                    (uint(uint96(liquidityDelta)) * uint(sharesRatio))) /
                    (uint(_self.liquidity) + uint(uint96(liquidityDelta)))
            );
        }

        console.log('self.sharesRatio', self.sharesRatio);

        self.liquidity = LiquidityMath
            .addDelta(_self.liquidity, liquidityDelta)
            .u96();
    }
}
