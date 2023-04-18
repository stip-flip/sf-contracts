// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

/// @title Pool state that can change
/// @notice These methods compose the pool's state, and can change with any frequency including multiple times
/// per transaction
interface IPoolState {
    /// @notice The 0th storage slot in the pool stores many values, and is exposed as a single method to save gas
    /// when accessed externally.
    /// @return fr The current price of the pool as a sqrt(token1/token0) Q64.96 value
    /// tick The current tick of the pool, i.e. according to the last tick transition that was run.
    /// feeProtocol The protocol fee for both tokens of the pool.
    /// unlocked Whether the pool is currently locked to reentrancy
    function slot0()
        external
        view
        returns (int160 fr, int24 tick, uint8 feeProtocol, bool unlocked);

    /// @notice The fee growth collected per unit of liquidity active for the entire life of the pool
    /// @dev This value can overflow the int256
    function pnl() external view returns (int256);

    /// @notice The amounts of token0 and token1 that are owed to the protocol
    /// @dev Protocol fees will never exceed uint128 max in either token
    // function protocolFees()
    //     external
    //     view
    //     returns (uint128 token0, uint128 token1);

    /// @notice The currently in range liquidity per tick available to the pool
    /// @dev This value has no relationship to the total liquidity across all ticks, multiplied by uint24 max for precision
    function liquidityPerTickX24() external view returns (uint);

    /// @notice Look up information about a specific tick in the pool
    /// @param tick The tick to look up
    /// @return netLiquidityPerTickX24 how much liquidity changes when the pool price crosses the tick,
    /// feeGrowthInside the fee growth inside that tick
    /// feeGrowthOutside the fee growth outside that tick
    /// initialized Set to true if the tick is initialized, i.e. liquidityGross is greater than 0, otherwise equal to false.
    /// Outside values can only be used if the tick is initialized, i.e. if liquidityGross is greater than 0.
    /// In addition, these values are only relative and must be used only in comparison to previous snapshots for
    /// a specific position.
    function ticks(
        int24 tick
    )
        external
        view
        returns (
            // uint liquidityGross,
            int netLiquidityPerTickX24,
            int feeGrowthInside,
            int feeGrowthOutside,
            bool initialized
        );

    /// @notice Returns 256 packed tick initialized boolean values. See TickBitmap for more information
    function tickBitmap(int16 wordPosition) external view returns (uint256);

    /// @notice Returns the information about a position by the position's key
    /// @param key The position's key is a hash of a preimage composed by the owner, tickLower and tickUpper
    /// @return liquidity The amount of liquidity in the position,
    /// feeGrowthInsideLast The fee growth inside the position as of the last mint/burn,
    /// tokensOwed the computed amount of token owed to the position as of the last mint/burn
    function positions(
        bytes32 key
    )
        external
        view
        returns (uint liquidity, int256 feeGrowthInsideLast, int128 tokensOwed);
}
