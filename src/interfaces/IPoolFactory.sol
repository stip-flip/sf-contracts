// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

import './IOracleView.sol';

/// @title The interface for the Uniswap V3 Factory
/// @notice The Uniswap V3 Factory facilitates creation of Uniswap V3 pools and control over the protocol fees
interface IPoolFactory {
    /// @notice Emitted when the owner of the factory is changed
    /// @param oldOwner The owner before the owner was changed
    /// @param newOwner The owner after the owner was changed
    event OwnerChanged(address indexed oldOwner, address indexed newOwner);

    /// @notice Emitted when a pool is created
    /// @param oracle The oracle used to determine the price of the share token
    /// @param pool The address of the short pool
    /// @param long Whether the pool is a long pool
    event PoolCreated(address indexed oracle, address indexed pool, bool long);

    /// @notice Emitted when a new fee amount is enabled for pool creation via the factory
    /// @param fee The enabled fee, denominated in hundredths of a bip
    /// @param tickSpacing The minimum number of ticks between initialized ticks for pools created with the given fee
    event FeeAmountEnabled(uint24 indexed fee, int24 indexed tickSpacing);

    /// @notice Returns the current owner of the factory
    /// @dev Can be changed by the current owner via setOwner
    /// @return The address of the factory owner
    function owner() external view returns (address);

    /// @notice Returns the pool address for a given pair of tokens and a fee, or address 0 if it does not exist
    /// @dev tokenA and tokenB may be passed in either token0/token1 or token1/token0 order
    /// @param tokenA The contract address of either token0 or token1
    /// @param tokenB The contract address of the other token
    /// @param fee The fee collected upon every swap in the pool, denominated in hundredths of a bip
    /// @return pool The pool address
    // function getPool(
    //     address tokenA,
    //     address tokenB,
    //     uint24 fee
    // ) external view returns (address pool);

    /// @notice Creates a pool for the given two tokens and fee
    /// @param oracle The oracle used in the pool
    /// @param oracleSlot The oracle slot used in the pool
    /// @param name The name of the pool
    /// @param swapFees The fee collected upon every swap in the pool, denominated in bip
    /// @param long Whether the pool is a long pool
    /// @return pool The address of the newly created pool
    function createSynth(
        IOracleView oracle,
        uint8 oracleSlot,
        string memory name,
        string memory description,
        uint24 swapFees,
        bool long,
        IOracleView.Leverage leverage
    ) external returns (address pool);

    /// @notice Updates the owner of the factory
    /// @dev Must be called by the current owner
    /// @param _owner The new owner of the factory
    function setOwner(address _owner) external;
}
