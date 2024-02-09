// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.6;

import '../src/PoolFactory.sol';
import '../src/Pool.sol';
import '../src/test/MockERC20.sol';
import '../src/chainlink/PriceConsumer.sol';

import '../src/interfaces/IOracle.sol';
import './lib/Strings.sol';
import 'forge-std/Script.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

contract PoolFactoryScript is Script {
    function run() public {
        string memory path = string(
            abi.encodePacked(
                './addresses/',
                Strings.toString(block.chainid),
                '/poolfactory'
            )
        );

        vm.startBroadcast();
        PoolFactory factory = new PoolFactory();

        vm.writeLine(path, 'POOL_FACTORY: ');
        vm.writeLine(path, addressToString(address(factory)));

        vm.stopBroadcast();
    }
}
