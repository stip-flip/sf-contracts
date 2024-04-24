// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

import './IOracleView.sol';

/// @title The interface for the Uniswap V3 Factory
/// @notice The Uniswap V3 Factory facilitates creation of Uniswap V3 pools and control over the protocol fees
interface ISynthFactory {
    /// @notice Emitted when the owner of the factory is changed
    /// @param oldOwner The owner before the owner was changed
    /// @param newOwner The owner after the owner was changed
    event OwnerChanged(address indexed oldOwner, address indexed newOwner);

    /// @notice Emitted when a pool is created
    /// @param oracle The oracle used to determine the price of the share token
    /// @param synth The address of the short pool
    /// @param long Whether the pool is a long pool
    event SynthCreated(
        address indexed oracle,
        address indexed synth,
        bool long
    );

    /// @notice Returns the current owner of the factory
    /// @dev Can be changed by the current owner via setOwner
    /// @return The address of the factory owner
    function owner() external view returns (address);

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
