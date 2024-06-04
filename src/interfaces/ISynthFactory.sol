// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

import './IOracleView.sol';

/// @title The interface for the S&F Factory
interface ISynthFactory {
    /// @notice Emitted when a synth is created
    /// @param oracle The oracle used to determine the price of the share token
    /// @param synth The address of the short pool
    /// @param long Whether the pool is a long pool
    event SynthCreated(
        address indexed oracle,
        address indexed synth,
        bool long
    );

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
}
