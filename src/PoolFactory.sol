// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.8.6;

import './ERC1967.sol';

import './libraries/Clones.sol';

import './interfaces/IPoolFactory.sol';
import './interfaces/IImplementor.sol';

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

    function createPool(
        address collateral,
        IOracle oracle,
        string memory name,
        bool long
    ) external override noDelegateCall returns (address pool) {
        require(collateral != address(0));

        bytes32 key = keccak256(
            abi.encodePacked(collateral, address(oracle), oracle.deviation())
        );

        require(pools[key] == address(0), 'Pool already exists');

        pool = address(
            new ERC1967(
                poolImplementation,
                abi.encodeWithSignature(
                    'initialize(uint24,address,address,string,bool)',
                    oracle.deviation(), // set the swap fee equal to the oracle deviation, to avoid oracle latencies attack on the network
                    collateral,
                    address(oracle),
                    name,
                    long
                )
            )
        );

        pools[key] = pool;
        // populate mapping in the reverse direction, deliberate choice to avoid the cost of comparing addresses
        emit PoolCreated(collateral, address(oracle), oracle.deviation(), pool);
    }

    /// @inheritdoc IPoolFactory
    function setOwner(address _owner) external override {
        require(msg.sender == owner);
        emit OwnerChanged(owner, _owner);
        owner = _owner;
    }
}
