// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

import '@solmate/utils/FixedPointMathLib.sol';

import './SafeCast.sol';

import './TickMath.sol';

import 'forge-std/console.sol';

/// @title Math library for liquidity
library LiquidityMath {
    using SafeCast for int;
    using SafeCast for uint;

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
        int80 fr0,
        int80 fr1
    ) internal pure returns (uint80 delta) {
        unchecked {
            delta = fr0 < fr1 ? uint80(fr1 - fr0) : uint80(fr0 - fr1);
        }
    }

    function subFRDelta(int80 fr, uint80 delta) internal pure returns (int80) {
        if (fr < 0) {
            return -int80(delta + uint80(-fr));
        } else {
            return
                delta > uint80(fr)
                    ? -int80(delta - uint80(fr))
                    : int80(uint80(fr) - delta);
        }
    }

    function addFRDelta(int80 fr, uint80 delta) internal pure returns (int80) {
        if (fr < 0) {
            return
                delta > uint80(-fr)
                    ? int80(delta - uint80(-fr))
                    : -int80(uint80(-fr) - delta);
        } else {
            return int80(uint80(fr) + delta);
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

    /// @notice given an amount of shares, and the current total liquiditie and traderliquidites in the pool
    /// guess the amount of liquidity to move in the pool, we use the quadratic equation x = (-b ± √(b^2 - 4ac)) / (2a) once liquiditymoved lm
    /// is expressed as such lm^2 + (shares - TRL) * lm - shares * TTL = 0 from the originality shares = lm * ((TRL + lm) / (TTL + lm))
    /// @param shares the amount of shares to move
    /// @param totalLiquidities the total liquidities in the pool
    /// @param traderLiquidities the trader liquidities in the pool
    /// @return liquidityMoved the amount of liquidity to move
    // function liquidityToMove(
    //     uint shares,
    //     uint totalLiquidities,
    //     uint traderLiquidities
    // ) internal pure returns (uint liquidityMoved) {
    //     unchecked {
    //         // since a is one, we can simplify the quadratic equation in the code
    //         // int a = 1;
    //         int b = int(shares) - int(traderLiquidities);
    //         int c = -int(shares) * int(traderLiquidities);
    //         int delta = b * b - 4 * c;
    //         require(delta >= 0, 'LM');
    //         liquidityMoved = uint((-b + delta.sqrt()) / 2);
    //     }
    // }

    /// @notice given an amount of liquidity to move, and the current oracle price, get the amount of underlying token we can expect
    /// @param liquidityMoved the amount of liquidity to move
    /// @param lastPrice the last oracle price, 6 decimals precision
    function liquidityToBalance(
        uint96 liquidityMoved,
        uint lastPrice
    ) internal pure returns (uint balance) {
        unchecked {
            balance = FixedPointMathLib.mulDivUp(
                liquidityMoved,
                1e6,
                lastPrice
            );
        }
    }

    /// @notice given a balance amount, and the current oracle price, get the amount of liquidity to move
    /// @param balance the amount of balance to move
    /// @param lastPrice the last oracle price, 6 decimals precision
    function balanceToLiquidity(
        uint balance,
        uint lastPrice
    ) internal pure returns (uint96 liquidityMoved) {
        unchecked {
            liquidityMoved = uint96(
                FixedPointMathLib.mulDivUp(balance, lastPrice, 1e6)
            );
        }
    }

    /// @notice this function is used to compute the amount of liquidity to move in order to rebalance the pool after a price update
    function rebalance(
        uint96 totalLiquidities,
        uint64 lastPrice,
        uint64 newPrice,
        bool long
    ) internal view returns (int96 rebalanced) {
        if (long) {
            rebalanced = newPrice > lastPrice
                ? int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        newPrice - lastPrice,
                        lastPrice
                    )
                ).i96()
                : -int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        lastPrice - newPrice,
                        lastPrice
                    )
                ).i96();
        } else {
            rebalanced = newPrice > lastPrice
                ? -int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        newPrice - lastPrice,
                        lastPrice
                    )
                ).i96()
                : int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        lastPrice - newPrice,
                        lastPrice
                    )
                ).i96();
        }
    }

    // @note this is actually not used
    /// @notice Multiply an usigned range delta by a signed liquidityPerTickX24 and revert if it overflows or underflows
    function liquidityDeltaFromTick(
        uint24 tickRange,
        int128 liquidityPerTickX24
    ) internal pure returns (int128 liquidityDelta) {
        unchecked {
            liquidityDelta = liquidityPerTickX24 > 0
                ? int(
                    FixedPointMathLib.mulDivUp(
                        tickRange,
                        uint128(liquidityPerTickX24),
                        MAX_UINT24
                    )
                ).i128()
                : -int(
                    FixedPointMathLib.mulDivUp(
                        tickRange,
                        uint128(-liquidityPerTickX24),
                        MAX_UINT24
                    )
                ).i128();
        }
    }

    // @note this is actually not used
    /// @notice Multiply an usigned range delta by a signed liquidityPerTickX24 and revert if it overflows or underflows
    function liquidityDeltaFromTick(
        uint24 tickRange,
        uint128 liquidityPerTickX24
    ) internal pure returns (uint128 liquidityDelta) {
        unchecked {
            liquidityDelta = FixedPointMathLib
                .mulDivUp(tickRange, liquidityPerTickX24, MAX_UINT24)
                .u128();
        }
    }

    function liquidityDeltaFromFR(
        uint80 frRange,
        int128 liquidityPerTickX24
    ) internal pure returns (int96 liquidityDelta) {
        unchecked {
            liquidityDelta = liquidityPerTickX24 > 0
                ? int(
                    FixedPointMathLib.mulDivUp(
                        frRange,
                        uint128(liquidityPerTickX24),
                        MAX_UINT24 * TickMath.FR_PRECISION
                    )
                ).i96()
                : -int(
                    FixedPointMathLib.mulDivUp(
                        frRange,
                        uint128(-liquidityPerTickX24),
                        MAX_UINT24 * TickMath.FR_PRECISION
                    )
                ).i96();
        }
    }

    function liquidityDeltaFromFR(
        uint160 frRange,
        uint128 liquidityPerTickX24
    ) internal pure returns (uint96 liquidityDelta) {
        unchecked {
            liquidityDelta = FixedPointMathLib
                .mulDivUp(
                    frRange,
                    liquidityPerTickX24,
                    MAX_UINT24 * TickMath.FR_PRECISION
                )
                .u96();
        }
    }

    function liquidityPerTickX24FromTick(
        int liquidityDelta,
        uint24 tickRange
    ) internal pure returns (int128 liquidityPerTickX24) {
        unchecked {
            if (tickRange == 0) return 0;
            liquidityPerTickX24 = liquidityDelta > 0
                ? int(
                    FixedPointMathLib.mulDivDown(
                        uint(liquidityDelta),
                        MAX_UINT24,
                        tickRange
                    )
                ).i128()
                : -int(
                    FixedPointMathLib.mulDivDown(
                        uint(-liquidityDelta),
                        MAX_UINT24,
                        tickRange
                    )
                ).i128();
        }
    }

    function deltaFR(
        uint liquidity,
        uint liquidityPerTickX24
    ) internal pure returns (uint80 delta) {
        delta = uint80(
            FixedPointMathLib.mulDivUp(
                liquidity,
                MAX_UINT24 * TickMath.FR_PRECISION,
                liquidityPerTickX24
            )
        );
    }
}
