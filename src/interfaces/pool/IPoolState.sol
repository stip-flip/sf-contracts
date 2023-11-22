// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

/// @title Pool state that can change
/// @notice These methods compose the pool's state, and can change with any frequency including multiple times
/// per transaction
interface IPoolState {
    struct Slot0 {
        // the current FR
        int80 fr;
        // the pnl for all LPs, accumulated since pool creation, per unit of liquidity WAD
        // for int8, this give us a ratio of 1 million / unit of liquidity
        int80 pnl;
        // total liquidies are the liquidities needed to secure the trader trades
        uint96 totalLiquidities;
    }

    struct Slot1 {
        // the amount of liquidity per tick, WAD * 2^24
        uint128 liquidityPerTickX24;
        // the current tick (do we really need to store it if we know the fr)
        int24 tick;
        // the left most initialized tick
        int24 leftMostInitializedTick;
        // the right most initialized tick
        int24 rightMostInitializedTick;
    }

    struct Slot2 {
        // trader liquidities are the liquidities currently used by the traders
        uint96 traderLiquidities;
        // the last time the pool was rebalanced, either by a swap, a mint, or an oracle update
        uint64 lastUpdate;
        // the last price the pool has been updated to, this has a 6 decimals precision
        uint64 lastPrice;
        // whether the pool is locked
        bool unlocked;
    }

    function collateral() external view returns (address);

    /// @notice The 0th storage slot in the pool stores many values, and is exposed as a single method to save gas
    /// when accessed externally.
    /// @return fr the current fr of the pool
    /// pnl the pnl for all LPs, accumulated since pool creation, per unit of liquidity WAD
    /// totalLiquidities The liquidities being secured by the traders in the pool.
    function slot0()
        external
        view
        returns (int80 fr, int80 pnl, uint96 totalLiquidities);

    /// @notice The 1st storage slot in the pool stores many values, and is exposed as a single method to save gas
    /// when accessed externally.
    /// @return liquidityPerTickX24 the amount of liquidity per tick, WAD * 2^24
    /// tick the current tick (do we really need to store it if we know the fr)
    /// leftMostInitializedTick the left most initialized tick
    /// rightMostInitializedTick the right most initialized tick
    function slot1()
        external
        view
        returns (
            uint128 liquidityPerTickX24,
            int24 tick,
            int24 leftMostInitializedTick,
            int24 rightMostInitializedTick
        );

    /// @notice The 2nd storage slot in the pool stores many values, and is exposed as a single method to save gas
    /// when accessed externally.
    /// @return traderLiquidities the liquidities being used by the traders in the pool
    /// lastUpdate the last time the pool was rebalanced, either by a swap, a mint, or an oracle update
    /// lastPrice the last price the pool has been updated to, this has a 6 decimals precision
    /// unlocked whether the pool is locked
    function slot2()
        external
        view
        returns (
            uint96 traderLiquidities,
            uint64 lastUpdate,
            uint64 lastPrice,
            bool unlocked
        );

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
            int128 netLiquidityPerTickX24,
            int80 feeGrowthInside,
            int80 feeGrowthOutside,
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
    ) external view returns (uint96 liquidity, int80 feeGrowthInsideLast);

    function getOracleBounty() external view returns (uint96);
}
