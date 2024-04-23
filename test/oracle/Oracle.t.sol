pragma solidity ^0.8.6;

import '../../src/oracles/Oracle.sol';
import '../../src/interfaces/IOracleView.sol';
import '../../script/lib/Date.sol';

import 'forge-std/Test.sol';

contract OracleTest is Test {
    Oracle public oracle;
    uint8[] public drops;

    uint24 offset;

    function setUp() public {
        console.log('setup');
        uint goerliFork = vm.createFork(vm.envString('RPC_MORDOR'));
        vm.selectFork(goerliFork);

        uint8 weekDay = uint8(Date.getWeekday(block.timestamp));

        // if the price is expected at a particular time, pass an offset
        uint8 hour = uint8(Date.getHour(block.timestamp));

        console.log(hour);

        uint24 secondsSinceLastHour = uint24(block.timestamp % 3600);

        // the round should start at 21:00 UTC, offset the initializing by the appropriate time
        // since the round 0 last 24 hour, make sure round 1 start at 21:00 UTC
        offset = ((21 + (24 - hour)) % 24) * 3600;

        console.log('offset', offset / 3600);

        offset -= secondsSinceLastHour;

        drops.push((3 + (7 - weekDay)) % 7);
        drops.push((6 + (7 - weekDay)) % 7);
        drops.push((7 + (7 - weekDay)) % 7);

        oracle = new Oracle(
            [3, 6, 6, 6, 6, 6, 6, 6],
            [9, 16, 12, 10, 9, 9, 10, 12],
            drops,
            7,
            offset,
            24 hours, // 1 day frequency
            1 hours, // 1 hour round duration
            0.1 ether,
            'DGS1MO, DGS6MO, DGS1, DGS2, DGS5, DGS10, DGS20, DGS30, daily frequency, data coming from fred.stlouisfed.org/'
        );

        console.log(drops[0], drops[1], drops[2]);

        oracle.deposit{value: 0.1 ether}();
    }

    function testSetSlots() public {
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

        vm.expectRevert(abi.encodePacked('OBC'));
        oracle.setPrices(priceData, 1);

        vm.warp(block.timestamp + offset);
        oracle.setPrices(priceData, 1);

        vm.warp(block.timestamp + offset + 1 hours);
        vm.expectRevert(abi.encodePacked('OBC'));
        oracle.setPrices(priceData, 1);
    }

    function testGetPrice() public {
        vm.warp(block.timestamp + 24 hours);
        oracle.lastPrice(0);
    }

    function testCryptoOracle() public {
        Oracle cryptoOracle = new Oracle(
            [3, 3, 3, 8, 4, 4, 4, 8],
            [3, 3, 3, 8, 4, 4, 4, 8],
            drops,
            0,
            0,
            10 minutes, // 10 min frequency
            1 minutes, // 1 min round duration
            0.1 ether,
            'ethereum-classic, bitcoin, ethereum, dogecoin, monero, solana, binancecoin, cardano, price comming from coingecko.com/, price expressed in ETC, except for ETC'
        );

        cryptoOracle.deposit{value: 0.1 ether}();

        uint64 round = cryptoOracle.getCurrentRound();

        console.log('round', block.timestamp, round);

        vm.warp(block.timestamp + 1 minutes);

        console.log('round', block.timestamp, cryptoOracle.getCurrentRound());

        vm.warp(block.timestamp + 1 seconds);

        console.log('round', block.timestamp, cryptoOracle.getCurrentRound());

        vm.warp(block.timestamp + 9 minutes);

        console.log('round', block.timestamp, cryptoOracle.getCurrentRound());

        vm.warp(block.timestamp + 30 seconds);

        console.log('round', block.timestamp, cryptoOracle.getCurrentRound());
    }

    function testFlip() public {
        uint256 priceData = oracle.setSlots(
            [
                uint256(28390),
                uint256(34138310),
                uint256(103424),
                uint256(582238),
                uint256(37955),
                uint256(51524),
                uint256(168761),
                uint256(1718631)
            ]
        );
        vm.warp(block.timestamp + offset);
        oracle.setPrices(priceData, 1);

        // move after the round duration
        vm.warp(block.timestamp + 1 hours);

        uint64 p = oracle.lastPrice(1, false, IOracleView.Leverage.NONE);

        assertGt(p, 0, 'flip price != 0');

        console.log('price', p);

        p = oracle.lastPrice(1, false, IOracleView.Leverage.SQUARED);

        assertGt(p, 0, 'flip^2 price != 0');

        console.log('price', p);

        p = oracle.lastPrice(1, false, IOracleView.Leverage.CUBED);

        assertGt(p, 0, 'flip^3 price != 0');

        console.log('price', p);
    }
}
