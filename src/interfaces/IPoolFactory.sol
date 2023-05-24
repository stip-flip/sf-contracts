// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

import './IOracle.sol';

/// @title The interface for the Uniswap V3 Factory
/// @notice The Uniswap V3 Factory facilitates creation of Uniswap V3 pools and control over the protocol fees
interface IPoolFactory {
    /// @notice Emitted when the owner of the factory is changed
    /// @param oldOwner The owner before the owner was changed
    /// @param newOwner The owner after the owner was changed
    event OwnerChanged(address indexed oldOwner, address indexed newOwner);

    /// @notice Emitted when a pool is created
    /// @param collateral The second token of the pool by address sort order
    /// @param oracle The oracle used to determine the price of the share token
    /// @param fee The fee collected upon every swap in the pool, denominated in hundredths of a bip
    /// @param short The address of the short pool
    /// @param long The address of the long pool
    event MarketCreated(
        address indexed collateral,
        address indexed oracle,
        uint24 indexed fee,
        address short,
        address long
    );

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
    /// @param collateral The collateral used in the pool
    /// @param oracle The oracle used in the pool
    /// @dev tokenA and tokenB may be passed in either order: token0/token1 or token1/token0. tickSpacing is retrieved
    /// from the fee. The call will revert if the pool already exists, the fee is invalid, or the token arguments
    /// are invalid.
    /// @return long The address of the newly created long pool
    /// short The address of the newly created short pool
    function createMarket(
        address collateral,
        IOracle oracle,
        string memory name
    ) external returns (address long, address short);

    /// @notice Updates the owner of the factory
    /// @dev Must be called by the current owner
    /// @param _owner The new owner of the factory
    function setOwner(address _owner) external;
}
