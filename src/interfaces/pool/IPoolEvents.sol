// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

/// @title Events emitted by a pool
/// @notice Contains all events emitted by the pool
interface IPoolEvents {
    /// @notice Emitted exactly once by a pool when #initialize is first called on the pool
    /// @dev Mint/Burn/Swap cannot be emitted by the pool before Initialize
    /// @param fr The initial sqrt price of the pool
    /// @param tick The initial tick of the pool, i.e. log base 1.0001 of the starting price of the pool
    event Initialize(int80 fr, int24 tick);

    /// @notice Emitted when a position's liquidity is asked to be removed
    /// @param owner The owner of the position for which the shares are burnt
    /// @param positionTick The upper tick of the position
    /// @param round The round at which the burn was asked
    /// @param claimer The address that is allowed to claim the burn at the next round
    /// @param sharesBurned The amount of shares to burn
    event Burn(
        address indexed owner,
        int24 indexed positionTick,
        uint64 indexed round,
        address claimer,
        uint128 sharesBurned
    );

    /// @notice Emitted when a position's liquidity is claimed
    /// @param owner The address that own the position
    /// @param positionTick The tick of the position
    /// @param round The round at which the burn was asked
    /// @param recipient The address that receives the dividends of the positions
    event ClaimedBurn(
        address indexed owner,
        int24 indexed positionTick,
        uint64 indexed round,
        address recipient
    );

    /// @notice Emitted when liquidity is asked to be minted for a position
    /// @param sender The address that minted the liquidity
    /// @param positionTick The tick of the position
    /// @param round The round at which the mint was asked
    /// @param claimer The address that is allowed to claim the mint at the next round
    /// @param amountSent The amount of liquidity minted
    event Mint(
        address indexed sender,
        int24 indexed positionTick,
        uint64 indexed round,
        address claimer,
        uint96 amountSent
    );

    /// @notice Emitted when a position's liquidity is claimed
    /// @param minter The address that minted the liquidity
    /// @param positionTick The tick of the position
    /// @param round The round at which the mint was asked
    /// @param recipient The address that will receives the position
    event ClaimedMint(
        address indexed minter,
        int24 indexed positionTick,
        uint64 indexed round,
        address recipient
    );

    /// @notice Emitted when fees are collected by the owner of a position
    /// @dev Collect events may be emitted with zero amount0 and amount1 when the caller chooses not to collect fees
    /// @param owner The owner of the position for which fees are collected
    /// @param positionTick The tick of the position
    /// @param recipient The address that receives the collected token fees
    /// @param amount The amount of token fees collected
    event Collect(
        address indexed owner,
        int24 indexed positionTick,
        address recipient,
        uint96 amount
    );

    /// @notice Emitted by the pool for any swaps between token0 and token1
    /// @param liquidityMoved The delta of the token0 balance of the pool
    /// @param tick The log base 1.0001 of price of the pool after the swap
    event Swap(uint96 liquidityMoved, int24 tick);

    event Entered(
        address indexed sender,
        uint64 indexed round,
        address indexed claimer,
        uint96 amountSent
    );

    event ClaimedEnter(
        address indexed sender,
        address indexed recipient,
        uint64 indexed round
    );

    event Exited(
        address indexed sender,
        address indexed recipient,
        uint64 indexed round,
        address claimer,
        uint128 sharesLocked
    );

    event ClaimedExit(
        address indexed sender,
        address indexed recipient,
        uint64 indexed round
    );

    /// @notice Emitted by the pool for any flashes of token0/token1
    /// @param sender The address that initiated the swap call, and that received the callback
    /// @param recipient The address that received the tokens from flash
    /// @param amount0 The amount of token0 that was flashed
    /// @param amount1 The amount of token1 that was flashed
    /// @param paid0 The amount of token0 paid for the flash, which can exceed the amount0 plus the fee
    /// @param paid1 The amount of token1 paid for the flash, which can exceed the amount1 plus the fee
    event Flash(
        address indexed sender,
        address indexed recipient,
        uint256 amount0,
        uint256 amount1,
        uint256 paid0,
        uint256 paid1
    );

    /// @notice Emitted by the pool for increases to the number of observations that can be stored
    /// @dev observationCardinalityNext is not the observation cardinality until an observation is written at the index
    /// just before a mint/swap/burn.
    /// @param observationCardinalityNextOld The previous value of the next observation cardinality
    /// @param observationCardinalityNextNew The updated value of the next observation cardinality
    event IncreaseObservationCardinalityNext(
        uint16 observationCardinalityNextOld,
        uint16 observationCardinalityNextNew
    );

    /// @notice Emitted when the protocol fee is changed by the pool
    /// @param feeProtocol0Old The previous value of the token0 protocol fee
    /// @param feeProtocol1Old The previous value of the token1 protocol fee
    /// @param feeProtocol0New The updated value of the token0 protocol fee
    /// @param feeProtocol1New The updated value of the token1 protocol fee
    event SetFeeProtocol(
        uint8 feeProtocol0Old,
        uint8 feeProtocol1Old,
        uint8 feeProtocol0New,
        uint8 feeProtocol1New
    );

    /// @notice Emitted when the collected protocol fees are withdrawn by the factory owner
    /// @param sender The address that collects the protocol fees
    /// @param recipient The address that receives the collected protocol fees
    /// @param amount0 The amount of token0 protocol fees that is withdrawn
    /// @param amount0 The amount of token1 protocol fees that is withdrawn
    event CollectProtocol(
        address indexed sender,
        address indexed recipient,
        uint128 amount0,
        uint128 amount1
    );
}
