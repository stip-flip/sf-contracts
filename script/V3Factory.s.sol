pragma solidity >=0.8.6;

import '@uniswap/v3-core/contracts/UniswapV3Factory.sol';

import './lib/Strings.sol';
import 'forge-std/Script.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

contract FactoryScript is Script {
    function run() public {
        string memory path = string(
            abi.encodePacked(
                './addresses/',
                Strings.toString(block.chainid),
                '/v3factory'
            )
        );

        vm.startBroadcast();

        UniswapV3Factory factory = new UniswapV3Factory();

        vm.writeLine(path, 'V3_FACTORY: ');
        vm.writeLine(path, addressToString(address(factory)));

        vm.stopBroadcast();
    }
}
