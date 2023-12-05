pragma solidity ^0.8.6;

import 'forge-std/Script.sol';

import './lib/Strings.sol';
import '../src/oracles/Oracle.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

contract OracleScript is Script {
    function run() public {
        string memory path = string(
            abi.encodePacked(
                './addresses/',
                Strings.toString(block.chainid),
                '/oracle'
            )
        );

        vm.startBroadcast();

        // gold/ounce, silver/ounce, copper/metric-ton, aluminium/metric-ton, oil/barrel, coffee/pound, wheat/bushel, corn/bushel
        Oracle commodityOracle = new Oracle(
            [3, 6, 3, 3, 6, 6, 6, 6],
            30, // 0.3%
            24 hours, // 1 day frequency
            1 hours, // 1 hour round duration
            0.1 ether,
            'gold/ounce, silver/ounce, copper/metric-ton, alluminium/metric-ton, oil/barrel, coffee/pound, wheat/bushel, corn/bushel, daily frequency, data coming from data.nasdaq.com'
        );

        uint256 priceData = commodityOracle.setSlots(
            [
                uint256(2000 * 1e6),
                uint256(25 * 1e6),
                uint256(8277.35 * 1e6),
                uint256(2211.65 * 1e6),
                uint256(82.23 * 1e6),
                uint256(1.6793 * 1e6),
                uint256(6.5172 * 1e6),
                uint256(4.52 * 1e6)
            ]
        );

        // be the first staker
        commodityOracle.deposit{value: 0.1 ether}();

        commodityOracle.setPrices{gas: 1e6}(priceData, 1);

        vm.writeLine(path, 'COMMODITY_ORACLE: ');
        vm.writeLine(path, addressToString(address(commodityOracle)));
    }
}
