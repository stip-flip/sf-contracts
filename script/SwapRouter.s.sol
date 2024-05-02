pragma solidity >=0.8.6;

import '@uniswap/v3-periphery/contracts/SwapRouter.sol';
import '@uniswap/v3-periphery/contracts/lens/QuoterV2.sol';

import './lib/Strings.sol';

import 'forge-std/Script.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

address constant FACTORY = 0x2624E907BcC04f93C8f29d7C7149a8700Ceb8cDC;
address constant WETC9 = 0x1953cab0E5bFa6D4a9BaD6E05fD46C1CC6527a5a;

contract RouterScript is Script {
    function run() public {
        string memory path = string(
            abi.encodePacked(
                './addresses/',
                Strings.toString(block.chainid),
                '/router'
            )
        );

        vm.startBroadcast();

        SwapRouter router = new SwapRouter(FACTORY, WETC9);
        QuoterV2 quoter = new QuoterV2(FACTORY, WETC9);

        vm.writeLine(path, 'ROUTER: ');
        vm.writeLine(path, addressToString(address(router)));
        vm.writeLine(path, 'QUOTER: ');
        vm.writeLine(path, addressToString(address(quoter)));

        vm.stopBroadcast();
    }
}
