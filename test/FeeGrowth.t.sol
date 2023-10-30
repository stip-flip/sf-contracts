// pragma solidity >=0.8.6;

// import '../src/libraries/LiquidityMath.sol';
// import './Base.t.sol';

// contract FeeGrowthTest is Base {
//     using TickBitmap for mapping(int16 => uint);
//     using Tick for mapping(int24 => Tick.Info);

//     using TickMath for int;
//     using SwapMath for SwapMath.SwapState;

//     uint constant MAX_UINT24 = 2 ** 24;
//     int constant IMAX_UINT24 = 2 ** 24;

//     function setUp() public {
//         ticks[-1200] = Tick.Info({
//             netLiquidityPerTickX24: int(100 * 1e18 * MAX_UINT24),
//             feeGrowthInside: 0,
//             feeGrowthOutside: 0,
//             initialized: true
//         });
//         ticks[-600] = Tick.Info({
//             netLiquidityPerTickX24: int(-100 * 1e18 * IMAX_UINT24),
//             feeGrowthInside: 0,
//             feeGrowthOutside: 0,
//             initialized: true
//         });
//         ticks[600] = Tick.Info({
//             netLiquidityPerTickX24: int(100 * 1e18 * MAX_UINT24),
//             feeGrowthInside: 0,
//             feeGrowthOutside: 0,
//             initialized: true
//         });
//         ticks[1200] = Tick.Info({
//             netLiquidityPerTickX24: int(-100 * 1e18 * IMAX_UINT24),
//             feeGrowthInside: 0,
//             feeGrowthOutside: 0,
//             initialized: true
//         });
//         tickBitmap.flipTick(-1200, 10);
//         tickBitmap.flipTick(-600, 10);
//         tickBitmap.flipTick(600, 10);
//         tickBitmap.flipTick(1200, 10);

//         liquidityPerTickX24 = 50 * 1e18 * MAX_UINT24;
//         // total amount of liquidity in the pool is equal to 1200 * 100 * 1e18 = 120000 units of liquidity
//     }

//     // function setSwapAccumulatedFees()

//     function openLiquidityPosition(
//         uint amount,
//         int24 tickLower,
//         int24 tickUpper
//     ) public returns (Position.Info memory) {
//         int feegrowthInside = ticks.getFeeGrowthInside(
//             tickBitmap,
//             Tick.FeeGrowthInsideParams({
//                 pnl: pnl,
//                 tick: tick,
//                 tickSpacing: tickSpacing,
//                 tickLower: tickLower,
//                 tickUpper: tickUpper,
//                 liquidity: uint128(amount)
//             })
//         );
//         return
//             Position.Info({
//                 liquidity: uint128(amount),
//                 feeGrowthInsideLast: feegrowthInside,
//                 tokensOwed: 0
//             });
//     }

//     function swap(uint amount, uint24 fee_, bool zeroForOne) public {
//         SwapMath.SwapState memory state = SwapMath.SwapState({
//             amountSpecifiedRemaining: 2400 * 50 * 1e18,
//             fr: fr,
//             tick: tick,
//             totalLiquidities: 0,
//             pnl: pnl,
//             protocolFee: 0,
//             liquidityPerTickX24: liquidityPerTickX24,
//             feeAmount: 0
//         });

//         state.swap(
//             SwapMath.SwapParams({
//                 frLimit: int160(int(1200).iToFR()),
//                 tickSpacing: tickSpacing,
//                 fee: fee_,
//                 pnlSnapshot: 0,
//                 zeroForOne: zeroForOne
//             }),
//             ticks,
//             tickBitmap
//         );
//         fr = state.fr;
//         tick = state.tick;
//         pnl = state.pnl;
//         liquidityPerTickX24 = state.liquidityPerTickX24;
//     }

//     function testFRAccumulation() public {
//         // 1. open a position
//         Position.Info memory position = openLiquidityPosition(
//             100 * 1e18,
//             -1200,
//             1200
//         );
//         // 2. swap
//         swap(2400 * 50 * 1e18, 500, false);

//         // 3. close the position
//         int feeGrowthInside = ticks.getFeeGrowthInside(
//             tickBitmap,
//             Tick.FeeGrowthInsideParams({
//                 pnl: pnl,
//                 tick: tick,
//                 tickSpacing: tickSpacing,
//                 tickLower: -1200,
//                 tickUpper: 1200,
//                 liquidity: position.liquidity
//             })
//         );

//         // 4. check the fee growth inside
//         // assertEq(feeGrowthInside, 2400 * 50 * 1e18);
//     }
// }
