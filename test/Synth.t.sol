// pragma solidity ^0.8.6;

// import '../src/Synth.sol';
// import '../src/SynthFactory.sol';
// import '../src/test/MockERC20.sol';
// import '../src/test/MockOracle.sol';
// import 'forge-std/Test.sol';

// contract PoolTest is Test {
//     SynthFactory public factory;
//     Synth public pool;
//     MockERC20 mockERC20 = new MockERC20('TST');
//     MockOracle mockOracle = new MockOracle();

//     function setUp() public {
//         // @Todo, see how we could enable the fees
//         factory = new SynthFactory();

//         mockOracle.setPrice(1 ether);

//         pool = new Synth();

//         pool.initialize(500, address(mockOracle), 1, 'TST', true);

//         for (uint i = 1; i < 10; i++) {
//             vm.startPrank(vm.addr(i));
//             mockERC20.approve(address(pool), type(uint).max);
//             mockERC20.mintFor(100000 ether);
//             vm.stopPrank();
//         }
//     }

//     struct Position {
//         uint128 shares;
//         uint128 sharesRatio;
//     }

//     function getPosition(
//         address owner,
//         int24 tickLower,
//         int24 tickUpper
//     ) public view returns (Position memory) {
//         (uint128 shares, uint128 sharesRatio) = pool.positions(
//             keccak256(abi.encodePacked(owner, tickLower, tickUpper))
//         );

//         return Position(shares, sharesRatio);
//     }

//     function logPoolState() public {
//         // console.log('fr');
//         // console.logInt(getSlot0().fr);
//         console.log('tick');
//         console.logInt(getSlot1().tick);

//         console.log('pnl');
//         console.log(getSlot0().pnl);
//         // console.log('pnlSnapshot', uint(pool.pnlSnapshot()));
//         // console.log('pnlSnapshot', uint(-pool.pnlSnapshot()));
//         // console.log('liquidity per tick', getSlot1().sharesPerTickX24);
//     }

//     function getSlot0() public view returns (IPoolState.Slot0 memory) {
//         (uint128 pnl, uint96 totalLiquidities) = pool.slot0();
//         return IPoolState.Slot0(pnl, totalLiquidities);
//     }

//     function getSlot1() public view returns (IPoolState.Slot1 memory) {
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

//     function getSlot2() public view returns (IPoolState.Slot2 memory) {
//         (
//             uint128 totalShares,
//             uint64 lastUpdate,
//             uint64 lastPrice,
//             bool unlocked
//         ) = pool.slot2();
//         return IPoolState.Slot2(totalShares, lastUpdate, lastPrice, unlocked);
//     }

//     function testPreviewEnter() public {
//         // vm.startPrank(vm.addr(1));
//         // pool.mint(vm.addr(1), -1200, 1200, 1000 ether);
//         // vm.stopPrank();
//         // (
//         //     uint liquidityMoved,
//         //     uint feeAmount,
//         //     uint shares,
//         //     int80 frAfter
//         // ) = pool.previewEnter(
//         //         100 ether,
//         //         1000 ether,
//         //         1200 * TickMath.IFR_PRECISION
//         //     );
//         // assertEq(liquidityMoved, 1000 ether);
//         // assertEq(feeAmount, (1000 ether * 500) / 1e4);
//         // assertEq(shares, ((1000 ether * (1e4 - 500)) / 1e4));
//         // assertEq(frAfter, 1080 * TickMath.IFR_PRECISION);
//     }

//     function testMintOnly() public {
//         // vm.startPrank(vm.addr(1));
//         // assertEq(getSlot1().tick, 0, 'ct=0');
//         // pool.mint(vm.addr(1), -1200, 1200, 1000 ether);
//         // // since the deposit was wrappring the current tick, we expect the current tick to be at the leftmost of the range deposited
//         // assertEq(getSlot1().tick, -1201, 'ct=-1201');
//         // // no liquidities are being used atm
//         // assertEq(getSlot0().totalLiquidities, 0, 'ttl=0');
//         // assertEq(getSlot2().totalShares, 0, 'trl=0');
//         // assertEq(pool.leftMostInitializedTick(), -1200, 'lm=-1201');
//         // assertEq(pool.rightMostInitializedTick(), 1200, 'rm=1201');
//         // Position memory p = getPosition(vm.addr(1), -1200, 1200);
//         // assertEq(uint(p.liquidity), 1000 ether, 'p.liquidity=1000');
//         // assertEq(uint(p.feeGrowthInsideLast), 0, 'p.feeGrowthInsideLast=0');
//         // assertEq(uint128(p.tokensOwed), 0, 'p.tokensOwed=0');
//     }

//     function testSubsequentMint() public {
//         vm.startPrank(vm.addr(1));
//         // mint 50_000 eth accross tick -1200 to 1200
//         pool.mint{value: 50 ether}(vm.addr(1), -1200);
//         assertEq(getSlot1().tick, -1201, 'ct=-1201');
//         // assertEq(getSlot0().fr, -1200 * TickMath.IFR_PRECISION, 'fr=-1200');
//         // console.log('fr: ', uint80(-getSlot0().fr));
//         // now mint 10_000 eth accross tick -500 to 500
//         pool.mint{value: 10 ether}(vm.addr(1), -500);
//         // the tick should still be at -1201
//         assertEq(getSlot1().tick, -1201, 'ct=-1201');
//         // assertEq(getSlot0().fr, -1200 * TickMath.IFR_PRECISION, 'fr=-1200');
//         vm.stopPrank();
//     }

//     function testEnterOnly() public {
//         vm.startPrank(vm.addr(2));
//         // we expect it to revert because the pool is empty
//         vm.expectRevert();
//         pool.enter{value: 1 ether}(type(int80).max, vm.addr(2));
//         vm.stopPrank();
//         vm.startPrank(vm.addr(1));
//         pool.mint{value: 1 ether}(vm.addr(1), -1200);
//         vm.stopPrank();

//         vm.startPrank(vm.addr(2));
//         // enter without leverage
//         pool.enter{value: 1 ether}(type(int80).max, vm.addr(2));
//         // console.log('t.debt', pool.debt(vm.addr(2)));
//         // assertGt(pool.debt(vm.addr(2)), 0, 't.debt>0');
//         vm.stopPrank();
//     }

//     function testExitOnly() public {
//         vm.startPrank(vm.addr(1));
//         pool.mint{value: 1 ether}(vm.addr(1), -1200);
//         vm.stopPrank();

//         vm.startPrank(vm.addr(2));
//         pool.enter{value: 1 ether}(type(int80).max, vm.addr(2));

//         console.log('balanceOf: ', pool.balanceOf(vm.addr(2)));
//         console.log('totalLiquidities: ', getSlot0().totalLiquidities);
//         console.log('totalShares: ', getSlot2().totalShares);

//         pool.exit(pool.balanceOf(vm.addr(2)), vm.addr(2));

//         console.log('totalLiquidities: ', getSlot0().totalLiquidities);
//         console.log('totalShares: ', getSlot2().totalShares);

//         // there should be 0 liquidity active after the exit
//         assertEq(getSlot0().totalLiquidities, 0, 'ttl=0');
//         // totalShares should also be 0, the trader fully exited his position, the swap fees have been realised and are stored in the ticks
//         assertEq(getSlot2().totalShares, 0, 'trl=0');
//     }

//     function testMintAndFeeAccrualsOnly() public {
//         // go forward in time
//         vm.warp(block.timestamp + 1 days);

//         // block.timestamp should now be 1 day after the pool creation
//         assertEq(block.timestamp, 1 days + 1, 'block.timestamp=1 days');

//         vm.startPrank(vm.addr(1));
//         pool.mint{value: 1 ether}(vm.addr(1), -1200);
//         vm.stopPrank();
//         // pool pnl should still be 0
//         assertEq(getSlot0().pnl, 0, 'pnl=0');
//         // pool lastUpdate should not be 0 anymore but equal to 1 day
//         assertEq(getSlot2().lastUpdate, 1 days + 1, 'lastUpdate=1 days');

//         // go forward in time
//         vm.warp(block.timestamp + pool.FR_TIME_BASIS());

//         // have a trader entering the pool to activate some liquidities
//         vm.startPrank(vm.addr(2));
//         (uint lm, uint feeAmount, uint oracleFee) = pool.enter{value: 1 ether}(
//             type(int80).max,
//             vm.addr(2)
//         );
//         uint totalFees = feeAmount + oracleFee;
//         vm.stopPrank();
//         assertEq(lm, 1 ether, 'lm=1000');
//         assertEq(totalFees, (1 ether * 500) / 1e4, 'feeAmount=500bps');
//         assertEq(
//             getSlot0().totalLiquidities,
//             lm - totalFees,
//             'ttl==lm-feeAmount'
//         );
//         // assertEq(getSlot0().fr, 1080 * TickMath.IFR_PRECISION, 'fr=1080');
//         assertEq(getSlot1().tick, 1080, 'tick=1080');
//         // the swap fees should have been accounted for
//         assertEq(
//             getSlot0().pnl,
//             FixedPointMathLib.mulDivUp(50 ether, WAD, 950 ether),
//             'pnl'
//         );

//         // go forward in time to accumulate some FR now
//         vm.warp(block.timestamp + pool.FR_TIME_BASIS());
//         // change the price so that we can then trigger an rebalance and move liquidities around
//         // in effect diminish the price to avoid running out of liquidity, which is a scenario that will be covered later
//         mockOracle.setPrice(0.9 ether);
//         // test that the positionPnL view function do not need an actual rebalance to reflect the most up to date pnl
//         int previewPositionPnL = pool.positionPnL(-1200, vm.addr(1));

//         // trigger a rebalance to move the tick and accumulate some more FR
//         // pool.rebalance();
//         // trader pnl only get realised once the trader exits the pool, so we should still have pnl including only the swap fees
//         assertEq(
//             getSlot0().pnl,
//             FixedPointMathLib.mulDivUp(0.05 ether, WAD, 0.95 ether),
//             'pnl = swapFees'
//         );

//         // get the feeGrowth since the pool inception
//         int positionPnL = pool.positionPnL(-1200, vm.addr(1));
//         // the trader did not realise his loss yet, so the positionPnL should be equal to the swap fees
//         assertEq(positionPnL, int(0.05 ether), 'positionPnL');
//         assertEq(previewPositionPnL, positionPnL, 'previewPositionPnL');

//         console.log('position pnl: ', uint(positionPnL));
//     }

//     function testMintAndFeeAccrualsWithEnterExit() public {
//         vm.startPrank(vm.addr(1));
//         pool.mint{value: 1 ether}(vm.addr(1), -1200);
//         vm.stopPrank();

//         // have a trader entering the pool to activate some liquidities
//         vm.startPrank(vm.addr(2));
//         (uint lm, uint feeAmount, uint oracleFee) = pool.enter{value: 1 ether}(
//             type(int80).max,
//             vm.addr(2)
//         );
//         uint totalFees = feeAmount + oracleFee;
//         vm.stopPrank();
//         assertEq(lm, 1 ether, 'lm=1000');
//         assertEq(
//             getSlot0().totalLiquidities,
//             lm - totalFees,
//             'ttl==lm-feeAmount'
//         );
//         // assertEq(getSlot0().fr, 1080 * TickMath.IFR_PRECISION, 'fr=1080');
//         assertEq(getSlot1().tick, 1080, 'tick=1080');
//         // the swap fees should have been accounted for
//         assertEq(
//             getSlot0().pnl,
//             FixedPointMathLib.mulDivUp(0.05 ether, WAD, 0.95 ether),
//             'pnl>0'
//         );

//         uint sharesValueBefore = pool.balanceOf(vm.addr(2));
//         uint totalLiquiditiesBefore = getSlot0().totalLiquidities;
//         uint totalSharesBefore = getSlot2().totalShares;
//         // sharesValueBefore should be 1000 ether minus the swap fees
//         assertEq(
//             sharesValueBefore,
//             1 ether - (1 ether * 500) / 1e4,
//             'sharesValueBefore=1000'
//         );

//         // go forward in time to accumulate some FR now
//         vm.warp(block.timestamp + pool.FR_TIME_BASIS());

//         // mark a checkpoint in the pool
//         // pool.rebalance();
//         // since the fr was positive, totalLiquidities should have decreased
//         assertEq(
//             getSlot0().totalLiquidities,
//             totalLiquiditiesBefore - (totalLiquiditiesBefore * 1080) / 1e4,
//             'ttl<ttlBefore'
//         );
//         console.log(getSlot0().totalLiquidities, getSlot2().totalShares);
//         // since the fr was positive, the trader should have accumulated some negative pnl since entering the trade
//         assertEq(
//             pool.balanceOf(vm.addr(2)),
//             sharesValueBefore - (sharesValueBefore * 1080) / 1e4,
//             'sharesValueAfter<sharesValueBefore'
//         );

//         // get the feeGrowth since the pool inception
//         int positionPnLBeforeExit = pool.positionPnL(-1200, vm.addr(1));
//         uint pnlBeforeExit = getSlot0().pnl;
//         // only the swap fees on enter should accumulate on the position, ie 50 ether
//         assertEq(positionPnLBeforeExit, 0.05 ether, 'positionPnL');
//         uint exitSwapFees = (pool.balanceOf(vm.addr(2)) * 500) / 1e4;

//         uint traderPnl = (sharesValueBefore * 1080) / 1e4;

//         // have a trader exit the pool to increase the accumulated FR of the previous trade
//         vm.startPrank(vm.addr(2));
//         pool.exit(pool.balanceOf(vm.addr(2)), vm.addr(2));
//         vm.stopPrank();

//         int positionPnLAfterExit = pool.positionPnL(-1200, vm.addr(1));
//         uint pnlAfterExit = getSlot0().pnl;
//         // now the position pnl should have increased by the swap fees from the exit and the trader pnl, which is the accFR
//         assertEq(
//             positionPnLAfterExit,
//             int(traderPnl) + int(0.05 ether + exitSwapFees),
//             'positionPnLAfterExit'
//         );

//         assertGt(
//             positionPnLAfterExit,
//             positionPnLBeforeExit,
//             'positionPnLAfter>positionPnLBefore'
//         );

//         assertGt(pnlAfterExit, pnlBeforeExit, 'pnlAfter>pnlBefore');

//         console.log('tick: ', uint24(-getSlot1().tick));
//     }

//     function testMintSubsequentPositions() public {
//         vm.startPrank(vm.addr(1));
//         pool.mint{value: 1 ether}(vm.addr(1), -1200);
//         vm.stopPrank();

//         vm.startPrank(vm.addr(2));
//         (uint lm, uint feeAmount, uint oracleFees) = pool.enter{value: 1 ether}(
//             type(int80).max,
//             vm.addr(2)
//         );
//         vm.stopPrank();
//         assertEq(getSlot1().tick, 1080, 'tick=1080');

//         // go forward in time to accumulate some FR now
//         vm.warp(block.timestamp + 1 days);
//         // change the price so that we can then trigger an rebalance and move liquidities around
//         // in effect diminish the price to avoid running out of liquidity, which is a scenario that will be covered later
//         mockOracle.setPrice(0.9 ether);
//         // trigger an rebalance to move the tick and accumulate some more FR
//         // pool.rebalance();
//         // since the price decreased, the amount of total liquidities should have decreased
//         assertLt(getSlot1().tick, 1080, 'tick<1080');
//         console.log(uint24(getSlot1().tick));
//     }
// }
