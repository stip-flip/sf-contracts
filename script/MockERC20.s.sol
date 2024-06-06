pragma solidity ^0.8.6;

import '../test/mock/MockERC20.sol';
import './lib/Strings.sol';

import 'forge-std/Script.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

contract MockERC20Script is Script {
    function run() public {
        string memory path = string(
            abi.encodePacked(
                './addresses/',
                Strings.toString(block.chainid),
                '/mockERC20'
            )
        );

        vm.startBroadcast();
        MockERC20 mockERC20 = new MockERC20('USDC');

        vm.writeLine(path, 'MOCKERC20: ');
        vm.writeLine(path, addressToString(address(mockERC20)));
        vm.stopBroadcast();
    }
}
