// pragma solidity ^0.8.6;

// import '../src/PoolFactory.sol';
// import '../src/test/MockERC20.sol';
// import '../src/test/MockOracle.sol';

// import 'forge-std/Test.sol';

// contract PoolFactoryTest is Test {
//     PoolFactory public factory;
//     MockERC20 mockERC20 = new MockERC20('TST');
//     MockOracle mockOracle = new MockOracle();
//     Pool public long;
//     // total amount minted in the pool for testing
//     uint96 public constant minted = 100 ether;

//     // total amount to enter with
//     uint96 public constant entered = 20 ether;
//     // total amount to actually be exposed to
//     uint96 public constant exposed = 80 ether;

//     function fillMarket(address long_) public {
//         if (MockERC20(mockERC20).balanceOf(vm.addr(1)) < 2_000_000 ether) {
//             MockERC20(mockERC20).mintFor(2_000_000 ether);
//         }
//         // MockERC20(mockERC20).approve(short_, type(uint).max);
//         MockERC20(mockERC20).approve(long_, type(uint).max);
//         // fill the market
//         Pool(long_).mint{value: minted}(address(this), -1200);
//     }

//     function setUp() public {
//         factory = new PoolFactory();

//         mockOracle.setPrice(1e6);
//         mockOracle.setDecimals([6, 0, 0, 0, 0, 0, 0, 0]);

//         address long_ = factory.createPool(mockOracle, 1, 'TST', 50, true);

//         long = Pool(long_);
//         for (uint i = 1; i < 10; i++) {
//             vm.deal(vm.addr(i), 1000 ether);
//         }
//         fillMarket(address(long));
//     }

//     function getSlot0(Pool pool) public view returns (IPoolState.Slot0 memory) {
//         (uint128 pnl, uint96 totalLiquidities) = pool.slot0();
//         return IPoolState.Slot0(pnl, totalLiquidities);
//     }

//     function getSlot1(Pool pool) public view returns (IPoolState.Slot1 memory) {
//         (
//             uint128 liquidityPerTickX24,
//             int24 tick,
//             int24 leftMostInitializedTick,
//             int24 rightMostInitializedTick
//         ) = pool.slot1();
//         return
//             IPoolState.Slot1(
//                 liquidityPerTickX24,
//                 tick,
//                 leftMostInitializedTick,
//                 rightMostInitializedTick
//             );
//     }

//     function getSlot2(Pool pool) public view returns (IPoolState.Slot2 memory) {
//         (
//             uint128 totalShares,
//             uint64 lastUpdate,
//             uint64 lastPrice,
//             bool unlocked
//         ) = pool.slot2();
//         return IPoolState.Slot2(totalShares, lastUpdate, lastPrice, unlocked);
//     }

//     function getPosition(
//         Pool pool,
//         address owner,
//         int24 positionTick
//     ) public view returns (Position.Info memory) {
//         (uint128 shares, uint128 sharesRatio) = pool.positions(
//             keccak256(abi.encodePacked(owner, positionTick))
//         );

//         return Position.Info(shares, sharesRatio);
//     }

//     function testEntryPriceDecreaseOtherEntry() public {
//         vm.startPrank(vm.addr(2));
//         long.enter{value: entered}(604462000000000000000000, vm.addr(2));
//         console.log('hey', vm.addr(2).balance);

//         assertEq(
//             getSlot0(long).totalLiquidities,
//             (entered * (1e4 - 50)) / 1e4,
//             'total liquidities'
//         );
//         console.log(
//             '1',
//             long.sharesValueWithRebalance(long.balanceOf(vm.addr(2))),
//             long.balanceOf(vm.addr(2))
//         );
//         // set the price to half it's value
//         mockOracle.setPrice(0.5 * 1e6);

//         // long.rebalance();

//         console.log(
//             '2',
//             long.sharesValueWithRebalance(long.balanceOf(vm.addr(2))),
//             long.balanceOf(vm.addr(2))
//         );

//         // have someone else enter the pool
//         vm.stopPrank();

//         vm.prank(vm.addr(3));
//         long.enter{value: entered}(604462000000000000000000, vm.addr(3));
//         console.log(
//             'aadr3',
//             long.balanceOf(vm.addr(3)),
//             long.sharesValueWithRebalance(long.balanceOf(vm.addr(3)))
//         );
//         vm.prank(vm.addr(2));
//         console.log(
//             'addr2',
//             long.balanceOf(vm.addr(2)),
//             long.sharesValueWithRebalance(long.balanceOf(vm.addr(2)))
//         );
//     }

//     function testNegativeFundingRate() public {
//         vm.startPrank(vm.addr(2));
//         // enter the long pool with a 4X leverage, make sure the funding rate remains negative
//         long.enter{value: exposed}(type(int80).max, vm.addr(2));
//         assertEq(
//             getSlot0(long).totalLiquidities,
//             (entered * (1e4 - 500)) / 1e4,
//             'total liquidities'
//         );
//         assertEq(
//             getSlot0(long).totalLiquidities,
//             getSlot2(long).totalShares,
//             'ttl=trl'
//         );
//         assertEq(
//             long.sharesValueWithRebalance(long.balanceOf(vm.addr(2))),
//             (entered * (1e4 - 500)) / 1e4,
//             'shares value'
//         );
//         assertEq(
//             long.balanceOf(vm.addr(2)),
//             (entered * (1e4 - 500)) / 1e4,
//             'balance'
//         );
//         // assertLt(getSlot0(long).fr, 0, 'funding rate');

//         // go forward in time to accumulate one day worth of funding rate
//         vm.warp(block.timestamp + 1 days);

//         // exit the long pool
//         long.exit(long.balanceOf(vm.addr(2)), vm.addr(2));

//         assertEq(getSlot0(long).totalLiquidities, 0, 'total liquidities');
//         assertEq(getSlot2(long).totalShares, 0, 'trader liquidities');
//         vm.stopPrank();
//     }

//     function testSuccessiveDepositAndEnter() public {
//         vm.startPrank(vm.addr(2));
//         // the current tick and fr should be at -1201
//         assertEq(getSlot1(long).tick, -1201, 'tick');
//         // assertEq(
//         //     getSlot0(long).fr,
//         //     -1200 * TickMath.IFR_PRECISION,
//         //     'funding rate'
//         // );
//         // make another deposit in the -500 / 500 tick range
//         long.mint{value: 20 ether}(vm.addr(2), -500);
//         vm.stopPrank();

//         vm.startPrank(vm.addr(3));
//         uint96 collateral = 20 ether;
//         uint96 amountToEnter = 80 ether;
//         // enter the pool so that we get in the -500 / 500 tick range
//         long.enter{value: amountToEnter}(type(int80).max, vm.addr(3));
//         assertApproxEqRel(
//             getSlot0(long).totalLiquidities,
//             (amountToEnter * (1e4 - 500)) / 1e4,
//             1,
//             'total liquidities'
//         );
//         assertApproxEqRel(
//             getSlot0(long).totalLiquidities,
//             getSlot2(long).totalShares,
//             1,
//             'ttl=trl'
//         );
//         assertApproxEqRel(
//             long.sharesValueWithRebalance(long.balanceOf(vm.addr(3))),
//             (amountToEnter * (1e4 - 500)) / 1e4,
//             1,
//             'shares value'
//         );
//         assertApproxEqRel(
//             long.balanceOf(vm.addr(3)),
//             (amountToEnter * (1e4 - 500)) / 1e4,
//             1,
//             'balance'
//         );
//         vm.stopPrank();
//     }

//     function testMintThenBurnAndCollectOnly() public {
//         vm.startPrank(vm.addr(2));
//         console.log('balance', mockERC20.balanceOf(address(long)));
//         long.enter{value: exposed}(type(int80).max, vm.addr(2));
//         console.log('balance', mockERC20.balanceOf(address(long)));
//         // swap fees should have accumulated in the long pool
//         assertEq(
//             long.positionPnL(-1200, vm.addr(1)),
//             int96((exposed * 500) / 1e4),
//             'pnl'
//         );
//         uint traderBalanceBeforeExit = long.balanceOf(vm.addr(2));
//         long.exit(long.balanceOf(vm.addr(2)), vm.addr(2));
//         console.log('balance', mockERC20.balanceOf(address(long)));
//         vm.stopPrank();
//         // swap fees should have accumulated again
//         assertEq(
//             uint(long.positionPnL(-1200, vm.addr(1))),
//             ((exposed * 500) / 1e4) + ((traderBalanceBeforeExit * 500) / 1e4),
//             'pnl2'
//         );

//         vm.startPrank(vm.addr(1));

//         uint balanceBeforeCollect = mockERC20.balanceOf(vm.addr(1));

//         // burn the position
//         long.burn(-1200, minted, vm.addr(1));

//         (uint liquidity, ) = long.positions(
//             keccak256(abi.encodePacked(vm.addr(1), int24(-1200), int24(1200)))
//         );
//         uint enterAndExitFees = ((exposed * 500) / 1e4) +
//             ((traderBalanceBeforeExit * 500) / 1e4);
//         assertEq(liquidity, 0, 'liquidity');
//         // uint expectedTokensOwed = minted +
//         //     ((exposed * 500) / 1e4) +
//         //     ((traderBalanceBeforeExit * 500) / 1e4);
//         // console.log('expectedTokensOwed', expectedTokensOwed);
//         // assertEq(
//         //     getSlot0(long).fr,
//         //     -1200 * TickMath.IFR_PRECISION,
//         //     'funding rate'
//         // );
//         assertEq(getSlot1(long).tick, -1201, 'tick');
//         // assertEq(uint128(tokensOwed), expectedTokensOwed, 'tokensOwed');
//         // long.collect(vm.addr(1), -1200, 1200, uint128(expectedTokensOwed));

//         // assertEq(
//         //     mockERC20.balanceOf(vm.addr(1)),
//         //     balanceBeforeCollect + expectedTokensOwed,
//         //     'balance'
//         // );
//     }

//     function testMintThenBurnAndCollectWithPriceChanges() public {
//         vm.startPrank(vm.addr(2));
//         console.log('balance', mockERC20.balanceOf(address(long)));
//         // set the price to 1 ether on the oracle
//         mockOracle.setPrice(1 ether);
//         console.log('trader balance', mockERC20.balanceOf(vm.addr(2)));

//         long.enter{value: exposed}(type(int80).max, vm.addr(2));
//         console.log('balance', mockERC20.balanceOf(address(long)));
//         console.log('trader balance', mockERC20.balanceOf(vm.addr(2)));
//         console.log('shares', long.balanceOf(vm.addr(2)));
//         console.log(
//             'sv',
//             long.sharesValueWithRebalance(long.balanceOf(vm.addr(2)))
//         );
//         // swap fees should have accumulated in the long pool
//         assertEq(
//             long.positionPnL(-1200, vm.addr(1)),
//             int96((exposed * 500) / 1e4),
//             'position pnl'
//         );
//         uint traderBalanceBeforeExit = long.balanceOf(vm.addr(2));
//         uint tradersharesValueWithRebalanceBeforeExit = long
//             .sharesValueWithRebalance(long.balanceOf(vm.addr(2)));
//         uint tradersharesValueWithRebalanceBeforeExitWithPriceChange = (tradersharesValueWithRebalanceBeforeExit *
//                 (1e4 - 1000)) / 1e4;
//         console.log(
//             'tradersharesValueWithRebalanceBeforeExitWithPriceChange',
//             tradersharesValueWithRebalanceBeforeExitWithPriceChange
//         );
//         uint positionPnlAfterExit = (((exposed * 500) / 1e4) +
//             ((tradersharesValueWithRebalanceBeforeExitWithPriceChange * 500) /
//                 1e4) + // swap fees
//             ((tradersharesValueWithRebalanceBeforeExit * 1000) / 1e4)); // price moves
//         // have a 10% decrease in price
//         mockOracle.setPrice(0.9 ether);
//         Exit.PreviewResult memory r = long.previewExit(
//             -int(long.balanceOf(vm.addr(2))) // by passing it as negative, we swap the derivative
//         );
//         // console.log('liquidityMoved', liquidityMoved);
//         console.log('feeAmount', r.feeAmount);
//         console.log('frAfter', uint80(-r.frAfter));
//         // console.log('pnl_', uint(-pnl_));
//         long.exit(long.balanceOf(vm.addr(2)), vm.addr(2));
//         console.log('balance', mockERC20.balanceOf(address(long)));
//         assertEq(
//             mockERC20.balanceOf(vm.addr(2)),
//             (1e6 * 1e18) - positionPnlAfterExit, // 10% decrease in price
//             'trader balance after exit'
//         );
//         console.log('positionPnlAfterExit', positionPnlAfterExit);
//         console.log('trader balance', mockERC20.balanceOf(vm.addr(2)));
//         console.log(
//             'tradersharesValueWithRebalanceBeforeExit',
//             tradersharesValueWithRebalanceBeforeExit
//         );

//         vm.stopPrank();
//         // swap fees and trader pnl should have accumulated
//         assertEq(
//             uint(long.positionPnL(-1200, vm.addr(1))),
//             positionPnlAfterExit, // 10% decrease in price
//             'position pnl2'
//         );

//         vm.startPrank(vm.addr(1));

//         uint balanceBeforeCollect = mockERC20.balanceOf(vm.addr(1));

//         // burn the position
//         long.burn(-1200, minted, vm.addr(1));

//         (uint liquidity, ) = long.positions(
//             keccak256(abi.encodePacked(vm.addr(1), int24(-1200), int24(1200)))
//         );
//         uint enterAndExitFees = ((exposed * 500) / 1e4) +
//             ((traderBalanceBeforeExit * 500) / 1e4);
//         assertEq(liquidity, 0, 'liquidity');
//         uint expectedTokensOwed = minted + positionPnlAfterExit; // 10% decrease in price;

//         // assertEq(
//         //     getSlot0(long).fr,
//         //     -1200 * TickMath.IFR_PRECISION,
//         //     'funding rate'
//         // );
//         assertEq(getSlot1(long).tick, -1201, 'tick');
//         // assertEq(uint128(tokensOwed), expectedTokensOwed, 'tokensOwed');
//         console.log(mockERC20.balanceOf(address(long)), expectedTokensOwed);
//         long.burn(-1200, uint96(expectedTokensOwed), vm.addr(1));

//         assertEq(
//             mockERC20.balanceOf(vm.addr(1)),
//             balanceBeforeCollect + expectedTokensOwed,
//             'balance'
//         );
//     }

//     function testFeeGrowth() public {
//         // 1. open a position to the left of the current liquidity deposit
//         vm.startPrank(vm.addr(3));
//         long.mint{value: 10 ether}(vm.addr(3), -2200);
//         assertEq(getSlot1(long).tick, -2201, 'tick');
//         vm.stopPrank();
//         vm.startPrank(vm.addr(2));
//         // enter the long pool with a 4X leverage, make sure the funding rate remains negative
//         long.enter{value: exposed}(type(int80).max, vm.addr(2));
//         assertEq(
//             getSlot0(long).totalLiquidities,
//             (exposed * (1e4 - 500)) / 1e4,
//             'total liquidities'
//         );
//         // swap fees should have accumulated accross that position
//         assertGt(
//             long.positionPnL(-2200, vm.addr(3)),
//             100 ether,
//             'position pnl vm(3)'
//         );

//         // since we swapped through all liquidities of add 3, the fee growth should have extended to vm(1) position
//         assertGt(long.positionPnL(-1200, vm.addr(1)), 0, 'position pnl vm(1)');
//         assertEq(
//             getSlot0(long).totalLiquidities,
//             getSlot2(long).totalShares,
//             'ttl=trl'
//         );
//         assertEq(
//             long.sharesValueWithRebalance(long.balanceOf(vm.addr(2))),
//             (exposed * (1e4 - 500)) / 1e4,
//             'shares value'
//         );
//         assertEq(
//             long.balanceOf(vm.addr(2)),
//             (exposed * (1e4 - 500)) / 1e4,
//             'balance'
//         );
//         // make sure the FR is still negative
//         // assertLt(getSlot0(long).fr, 0, 'funding rate');

//         // go forward in time to accumulate one day worth of funding rate
//         vm.warp(block.timestamp + 1 days);

//         // exit the long pool
//         long.exit(long.balanceOf(vm.addr(2)), vm.addr(2));

//         assertEq(getSlot0(long).totalLiquidities, 0, 'total liquidities');
//         assertEq(getSlot2(long).totalShares, 0, 'trader liquidities');

//         vm.stopPrank();

//         vm.startPrank(vm.addr(1));

//         // burn and collect 10k from the 500k position, and verify the tokens awed afterwards is equal to 490k

//         int ppnl = long.positionPnL(-1200, vm.addr(1));
//         long.burn(-1200, 10_000 ether, vm.addr(1));
//         // assertEq(
//         //     uint128(getPosition(long, vm.addr(1), -1200, 1200).tokensOwed),
//         //     10_000 ether + uint(ppnl),
//         //     'tokensOwed'
//         // );
//         assertEq(uint(long.positionPnL(-1200, vm.addr(1))), 0, 'position pnl');

//         // deposit another position
//         long.mint{value: 10 ether}(vm.addr(1), 0);
//         console.log(
//             'shares ratio at entry',
//             getPosition(long, vm.addr(1), 0).sharesRatio
//         );
//         assertEq(
//             uint(long.positionPnL(0, vm.addr(1))),
//             0,
//             'just minted position pnl'
//         );
//         assertEq(uint(long.positionPnL(-1200, vm.addr(1))), 0, 'position pnl');
//         // long.collect(vm.addr(2), -1200, 1200, )
//         vm.stopPrank();
//     }

//     function testExitInMultipleSteps() public {
//         vm.startPrank(vm.addr(2));
//         // enter the long pool with a 4X leverage, make sure the funding rate remains negative
//         long.enter{value: exposed}(type(int80).max, vm.addr(2));

//         long.exit(74 ether, vm.addr(2));

//         long.exit(2 ether, vm.addr(2));

//         vm.stopPrank();
//     }

//     function testEntryExitAndAnotherEntryExitLater() public {
//         vm.startPrank(vm.addr(2));
//         uint balanceBeforeEnter1 = mockERC20.balanceOf(vm.addr(2));
//         console.log('balance before enter 1:', balanceBeforeEnter1);
//         // enter the long pool with a 4X leverage, make sure the funding rate remains negative
//         long.enter{value: exposed}(type(int80).max, vm.addr(2));

//         console.log('before exit 1: ', long.balanceOf(vm.addr(2)));

//         console.log(
//             'position pnl 1: ',
//             uint(long.positionPnL(-1200, vm.addr(1)))
//         );

//         mockOracle.setPrice(0.99 ether);
//         // go forward in time to accumulate one day worth of funding rate
//         // vm.warp(block.timestamp + 1 days);

//         long.exit(long.balanceOf(vm.addr(2)), vm.addr(2));

//         assertEq(getSlot0(long).totalLiquidities, 0, 'total liquidities 0');
//         assertEq(getSlot2(long).totalShares, 0, 'trader liquidities 0');

//         console.log('after exit 1: ', long.balanceOf(vm.addr(2)));
//         // go forward in time to accumulate 10 days worth of funding rate, should be 0 since no liquidities are in there
//         vm.warp(block.timestamp + 10 days);

//         uint balanceBeforeEnter2 = mockERC20.balanceOf(vm.addr(2));
//         console.log('balance before enter 2:', balanceBeforeEnter2);

//         assertEq(
//             long.positionPnL(-1200, vm.addr(1)),
//             int(balanceBeforeEnter1) - int(balanceBeforeEnter2),
//             'pnl 1'
//         );

//         long.enter{value: exposed}(type(int80).max, vm.addr(2));

//         console.log('before exit 2: ', long.balanceOf(vm.addr(2)));

//         console.log('total liquidities: ', getSlot0(long).totalLiquidities);
//         console.log('trader liquidities: ', getSlot2(long).totalShares);

//         mockOracle.setPrice(1 ether);
//         // make the price decrease 4 times and go forward in time to accumulate one day worth of funding rate
//         // mockOracle.setPrice(1 ether);
//         // vm.warp(block.timestamp + 1 days);

//         long.exit(long.balanceOf(vm.addr(2)), vm.addr(2));

//         assertEq(getSlot0(long).totalLiquidities, 0, 'total liquidities 1');
//         assertEq(getSlot2(long).totalShares, 0, 'trader liquidities 1');

//         console.log('after exit 2: ', long.balanceOf(vm.addr(2)));
//         // go forward in time to accumulate 10 days worth of funding rate, should be 0 since no liquidities are in there
//         vm.warp(block.timestamp + 10 days);

//         uint balanceBeforeEnter3 = mockERC20.balanceOf(vm.addr(2));
//         console.log('balance before enter 3:', balanceBeforeEnter3);

//         assertEq(
//             long.positionPnL(-1200, vm.addr(1)),
//             int(balanceBeforeEnter1) - int(balanceBeforeEnter3),
//             'pnl 2'
//         );

//         long.enter{value: exposed}(type(int80).max, vm.addr(2));

//         console.log('before exit 3: ', long.balanceOf(vm.addr(2)));

//         vm.warp(block.timestamp + 1 days);

//         long.exit(long.balanceOf(vm.addr(2)), vm.addr(2));

//         assertEq(getSlot0(long).totalLiquidities, 0, 'total liquidities');
//         assertEq(getSlot2(long).totalShares, 0, 'trader liquidities');

//         vm.stopPrank();
//     }
// }
