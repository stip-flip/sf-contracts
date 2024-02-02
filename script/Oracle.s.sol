pragma solidity ^0.8.6;

import 'forge-std/Script.sol';

import './lib/Strings.sol';
import './lib/Date.sol';
import '../src/oracles/Oracle.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

contract OracleScript is Script {
    uint8[] public drops;

    function run() public {
        string memory path = string(
            abi.encodePacked(
                './addresses/',
                Strings.toString(block.chainid),
                '/oracle'
            )
        );

        vm.startBroadcast();

        uint8 weekDay = uint8(Date.getWeekday(block.timestamp));

        // if the price is expected at a particular time, pass an offset
        uint8 hour = uint8(Date.getHour(block.timestamp));

        uint24 secondsSinceLastHour = uint24(block.timestamp % 3600);

        console.log(secondsSinceLastHour);
        // the round should start at 21:00 UTC, offset in hour
        uint24 offset = (24 - ((21 + (24 - hour)) % 24)) * 3600;

        offset -= secondsSinceLastHour;

        drops.push((3 + (7 - weekDay)) % 7);
        drops.push((6 + (7 - weekDay)) % 7);
        drops.push((7 + (7 - weekDay)) % 7);

        // gold/ounce, silver/ounce, copper/metric-ton, aluminium/metric-ton, oil/barrel, coffee/pound, wheat/bushel, corn/bushel
        Oracle treasuryOracle = new Oracle(
            [6, 6, 6, 6, 6, 6, 6, 6],
            drops,
            7,
            offset,
            24 hours, // 1 day frequency
            1 hours, // 1 hour round duration
            0.1 ether,
            'DGS1MO, DGS6MO, DGS1, DGS2, DGS5, DGS10, DGS20, DGS30, daily frequency, data coming from fred.stlouisfed.org/'
        );

        // uint256 priceData = commodityOracle.setSlots(
        //     [
        //         uint256(2000 * 1e6),
        //         uint256(25 * 1e6),
        //         uint256(8277.35 * 1e6),
        //         uint256(2211.65 * 1e6),
        //         uint256(82.23 * 1e6),
        //         uint256(1.6793 * 1e6),
        //         uint256(6.5172 * 1e6),
        //         uint256(4.52 * 1e6)
        //     ]
        // );

        // be the first staker
        treasuryOracle.deposit{value: 0.1 ether}();

        // commodityOracle.setPrices{gas: 1e6}(priceData, 1);

        vm.writeLine(path, 'TREASURY_ORACLE: ');
        vm.writeLine(path, addressToString(address(treasuryOracle)));
    }
}
