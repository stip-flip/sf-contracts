// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.8.6;

import './ERC1967.sol';

import './libraries/Clones.sol';

import './interfaces/IPoolFactory.sol';
import './interfaces/IImplementor.sol';

import './interfaces/IOracleView.sol';

import './NoDelegateCall.sol';

import './Pool.sol';

/// @title Canonical Uniswap V3 factory
/// @notice Deploys Uniswap V3 pools and manages ownership and control over pool protocol fees
contract PoolFactory is IPoolFactory, IImplementor, NoDelegateCall {
    // using Clones for address;
    /// @inheritdoc IPoolFactory
    address public override owner;

    address public override poolImplementation;

    mapping(bytes32 => address) public pools;

    constructor() {
        owner = msg.sender;

        emit OwnerChanged(address(0), msg.sender);

        poolImplementation = address(new Pool());
    }

    // proxy functions meant to be removed for production
    /// @notice Proxy function, not secured and only meant for testing
    // @todo remove this function
    function setPoolImplementation(address _poolImplementation) external {
        poolImplementation = _poolImplementation;
    }

    function createSynth(
        IOracleView oracle,
        uint8 oracleSlot,
        string memory name,
        string memory description,
        uint24 swapFees,
        bool long,
        IOracleView.Leverage leverage
    ) external override noDelegateCall returns (address pool) {
        bytes32 key = keccak256(
            abi.encodePacked(
                address(oracle),
                oracleSlot,
                swapFees,
                long,
                leverage
            )
        );

        require(pools[key] == address(0), 'Pool already exists');

        string memory exponent = '';
        if (leverage == IOracleView.Leverage.SQUARED) exponent = '\u00B2';
        if (leverage == IOracleView.Leverage.CUBED) exponent = '\u00B3';

        name = string(abi.encodePacked(name, exponent));

        pool = address(
            new ERC1967(
                poolImplementation,
                abi.encodeWithSignature(
                    'initialize(uint24,address,uint8,string,string,bool,uint8)',
                    swapFees,
                    address(oracle),
                    oracleSlot,
                    name,
                    description,
                    long,
                    leverage
                )
            )
        );

        pools[key] = pool;
        emit PoolCreated(address(oracle), pool, long);
    }

    /// @inheritdoc IPoolFactory
    function setOwner(address _owner) external override {
        require(msg.sender == owner);
        emit OwnerChanged(owner, _owner);
        owner = _owner;
    }
}
