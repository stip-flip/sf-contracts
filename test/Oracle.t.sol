pragma solidity ^0.8.6;

import '../src/oracles/Oracle.sol';

import 'forge-std/Test.sol';

contract OracleTest is Test {
    Oracle public oracle;

    function setUp() public {
        console.log('setup');
        vm.warp(block.timestamp + 24 hours);
        oracle = new Oracle(
            [3, 6, 3, 3, 6, 6, 6, 6],
            30, // 0.3%
            24 hours, // 1 day frequency
            1 hours, // 1 hour round duration
            0.1 ether,
            'gold/ounce, silver/ounce, copper/metric-ton, alluminium/metric-ton, oil/barrel, coffee/pound, wheat/bushel, corn/bushel, daily frequency, data coming from data.nasdaq.com'
        );

        oracle.deposit{value: 0.1 ether}();
    }

    function testSetSlots() public {
        // slots[0] = (2000 * 1e6);
        // slots[1] = (25 * 1e6);
        // slots[2] = (8277.35 * 1e6);
        // slots[3] = (2211.65 * 1e6);
        // slots[4] = (82.23 * 1e6);
        // slots[5] = (1.6793 * 1e6);
        // slots[6] = (6.5172 * 1e6);
        // slots[7] = (4.52 * 1e6);
        console.log('slot', address(oracle));
        uint256 priceData = oracle.setSlots(
            [
                uint256(2000 * 1e3),
                uint256(25 * 1e6),
                uint256(8277.35 * 1e3),
                uint256(2211.65 * 1e3),
                uint256(82.23 * 1e6),
                uint256(1.6793 * 1e6),
                uint256(6.5172 * 1e6),
                uint256(4.52 * 1e6)
            ]
        );

        uint[8] memory slots_ = oracle.getSlots(priceData);

        assertEq(slots_[0], 2000 * 1e3);
        assertEq(slots_[1], 25 * 1e6);
        assertEq(slots_[2], 8277.35 * 1e3);
        assertEq(slots_[3], 2211.65 * 1e3);
        assertEq(slots_[4], 82.23 * 1e6);
        assertEq(slots_[5], 1.6793 * 1e6);
        assertEq(slots_[6], 6.5172 * 1e6);
        assertEq(slots_[7], 4.52 * 1e6);
        // assertEq(timestamp, 1);
    }

    function testSetPrice() public {
        uint256 priceData = oracle.setSlots(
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

        oracle.setPrices(priceData, 1);

        // assertEq(price, 2000 * 1e6);
        // assertEq(timestamp, 1);
    }
}
