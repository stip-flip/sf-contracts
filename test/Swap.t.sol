// pragma solidity >=0.8.6;

// import '../src/libraries/Tick.sol';
// import '../src/libraries/TickBitmap.sol';
// import '../src/libraries/TickMath.sol';
// import '../src/libraries/SwapMath.sol';
// import '../src/libraries/LiquidityMath.sol';

// import 'forge-std/Test.sol';

// contract SwapTest is Test {
//     using Tick for mapping(int24 => Tick.Info);
//     using TickBitmap for mapping(int16 => uint);
//     using TickMath for int;
//     using TickMath for uint;
//     using SwapMath for SwapMath.SwapState;

//     mapping(int24 => Tick.Info) public ticks;
//     mapping(int16 => uint) public tickBitmap;

//     SwapMath.SwapState public fullSwapState;

//     function setUp() public {
//         ticks[-1200] = Tick.Info({
//             netLiquidityPerTickX24: LiquidityMath.x24(int(100 * 1e18)),
//             feeGrowthInside: 0,
//             feeGrowthOutside: 0,
//             initialized: true
//         });
//         ticks[-600] = Tick.Info({
//             netLiquidityPerTickX24: LiquidityMath.x24(int(-100 * 1e18)),
//             feeGrowthInside: 0,
//             feeGrowthOutside: 0,
//             initialized: true
//         });
//         ticks[600] = Tick.Info({
//             netLiquidityPerTickX24: LiquidityMath.x24(int(100 * 1e18)),
//             feeGrowthInside: 0,
//             feeGrowthOutside: 0,
//             initialized: true
//         });
//         ticks[1200] = Tick.Info({
//             netLiquidityPerTickX24: LiquidityMath.x24(int(-100 * 1e18)),
//             feeGrowthInside: 0,
//             feeGrowthOutside: 0,
//             initialized: true
//         });
//         tickBitmap.flipTick(-1200, 10);
//         tickBitmap.flipTick(-600, 10);
//         tickBitmap.flipTick(600, 10);
//         tickBitmap.flipTick(1200, 10);
//     }

//     function testSwapOneForZeroWithoutFees() public {
//         SwapMath.SwapState memory state = SwapMath.SwapState({
//             amountSpecifiedRemaining: 2400 * 50 * 1e18,
//             fr: int160(int(-1201).iToFR()),
//             tick: -1201,
//             totalLiquidities: 0,
//             pnl: 0,
//             protocolFee: 0,
//             liquidityPerTickX24: 0,
//             feeAmount: 0
//         });
//         state.swap(
//             SwapMath.SwapParams({
//                 frLimit: int160(int(1200).iToFR()),
//                 tickSpacing: 10,
//                 fee: 0,
//                 pnlSnapshot: 0,
//                 zeroForOne: false
//             }),
//             ticks,
//             tickBitmap
//         );
//         assertEq(state.amountSpecifiedRemaining, 0, 'amountSpecifiedRemaining');
//         assertEq(state.tick, 1200, 'tick');
//         assertEq(state.fr, int160(int(1200).iToFR()), 'fr');
//         assertEq(uint(state.liquidityPerTickX24), 0, 'lpt');
//         assertEq(state.totalLiquidities, 2400 * 50 * 1e18, 'trl');
//         // trader liquidities should be 0 because we are swapping with no fees
//         // assertEq(state.traderLiquidities, 0, 'traderLiquidities');
//         assertEq(uint(state.liquidityPerTickX24), 0, 'liquidityPerTickX24');
//     }

//     function testSwapZeroForOneWithoutFees() public {
//         SwapMath.SwapState memory state = SwapMath.SwapState({
//             amountSpecifiedRemaining: 2400 * 50 * 1e18,
//             fr: int160(int(1201).iToFR()),
//             tick: 1200, // the previous test stopped at tick 1200 which is correct
//             // traderLiquidities: 2400 * 50 * 1e18,
//             totalLiquidities: 2400 * 50 * 1e18,
//             pnl: 0,
//             protocolFee: 0,
//             liquidityPerTickX24: 0,
//             feeAmount: 0
//         });

//         state.swap(
//             SwapMath.SwapParams({
//                 frLimit: int160(int(-1200).iToFR()),
//                 tickSpacing: 10,
//                 fee: 0,
//                 pnlSnapshot: 0,
//                 zeroForOne: true
//             }),
//             ticks,
//             tickBitmap
//         );
//         assertEq(state.amountSpecifiedRemaining, 0, 'amountSpecifiedRemaining');
//         assertEq(state.tick, -1201, 'tick');
//         assertEq(uint(state.liquidityPerTickX24), 0, 'lpt');
//         assertEq(state.totalLiquidities, 0, 'totalLiquidities');
//         // assertEq(
//         //     state.traderLiquidities,
//         //     2400 * 50 * 1e18,
//         //     'traderLiquidities'
//         // );
//         assertEq(uint(state.liquidityPerTickX24), 0);
//     }

//     function testSwapOneForZeroWithFees() public {
//         SwapMath.SwapState memory state = SwapMath.SwapState({
//             amountSpecifiedRemaining: 2400 * 50 * 1e18,
//             fr: int160(int(-1201).iToFR()),
//             tick: -1201,
//             // traderLiquidities: 0,
//             totalLiquidities: 0,
//             pnl: 0,
//             protocolFee: 0,
//             liquidityPerTickX24: 0,
//             feeAmount: 0
//         });
//         uint24 fee = 100; // 1%
//         state.swap(
//             SwapMath.SwapParams({
//                 frLimit: int160(int(1200).iToFR()),
//                 tickSpacing: 10,
//                 fee: fee, // 1%
//                 pnlSnapshot: 0,
//                 zeroForOne: false
//             }),
//             ticks,
//             tickBitmap
//         );

//         assertEq(state.amountSpecifiedRemaining, 0, 'amountSpecifiedRemaining');
//         assertEq(state.tick, 1200 - 12, 'tick after swap');
//         assertEq(
//             state.totalLiquidities,
//             (2400 * 50 * 1e18 * (1e4 - 100)) / 1e4,
//             'ttl'
//         );
//         // assertEq(
//         //     state.traderLiquidities,
//         //     (2400 * 50 * 1e18 * (1e4 - 100)) / 1e4,
//         //     'trl'
//         // );
//         // assertEq(state.totalLiquidities, state.traderLiquidities, 'ttl = trl');
//         assertEq(state.feeAmount, 0.01 * 2400 * 50 * 1e18, 'feeAmount');

//         console.log('feeGrowthInside -600', uint(ticks[-600].feeGrowthInside));
//         console.log('feeGrowthInside 600', uint(ticks[600].feeGrowthInside));
//         assertGt(ticks[-600].feeGrowthInside, 0, 'feeGrowthInside -600 > 0');
//         // since all fees accumulated between -1200 and -600 are in scope, we should have pnl - fi[-600] = 0
//         assertEq(ticks[-600].feeGrowthOutside, 0, 'feeGrowthOutside -600 = 0');
//         // expect 0 here
//         assertEq(ticks[600].feeGrowthInside, 0, 'feeGrowthInside 600 = 0');
//         assertEq(
//             ticks[600].feeGrowthOutside,
//             ticks[-600].feeGrowthInside,
//             'feeGrowthOutside 600 = feeGrowthInside -600'
//         );

//         // we have some liquidity in the 600-1200 range, so we should have some fee growth there
//         assertGt(ticks[1200].feeGrowthInside, 0);
//         // the fee growth between 600 and 1200 should be lower than the fee growth between -1200 and -600
//         // since we share the fees between the two ranges, smth we did not do when we first crossed -1200 -600
//         assertLt(ticks[1200].feeGrowthInside, ticks[-600].feeGrowthInside);

//         int feeGrowth1 = ticks.getFeeGrowthInside(
//             tickBitmap,
//             Tick.FeeGrowthInsideParams({
//                 pnl: state.pnl,
//                 tick: state.tick,
//                 tickSpacing: 10,
//                 tickLower: -1200,
//                 tickUpper: -600,
//                 liquidity: 1200 * 50 * 1e18
//             })
//         );

//         console.log('feeGrowth1: ', uint(feeGrowth1));

//         int feeGrowth2 = ticks.getFeeGrowthInside(
//             tickBitmap,
//             Tick.FeeGrowthInsideParams({
//                 pnl: state.pnl,
//                 tick: state.tick,
//                 tickSpacing: 10,
//                 tickLower: 600,
//                 tickUpper: 1200,
//                 liquidity: 1200 * 50 * 1e18
//             })
//         );

//         console.log('feeGrowth2: ', uint(feeGrowth2));

//         assertApproxEqRel(
//             uint(feeGrowth1 + feeGrowth2),
//             uint(state.feeAmount),
//             1e6, // this is an 99.999999999999% approximation
//             'wrong fee accounting'
//         );

//         console.log(uint(feeGrowth1), uint(feeGrowth2), state.feeAmount);
//     }

//     function testSwapZeroForOneWithFees() public {
//         SwapMath.SwapState memory state = SwapMath.SwapState({
//             amountSpecifiedRemaining: 2400 * 50 * 1e18,
//             fr: int160(int(1201).iToFR()),
//             tick: 1200,
//             // traderLiquidities: 2400 * 50 * 1e18,
//             totalLiquidities: 2400 * 50 * 1e18,
//             pnl: 0,
//             protocolFee: 0,
//             liquidityPerTickX24: 0,
//             feeAmount: 0
//         });
//         uint24 fee = 100;
//         state.swap(
//             SwapMath.SwapParams({
//                 frLimit: int160(int(-1210).iToFR()),
//                 tickSpacing: 10,
//                 fee: fee, // 1%
//                 pnlSnapshot: 0,
//                 zeroForOne: true
//             }),
//             ticks,
//             tickBitmap
//         );
//         assertEq(state.amountSpecifiedRemaining, 0);
//         assertEq(state.tick, -1201);
//         // total liquidities should be 0 as well as trader liquidities
//         assertEq(state.totalLiquidities, 0, 'TtL not zero');
//         // assertEq(state.traderLiquidities, 0, 'trL not equal to feeAmount');
//         // assertEq(
//         //     state.totalLiquidities,
//         //     state.traderLiquidities + state.feeAmount
//         // );
//         assertEq(state.feeAmount, 0.01 * 2400 * 50 * 1e18);
//         // assertEq(
//         //     uint256(state.pnl),
//         //     (state.feeAmount * uint256(PRECISION)) / state.totalLiquidities
//         // );
//         assertGt(ticks[-600].feeGrowthInside, 0);
//         // since all fees accumulated between -1200 and -600 are in scope, we should have pnl - fi[-600] = 0
//         assertEq(ticks[-600].feeGrowthOutside, 0);
//         // expect 0 here
//         assertGt(ticks[600].feeGrowthInside, 0);
//         assertGt(ticks[1200].feeGrowthInside, 0, 'FGI[1200] > 0');

//         // leftmost fee growth
//         int feeGrowth1 = ticks.getFeeGrowthInside(
//             tickBitmap,
//             Tick.FeeGrowthInsideParams({
//                 pnl: state.pnl,
//                 tick: state.tick,
//                 tickSpacing: 10,
//                 tickLower: -1200,
//                 tickUpper: -600,
//                 liquidity: 1200 * 50 * 1e18
//             })
//         );
//         // rightmost fee growth
//         int feeGrowth2 = ticks.getFeeGrowthInside(
//             tickBitmap,
//             Tick.FeeGrowthInsideParams({
//                 pnl: state.pnl,
//                 tick: state.tick,
//                 tickSpacing: 10,
//                 tickLower: 600,
//                 tickUpper: 1200,
//                 liquidity: 1200 * 50 * 1e18
//             })
//         );
//         console.log(uint(feeGrowth1), uint(feeGrowth2), state.feeAmount);
//         assertApproxEqRel(
//             uint(feeGrowth1 + feeGrowth2),
//             uint(state.feeAmount),
//             1e6, // this is an 99.999999999999% approximation
//             'wrong fee accounting'
//         );
//     }
// }
