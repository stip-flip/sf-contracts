pragma solidity ^0.8.6;

import '../src/PoolFactory.sol';
import '../src/test/MockERC20.sol';
import '../src/test/MockOracle.sol';

import 'forge-std/Test.sol';

contract PoolFactoryTest is Test {
    PoolFactory public factory;
    MockERC20 mockERC20 = new MockERC20('TST');
    MockOracle mockOracle = new MockOracle();
    Pool public short;
    Pool public long;

    function fillMarket(address short_, address long_) public {
        if (MockERC20(mockERC20).balanceOf(vm.addr(1)) < 2_000_000 ether) {
            MockERC20(mockERC20).mintFor(2_000_000 ether);
        }
        MockERC20(mockERC20).approve(short_, type(uint).max);
        MockERC20(mockERC20).approve(long_, type(uint).max);
        // fill the market
        Pool(short_).mint(vm.addr(1), -1200, 1200, 500_000 ether);
        Pool(long_).mint(vm.addr(1), -1200, 1200, 500_000 ether);
    }

    function setUp() public {
        factory = new PoolFactory();

        mockOracle.setPrice(1 ether);

        (address short_, address long_) = factory.createMarket(
            address(mockERC20),
            mockOracle
        );

        short = Pool(short_);
        long = Pool(long_);

        for (uint i = 1; i < 10; i++) {
            vm.startPrank(vm.addr(i));
            mockERC20.approve(address(short), type(uint).max);
            mockERC20.approve(address(long), type(uint).max);
            mockERC20.mintFor(1_000_000 ether);
            vm.stopPrank();
        }
        fillMarket(address(short), address(long));
    }

    struct Slot0 {
        int160 fr;
        int24 tick;
        uint8 feeProtocol;
        bool unlocked;
    }

    function getSlot0(Pool pool) public returns (Slot0 memory) {
        (int160 fr, int24 tick, uint8 feeProtocol, bool unlocked) = pool
            .slot0();
        return Slot0(fr, tick, feeProtocol, unlocked);
    }

    function testNegativeFundingRate() public {
        vm.startPrank(vm.addr(2));
        // enter the long pool with a 4X leverage, make sure the funding rate remains negative
        long.enter(20_000 ether, 80_000 ether, type(int160).max, vm.addr(2));
        assertEq(
            long.totalLiquidities(),
            (80_000 ether * (1e4 - 500)) / 1e4,
            'total liquidities'
        );
        assertEq(long.totalLiquidities(), long.traderLiquidities(), 'ttl=trl');
        assertEq(
            long.sharesValue(long.balanceOf(vm.addr(2))),
            (80_000 ether * (1e4 - 500)) / 1e4,
            'shares value'
        );
        assertEq(
            long.balanceOf(vm.addr(2)),
            (80_000 ether * (1e4 - 500)) / 1e4,
            'balance'
        );
        assertLt(getSlot0(long).fr, 0, 'funding rate');

        // go forward in time to accumulate one day worth of funding rate
        vm.warp(block.timestamp + 1 days);

        // exit the long pool
        long.exit(long.balanceOf(vm.addr(2)), vm.addr(2));

        assertEq(long.totalLiquidities(), 0, 'total liquidities');
        assertEq(long.traderLiquidities(), 0, 'trader liquidities');
        vm.stopPrank();
    }

    function testSuccessiveDepositAndEnter() public {
        vm.startPrank(vm.addr(2));
        // the current tick and fr should be at -1201
        assertEq(getSlot0(long).tick, -1201, 'tick');
        assertEq(getSlot0(long).fr, -1200 * 1e9, 'funding rate');
        // make another deposit in the -500 / 500 tick range
        long.mint(vm.addr(2), -500, 500, 20_000 ether);
        vm.stopPrank();

        vm.startPrank(vm.addr(3));
        uint amountDeposited = 250_000 ether;
        // enter the pool so that we get in the -500 / 500 tick range
        long.enter(50_000 ether, amountDeposited, type(int160).max, vm.addr(3));
        assertApproxEqRel(
            long.totalLiquidities(),
            (amountDeposited * (1e4 - 500)) / 1e4,
            1,
            'total liquidities'
        );
        assertApproxEqRel(
            long.totalLiquidities(),
            long.traderLiquidities(),
            1,
            'ttl=trl'
        );
        assertApproxEqRel(
            long.sharesValue(long.balanceOf(vm.addr(3))),
            (amountDeposited * (1e4 - 500)) / 1e4,
            1,
            'shares value'
        );
        assertApproxEqRel(
            long.balanceOf(vm.addr(3)),
            (amountDeposited * (1e4 - 500)) / 1e4,
            1,
            'balance'
        );
        vm.stopPrank();
    }

    function testMintThenBurnAndCollectOnly() public {
        vm.startPrank(vm.addr(2));
        console.log('balance', mockERC20.balanceOf(address(long)));
        long.enter(20_000 ether, 80_000 ether, type(int160).max, vm.addr(2));
        console.log('balance', mockERC20.balanceOf(address(long)));
        // swap fees should have accumulated in the long pool
        assertEq(
            long.getPositionPnL(-1200, 1200, vm.addr(1)),
            (80_000 ether * 500) / 1e4,
            'pnl'
        );
        uint traderBalanceBeforeExit = long.balanceOf(vm.addr(2));
        long.exit(long.balanceOf(vm.addr(2)), vm.addr(2));
        console.log('balance', mockERC20.balanceOf(address(long)));
        vm.stopPrank();
        // swap fees should have accumulated again
        assertEq(
            uint(long.getPositionPnL(-1200, 1200, vm.addr(1))),
            ((80_000 ether * 500) / 1e4) +
                ((traderBalanceBeforeExit * 500) / 1e4),
            'pnl2'
        );

        vm.startPrank(vm.addr(1));

        uint balanceBeforeCollect = mockERC20.balanceOf(vm.addr(1));

        // burn the position
        long.burn(vm.addr(1), -1200, 1200, 500_000 ether);

        (uint liquidity, , int128 tokensOwed) = long.positions(
            keccak256(abi.encodePacked(vm.addr(1), int24(-1200), int24(1200)))
        );
        uint enterAndExitFees = ((80_000 ether * 500) / 1e4) +
            ((traderBalanceBeforeExit * 500) / 1e4);
        assertEq(liquidity, 0, 'liquidity');
        uint expectedTokensOwed = 500_000 ether +
            ((80_000 ether * 500) / 1e4) +
            ((traderBalanceBeforeExit * 500) / 1e4);
        console.log('expectedTokensOwed', expectedTokensOwed);
        assertEq(getSlot0(long).fr, -1200 * 1e9, 'funding rate');
        assertEq(getSlot0(long).tick, -1201, 'tick');
        assertEq(uint128(tokensOwed), expectedTokensOwed, 'tokensOwed');
        long.collect(vm.addr(1), -1200, 1200, uint128(expectedTokensOwed));

        assertEq(
            mockERC20.balanceOf(vm.addr(1)),
            balanceBeforeCollect + expectedTokensOwed,
            'balance'
        );
    }

    function testMintThenBurnAndCollectWithPriceChanges() public {
        vm.startPrank(vm.addr(2));
        console.log('balance', mockERC20.balanceOf(address(long)));
        // set the price to 1 ether on the oracle
        mockOracle.setPrice(1 ether);
        console.log('trader balance', mockERC20.balanceOf(vm.addr(2)));

        long.enter(20_000 ether, 80_000 ether, type(int160).max, vm.addr(2));
        console.log('balance', mockERC20.balanceOf(address(long)));
        console.log('trader balance', mockERC20.balanceOf(vm.addr(2)));
        console.log('shares', long.balanceOf(vm.addr(2)));
        console.log('sv', long.sharesValue(long.balanceOf(vm.addr(2))));
        // swap fees should have accumulated in the long pool
        assertEq(
            long.getPositionPnL(-1200, 1200, vm.addr(1)),
            (80_000 ether * 500) / 1e4,
            'position pnl'
        );
        uint traderBalanceBeforeExit = long.balanceOf(vm.addr(2));
        uint traderSharesValueBeforeExit = long.sharesValue(
            long.balanceOf(vm.addr(2))
        );
        uint traderSharesValueBeforeExitWithPriceChange = (traderSharesValueBeforeExit *
                (1e4 - 1000)) / 1e4;
        console.log(
            'traderSharesValueBeforeExitWithPriceChange',
            traderSharesValueBeforeExitWithPriceChange
        );
        uint positionPnlAfterExit = (((80_000 ether * 500) / 1e4) +
            ((traderSharesValueBeforeExitWithPriceChange * 500) / 1e4) + // swap fees
            ((traderSharesValueBeforeExit * 1000) / 1e4));
        // have a 10% decrease in price
        mockOracle.setPrice(0.9 ether);

        long.exit(long.balanceOf(vm.addr(2)), vm.addr(2));
        console.log('balance', mockERC20.balanceOf(address(long)));
        assertEq(
            mockERC20.balanceOf(vm.addr(2)),
            (1e6 * 1e18) - positionPnlAfterExit, // 10% decrease in price
            'trader balance after exit'
        );
        console.log('positionPnlAfterExit', positionPnlAfterExit);
        console.log('trader balance', mockERC20.balanceOf(vm.addr(2)));
        console.log('traderSharesValueBeforeExit', traderSharesValueBeforeExit);

        vm.stopPrank();
        // swap fees and trader pnl should have accumulated
        assertEq(
            uint(long.getPositionPnL(-1200, 1200, vm.addr(1))),
            positionPnlAfterExit, // 10% decrease in price
            'position pnl2'
        );

        vm.startPrank(vm.addr(1));

        uint balanceBeforeCollect = mockERC20.balanceOf(vm.addr(1));

        // burn the position
        long.burn(vm.addr(1), -1200, 1200, 500_000 ether);

        (uint liquidity, , int128 tokensOwed) = long.positions(
            keccak256(abi.encodePacked(vm.addr(1), int24(-1200), int24(1200)))
        );
        uint enterAndExitFees = ((80_000 ether * 500) / 1e4) +
            ((traderBalanceBeforeExit * 500) / 1e4);
        assertEq(liquidity, 0, 'liquidity');
        uint expectedTokensOwed = 500_000 ether + positionPnlAfterExit; // 10% decrease in price;

        assertEq(getSlot0(long).fr, -1200 * 1e9, 'funding rate');
        assertEq(getSlot0(long).tick, -1201, 'tick');
        assertEq(uint128(tokensOwed), expectedTokensOwed, 'tokensOwed');
        console.log(mockERC20.balanceOf(address(long)), expectedTokensOwed);
        long.collect(vm.addr(1), -1200, 1200, uint128(expectedTokensOwed));

        assertEq(
            mockERC20.balanceOf(vm.addr(1)),
            balanceBeforeCollect + expectedTokensOwed,
            'balance'
        );
    }

    function testExitInMultipleSteps() public {
        vm.startPrank(vm.addr(2));
        // enter the long pool with a 4X leverage, make sure the funding rate remains negative
        long.enter(20_000 ether, 80_000 ether, type(int160).max, vm.addr(2));

        long.exit(74_000 ether, vm.addr(2));

        long.exit(2_000 ether, vm.addr(2));

        vm.stopPrank();
    }
}
