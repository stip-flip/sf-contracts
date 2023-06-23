// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

import '@solmate/utils/FixedPointMathLib.sol';
import './TickMath.sol';

/// @title Math library for liquidity
library LiquidityMath {
    using TickMath for uint;
    using TickMath for int;
    int public constant IMAX_UINT24 = 2 ** 24 + 2;
    uint public constant MAX_UINT24 = 2 ** 24 + 2;

    function x24(int x) internal pure returns (int) {
        return x * IMAX_UINT24;
    }

    function x24(uint x) internal pure returns (uint) {
        return x * MAX_UINT24;
    }

    function uint24toInt(uint24 x) internal pure returns (int converted) {
        unchecked {
            converted = x < 2 ** 23
                ? int24(x)
                : int(int24(x - 2 ** 23)) + 2 ** 23;
            return converted;
        }
    }

    function uint160toInt(uint160 x) internal pure returns (int converted) {
        unchecked {
            converted = x < 2 ** 159
                ? int160(x)
                : int(int160(x - 2 ** 159)) + 2 ** 159;
            return converted;
        }
    }

    function tickDelta(
        int24 tick0,
        int24 tick1
    ) internal pure returns (uint24 delta) {
        unchecked {
            delta = tick0 < tick1
                ? uint24(tick1 - tick0)
                : uint24(tick0 - tick1);
        }
    }

    function frDelta(
        int160 fr0,
        int160 fr1
    ) internal pure returns (uint160 delta) {
        unchecked {
            delta = fr0 < fr1 ? uint160(fr1 - fr0) : uint160(fr0 - fr1);
        }
    }

    /// @notice Add a signed liquidity delta to liquidity and revert if it overflows or underflows
    /// @param x The liquidity before change
    /// @param y The delta by which liquidity should be changed
    /// @return z The liquidity delta
    function addDelta(uint x, int y) internal pure returns (uint z) {
        if (y < 0) {
            require((z = x - uint(-y)) < x, 'LS');
        } else {
            require((z = x + uint(y)) >= x, 'LA');
        }
    }

    // @note this is actually not used
    /// @notice Multiply an usigned range delta by a signed liquidityPerTickX24 and revert if it overflows or underflows
    function liquidityDeltaFromTick(
        uint24 tickRange,
        int liquidityPerTickX24
    ) internal pure returns (int liquidityDelta) {
        unchecked {
            liquidityDelta = liquidityPerTickX24 > 0
                ? int(
                    FixedPointMathLib.mulDivUp(
                        tickRange,
                        uint(liquidityPerTickX24),
                        MAX_UINT24
                    )
                )
                : -int(
                    FixedPointMathLib.mulDivUp(
                        tickRange,
                        uint(-liquidityPerTickX24),
                        MAX_UINT24
                    )
                );
        }
    }

    // @note this is actually not used
    /// @notice Multiply an usigned range delta by a signed liquidityPerTickX24 and revert if it overflows or underflows
    function liquidityDeltaFromTick(
        uint24 tickRange,
        uint liquidityPerTickX24
    ) internal pure returns (uint liquidityDelta) {
        unchecked {
            liquidityDelta = FixedPointMathLib.mulDivUp(
                tickRange,
                liquidityPerTickX24,
                MAX_UINT24
            );
        }
    }

    function liquidityDeltaFromFR(
        uint160 frRange,
        int liquidityPerTickX24
    ) internal pure returns (int liquidityDelta) {
        unchecked {
            liquidityDelta = liquidityPerTickX24 > 0
                ? int(
                    FixedPointMathLib.mulDivUp(
                        frRange,
                        uint(liquidityPerTickX24),
                        MAX_UINT24 * TickMath.FR_PRECISION
                    )
                )
                : -int(
                    FixedPointMathLib.mulDivUp(
                        frRange,
                        uint(-liquidityPerTickX24),
                        MAX_UINT24 * TickMath.FR_PRECISION
                    )
                );
        }
    }

    function liquidityDeltaFromFR(
        uint160 frRange,
        uint liquidityPerTickX24
    ) internal pure returns (uint liquidityDelta) {
        unchecked {
            liquidityDelta = FixedPointMathLib.mulDivUp(
                frRange,
                liquidityPerTickX24,
                MAX_UINT24 * TickMath.FR_PRECISION
            );
        }
    }

    function liquidityPerTickX24FromTick(
        int liquidityDelta,
        uint24 tickRange
    ) internal pure returns (int liquidityPerTickX24) {
        unchecked {
            if (tickRange == 0) return 0;
            liquidityPerTickX24 = liquidityDelta > 0
                ? int(
                    FixedPointMathLib.mulDivDown(
                        uint(liquidityDelta),
                        MAX_UINT24,
                        tickRange
                    )
                )
                : -int(
                    FixedPointMathLib.mulDivDown(
                        uint(-liquidityDelta),
                        MAX_UINT24,
                        tickRange
                    )
                );
        }
    }

    function deltaFR(
        uint liquidity,
        uint liquidityPerTickX24
    ) internal pure returns (int160 delta) {
        // delta = int160(
        //     uint160((liquidity.toFR() * MAX_UINT24) / liquidityPerTickX24)
        // );
        delta = int160(
            uint160(
                FixedPointMathLib.mulDivUp(
                    liquidity,
                    MAX_UINT24 * TickMath.FR_PRECISION,
                    liquidityPerTickX24
                )
            )
        );
    }
}
