// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.8.6;

import './ERC1967.sol';

import './interfaces/ISynthFactory.sol';
import './interfaces/IImplementor.sol';

import './interfaces/IOracleView.sol';

import './Synth.sol';

/// @title Canonical Uniswap V3 factory
/// @notice Deploys Uniswap V3 pools and manages ownership and control over pool protocol fees
contract SynthFactory is ISynthFactory, IImplementor {
    address public override synthImplementation;

    mapping(bytes32 => address) public synths;

    constructor() {
        synthImplementation = address(new Synth());
    }

    function createSynth(
        IOracleView oracle,
        uint8 oracleSlot,
        string memory name,
        string memory description,
        uint24 swapFees,
        bool long,
        IOracleView.Leverage leverage
    ) external override returns (address synth) {
        bytes32 key = keccak256(
            abi.encodePacked(
                address(oracle),
                oracleSlot,
                swapFees,
                long,
                leverage
            )
        );

        require(synths[key] == address(0), 'Synth already exists');

        string memory exponent = '';
        if (leverage == IOracleView.Leverage.SQUARED) exponent = '\u00B2';
        if (leverage == IOracleView.Leverage.CUBED) exponent = '\u00B3';

        name = string(abi.encodePacked(name, exponent));

        string memory symbol = long
            ? string(abi.encodePacked('S-', name))
            : string(abi.encodePacked('F-', name));

        name = long
            ? string(abi.encodePacked('Stip-', name))
            : string(abi.encodePacked('Flip-', name));

        synth = address(
            new ERC1967(
                synthImplementation,
                abi.encodeWithSignature(
                    'initialize(uint24,address,uint8,string,string,string,bool,uint8)',
                    swapFees,
                    address(oracle),
                    oracleSlot,
                    name,
                    symbol,
                    description,
                    long,
                    leverage
                )
            )
        );

        synths[key] = synth;
        emit SynthCreated(address(oracle), synth, long);
    }
}
