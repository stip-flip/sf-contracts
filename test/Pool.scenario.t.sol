pragma solidity ^0.8.6;

import './base/Base.sol';

contract PoolFactoryTest is Base {
    // total amount minted in the pool for testing
    uint96 public constant minted = 100 ether;

    // total amount to enter with
    uint96 public constant entered = 20 ether;
    // total amount to actually be exposed to
    uint96 public constant exposed = 80 ether;

    function fillMarket(address minter) public {
        // fill the market
        mintAndClaim(minted, -1200, minter);
    }

    function setUp() public {
        mockOracle.setPrice(1e6);
        pool.initialize(
            500,
            address(mockOracle),
            1,
            'TST',
            'Testing',
            true,
            IOracleView.Leverage.NONE
        );

        for (uint i = 1; i < 10; i++) {
            vm.deal(vm.addr(i), 1000 ether);
        }
        fillMarket(vm.addr(1));
    }

    function testEntryPriceDecreaseOtherEntry() public {
        enterAndClaim(entered, vm.addr(2));
        console.log('hey', vm.addr(2).balance);

        assertEq(
            getSlot0().totalLiquidities,
            (entered * (1e4 - 500)) / 1e4,
            'total liquidities'
        );
        console.log(
            '1',
            pool.sharesValueWithRebalance(pool.balanceOf(vm.addr(2))),
            pool.balanceOf(vm.addr(2))
        );
        // set the price to half it's value
        mockOracle.setPrice(0.5 * 1e6);

        // pool.rebalance();

        console.log(
            '2',
            pool.sharesValueWithRebalance(pool.balanceOf(vm.addr(2))),
            pool.balanceOf(vm.addr(2))
        );

        // have someone else enter the pool
        // vm.stopPrank();

        // vm.prank(vm.addr(3));
        enterAndClaim(entered, vm.addr(3));
        console.log(
            'aadr3',
            pool.balanceOf(vm.addr(3)),
            pool.sharesValueWithRebalance(pool.balanceOf(vm.addr(3)))
        );
        vm.prank(vm.addr(2));
        console.log(
            'addr2',
            pool.balanceOf(vm.addr(2)),
            pool.sharesValueWithRebalance(pool.balanceOf(vm.addr(2)))
        );
    }

    function testNegativeFundingRate() public {
        // vm.startPrank(vm.addr(2));
        enterAndClaim(entered, vm.addr(2));
        assertEq(
            getSlot0().totalLiquidities,
            (entered * (1e4 - 500)) / 1e4,
            'total liquidities'
        );
        assertEq(
            getSlot0().totalLiquidities,
            getSlot2().totalShares,
            'ttl=trl'
        );
        assertEq(
            pool.sharesValueWithRebalance(pool.balanceOf(vm.addr(2))),
            (entered * (1e4 - 500)) / 1e4,
            'shares value'
        );
        assertEq(
            pool.balanceOf(vm.addr(2)),
            (entered * (1e4 - 500)) / 1e4,
            'balance'
        );
        // assertLt(getSlot0().fr, 0, 'funding rate');

        // go forward in time to accumulate one day worth of funding rate
        vm.warp(block.timestamp + 1 days);

        // exit the pool pool
        exitAndClaim(pool.balanceOf(vm.addr(2)), vm.addr(2));

        assertEq(getSlot0().totalLiquidities, 0, 'total liquidities');
        assertEq(getSlot2().totalShares, 0, 'trader liquidities');
        // vm.stopPrank();
    }

    function testSuccessiveDepositAndEnter() public {
        // the current tick and fr should be at -1200
        assertEq(getSlot1().tick, -1200, 'tick');
        // assertEq(
        //     getSlot0().fr,
        //     -1200 * TickMath.IFR_PRECISION,
        //     'funding rate'
        // );
        // make another deposit in the -500 tick
        mintAndClaim(20 ether, -500, vm.addr(2));

        uint96 amountToEnter = 80 ether;

        // enter the pool so that we get in the -500 tick
        enterAndClaim(amountToEnter, vm.addr(3));
        assertEq(
            getSlot0().totalLiquidities,
            (amountToEnter * (1e4 - 500)) / 1e4,
            'total liquidities'
        );
        assertEq(
            getSlot0().totalLiquidities,
            getSlot2().totalShares,
            'ttl=trl'
        );
        assertEq(
            pool.sharesValueWithRebalance(pool.balanceOf(vm.addr(3))),
            (amountToEnter * (1e4 - 500)) / 1e4,
            'shares value'
        );
        assertEq(
            pool.balanceOf(vm.addr(3)),
            (amountToEnter * (1e4 - 500)) / 1e4,
            'balance'
        );
    }

    function testMintThenBurnOnly() public {
        console.log('balance', address(pool).balance);

        enterAndClaim(exposed, vm.addr(2));
        console.log('balance', address(pool).balance);
        // swap fees should have accumulated in the pool pool
        assertEq(
            pool.positionPnL(-1200, vm.addr(1)),
            int96((exposed * 500) / 1e4),
            'pnl'
        );
        uint traderBalanceBeforeExit = pool.balanceOf(vm.addr(2));

        exitAndClaim(pool.balanceOf(vm.addr(2)), vm.addr(2));

        console.log('balance', address(pool).balance);
        // vm.stopPrank();
        // swap fees should have accumulated again
        assertApproxEqAbs(
            uint(pool.positionPnL(-1200, vm.addr(1))),
            ((exposed * 500) / 1e4) + ((traderBalanceBeforeExit * 500) / 1e4),
            1,
            'pnl2'
        );

        // vm.startPrank(vm.addr(1));

        uint balanceBeforeCollect = vm.addr(1).balance;

        // burn the position
        burnAndClaim(0, -1200, vm.addr(1));

        uint128 shares = pool.position(int24(-1200), vm.addr(1)).shares;
        uint enterAndExitFees = ((exposed * 500) / 1e4) +
            ((traderBalanceBeforeExit * 500) / 1e4);
        assertEq(shares, 0, 'shares');
        uint expectedTokensOwed = minted +
            ((exposed * 500) / 1e4) +
            ((traderBalanceBeforeExit * 500) / 1e4);
        console.log('expectedTokensOwed', expectedTokensOwed);

        assertEq(getSlot1().tick, -1200, 'tick');
        assertApproxEqAbs(
            vm.addr(1).balance,
            balanceBeforeCollect + expectedTokensOwed,
            1,
            'balance'
        );
    }

    function testMintThenBurnWithPriceChanges() public {
        // set the price to 1 ether on the oracle
        mockOracle.setPrice(1e6);
        console.log('trader balance', vm.addr(2).balance);
        assertEq(vm.addr(2).balance, 1000 ether, 'trader balance');

        enterAndClaim(exposed, vm.addr(2));

        assertEq(vm.addr(2).balance, 920 ether, 'trader balance');
        // swap fees should have accumulated in the pool pool
        assertEq(
            pool.positionPnL(-1200, vm.addr(1)),
            int96((exposed * 500) / 1e4),
            'position pnl'
        );
        uint svBeforeAccFR = pool.sharesValueWithRebalance(
            pool.shares(vm.addr(2))
        );

        vm.warp(block.timestamp + 365 days);

        uint svBeforePriceMove = pool.sharesValueWithRebalance(
            pool.shares(vm.addr(2))
        );
        // have a 10% decrease in price
        mockOracle.setPrice(0.9 * 1e6);
        // move up in time so that the rebalance rebalance the pool

        uint svBeforeExit = pool.sharesValueWithRebalance(
            pool.shares(vm.addr(2))
        );

        uint positionPnlAfterExit = ((exposed * 500) / 1e4) + // entry swap fees
            ((svBeforeExit * 500) / 1e4) + //exit swap fees
            ((svBeforePriceMove * 10_00) / 1e4) - // price moves
            ((svBeforeAccFR * 12_00) / 1e4); // accumulated negative funding rate

        console.log('positionPnlAfterExit', positionPnlAfterExit);
        console.log(((exposed * 500) / 1e4) + ((svBeforeExit * 500) / 1e4));
        Exit.PreviewResult memory r = pool.previewExit(
            -int(pool.balanceOf(vm.addr(2))) // by passing it as negative, we swap the derivative
        );
        // console.log('liquidityMoved', liquidityMoved);
        console.log('feeAmount', r.feeAmount);
        console.log('frAfter', uint80(-r.frAfter));
        // console.log('pnl_', uint(-pnl_));
        exitAndClaim(pool.balanceOf(vm.addr(2)), vm.addr(2));
        assertEq(
            vm.addr(2).balance,
            (1000 ether) - positionPnlAfterExit,
            'trader balance after exit'
        );
        console.log('positionPnlAfterExit', positionPnlAfterExit);
        console.log('trader balance', vm.addr(2).balance);

        // swap fees and trader pnl should have accumulated
        assertApproxEqAbs(
            uint(pool.positionPnL(-1200, vm.addr(1))),
            positionPnlAfterExit,
            1,
            'position pnl2'
        );

        uint balanceBeforeCollect = vm.addr(1).balance;

        // burn the position
        burnAndClaim(0, -1200, vm.addr(1));

        uint128 positionShares = pool.position(int24(-1200), vm.addr(1)).shares;
        uint enterAndExitFees = ((exposed * 500) / 1e4) +
            ((svBeforeExit * 500) / 1e4);
        assertEq(positionShares, 0, 'positionshares == 0');
        uint expectedTokensOwed = minted + positionPnlAfterExit; // 10% decrease in price;

        assertEq(getSlot1().tick, -1200, 'tick');

        burnAndClaim(0, -1200, vm.addr(1));

        assertApproxEqAbs(
            vm.addr(1).balance,
            balanceBeforeCollect + expectedTokensOwed,
            1,
            'addr(1) balance'
        );
    }

    function testFeeGrowth() public {
        // 1. open a position to the left of the current liquidity deposit
        mintAndClaim(10 ether, -2200, vm.addr(3));
        assertEq(getSlot1().tick, -2200, 'tick');

        // enter the pool pool with a 4X leverage, make sure the funding rate remains negative
        // pool.enter{value: exposed}(type(int80).max, vm.addr(2));
        enterAndClaim(exposed, vm.addr(2));
        assertEq(
            getSlot0().totalLiquidities,
            (exposed * (1e4 - 500)) / 1e4,
            'total liquidities'
        );
        console.log('ok');
        console.logInt(pool.positionPnL(-2200, vm.addr(3)));
        console.logInt(pool.positionPnL(-1200, vm.addr(1)));

        uint swapFees = ((exposed * 500) / 1e4);
        // swap fees should have accumulated accross that position
        assertEq(
            uint(pool.positionPnL(-2200, vm.addr(3))),
            (swapFees * 10 ether) / (exposed - 2 * swapFees),
            'position pnl vm(3)'
        );

        // since we swapped through all liquidities of addr 3, the fee growth should have extended to vm(1) position
        assertApproxEqAbs(
            uint(pool.positionPnL(-1200, vm.addr(1))),
            swapFees - ((swapFees * 10 ether) / (exposed - 2 * swapFees)),
            1,
            'position pnl vm(1)'
        );
        assertEq(
            getSlot0().totalLiquidities,
            getSlot2().totalShares,
            'ttl=trl'
        );
        assertEq(
            pool.sharesValueWithRebalance(pool.balanceOf(vm.addr(2))),
            (exposed * (1e4 - 500)) / 1e4,
            'shares value'
        );
        assertEq(
            pool.balanceOf(vm.addr(2)),
            (exposed * (1e4 - 500)) / 1e4,
            'balance'
        );
        // make sure the FR is still negative
        // assertLt(getSlot0().fr, 0, 'funding rate');

        // go forward in time to accumulate one day worth of funding rate
        vm.warp(block.timestamp + 1 days);

        // exit the pool
        exitAndClaim(pool.balanceOf(vm.addr(2)), vm.addr(2));

        assertEq(getSlot0().totalLiquidities, 0, 'total liquidities');
        assertEq(getSlot2().totalShares, 0, 'trader liquidities');

        // deposit another position
        mintAndClaim(10 ether, 0, vm.addr(1));
        console.log(
            'shares ratio at entry',
            pool.position(0, vm.addr(1)).sharesRatio
        );

        assertEq(
            uint(pool.positionPnL(0, vm.addr(1))),
            0,
            'just minted position pnl'
        );
    }

    function testExitInMultipleSteps() public {
        enterAndClaim(exposed, vm.addr(2));

        exitAndClaim(74 ether, vm.addr(2));

        exitAndClaim(2 ether, vm.addr(2));

        assertEq(getSlot0().totalLiquidities, 0, 'total liquidities');
        assertEq(getSlot2().totalShares, 0, 'trader shares');
    }

    function testEntryExitAndAnotherEntryExitLater() public {
        uint balanceBeforeEnter1 = vm.addr(2).balance;
        console.log('balance before enter 1:', balanceBeforeEnter1);

        enterAndClaim(exposed, vm.addr(2));

        console.log('before exit 1: ', pool.balanceOf(vm.addr(2)));

        console.log(
            'position pnl 1: ',
            uint(pool.positionPnL(-1200, vm.addr(1)))
        );

        mockOracle.setPrice(0.99 * 1e6);

        exitAndClaim(pool.balanceOf(vm.addr(2)), vm.addr(2));

        assertEq(getSlot0().totalLiquidities, 0, 'total liquidities 0');
        assertEq(getSlot2().totalShares, 0, 'trader liquidities 0');

        console.log('after exit 1: ', pool.balanceOf(vm.addr(2)));
        // go forward in time to accumulate 10 days worth of funding rate, should be 0 since no liquidities are in there
        vm.warp(block.timestamp + 10 days);

        uint balanceBeforeEnter2 = vm.addr(2).balance;
        console.log('balance before enter 2:', balanceBeforeEnter2);

        assertApproxEqAbs(
            pool.positionPnL(-1200, vm.addr(1)),
            int(balanceBeforeEnter1) - int(balanceBeforeEnter2),
            1,
            'pnl 1'
        );

        enterAndClaim(exposed, vm.addr(2));

        console.log('before exit 2: ', pool.balanceOf(vm.addr(2)));

        console.log('total liquidities: ', getSlot0().totalLiquidities);
        console.log('trader liquidities: ', getSlot2().totalShares);

        mockOracle.setPrice(1 * 1e6);

        exitAndClaim(pool.balanceOf(vm.addr(2)), vm.addr(2));

        assertEq(getSlot0().totalLiquidities, 0, 'total liquidities 1');
        assertEq(getSlot2().totalShares, 0, 'trader liquidities 1');

        console.log('after exit 2: ', pool.balanceOf(vm.addr(2)));
        // go forward in time to accumulate 10 days worth of funding rate, should be 0 since no liquidities are in there
        vm.warp(block.timestamp + 10 days);

        uint balanceBeforeEnter3 = vm.addr(2).balance;
        console.log('balance before enter 3:', balanceBeforeEnter3);

        assertApproxEqAbs(
            pool.positionPnL(-1200, vm.addr(1)),
            int(balanceBeforeEnter1) - int(balanceBeforeEnter3),
            2,
            'pnl 2'
        );

        enterAndClaim(exposed, vm.addr(2));

        console.log('before exit 3: ', pool.balanceOf(vm.addr(2)));

        vm.warp(block.timestamp + 1 days);

        exitAndClaim(pool.balanceOf(vm.addr(2)), vm.addr(2));

        assertEq(getSlot0().totalLiquidities, 0, 'total liquidities');
        assertEq(getSlot2().totalShares, 0, 'trader liquidities');
    }
}
