// pragma solidity ^0.8.6;

// import '../src/PoolFactory.sol';
// import '../src/test/MockOracle.sol';
// import 'forge-std/Test.sol';

// contract EnterExitTest is Test {
//     PoolFactory public factory;
//     MockOracle mockOracle = new MockOracle();

//     function setUp() public {
//         mockOracle.setPrice(1 ether);
//         deal(vm.envAddress('DEPLOYER_ADDRESS'), 100 ether);
//     }

//     function getSlot0(Pool pool) public view returns (IPoolState.Slot0 memory) {
//         (uint128 pnl, uint96 totalLiquidities) = pool.slot0();
//         return IPoolState.Slot0(pnl, totalLiquidities);
//     }

//     function getSlot1(Pool pool) public view returns (IPoolState.Slot1 memory) {
//         (
//             uint128 tickRatio,
//             int24 tick,
//             int24 rightMostInitializedTick,
//             int24 leftMostInitializedTick
//         ) = pool.slot1();
//         return
//             IPoolState.Slot1(
//                 tickRatio,
//                 tick,
//                 rightMostInitializedTick,
//                 leftMostInitializedTick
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

//     function testClean() public {
//         vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
//         factory = new PoolFactory();

//         // have a price consumer of BTC/USD
//         // https://docs.chain.link/data-feeds/price-feeds/addresses
//         // BTC/USD price feed
//         // PriceConsumer btcConsumer = new PriceConsumer(
//         //     0xA39434A63A52E749F02807ae27335515BA4b07F7,
//         //     100, // 1%
//         //     8
//         // );

//         address pool = factory.createPool(mockOracle, 1, 'BTC', 50, true);
//         // deposit some initial liquidities in the pool
//         // Pool(pool).mint{value: 1 ether}(
//         //     vm.envAddress('DEPLOYER_ADDRESS'),
//         //     -1200
//         // );

//         Pool(pool).mint{value: 4 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);
//         console.log('hey');

//         Pool(pool).enter{value: 2 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log(
//             'position value',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         );
//         // simulate a 10% price increase, the trader should be able to exit with a profit
//         // mockOracle.setPrice(1.1 ether);

//         Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log(
//             'position value',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         vm.stopPrank();
//     }

//     function testiTwoMint() public {
//         vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
//         factory = new PoolFactory();

//         // have a price consumer of BTC/USD
//         // https://docs.chain.link/data-feeds/price-feeds/addresses
//         // BTC/USD price feed
//         // PriceConsumer btcConsumer = new PriceConsumer(
//         //     0xA39434A63A52E749F02807ae27335515BA4b07F7,
//         //     100, // 1%
//         //     8
//         // );

//         address pool = factory.createPool(mockOracle, 1, 'BTC', 50, true);
//         // deposit some initial liquidities in the pool
//         Pool(pool).mint{value: 1 ether}(
//             vm.envAddress('DEPLOYER_ADDRESS'),
//             -1200
//         );

//         Pool(pool).mint{value: 3 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

//         Pool(pool).enter{value: 2 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log(
//             'position value',
//             // Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')),
//             // Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(
//                     -1200,
//                     vm.envAddress('DEPLOYER_ADDRESS')
//                 )
//         );

//         // simulate a 10% price increase, the trader should be able to exit with a profit
//         mockOracle.setPrice(1.1 ether);

//         Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log(
//             'position value',
//             Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')),
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
//             Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         // Pool(pool).swap(2 ether);

//         // console.log(
//         //     'position value',
//         //     Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')),
//         //     Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
//         //     Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')) +
//         //         Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         // );

//         vm.stopPrank();
//     }

//     function testZThreeMint() public {
//         vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
//         factory = new PoolFactory();

//         // have a price consumer of BTC/USD
//         // https://docs.chain.link/data-feeds/price-feeds/addresses
//         // BTC/USD price feed
//         // MockOracle mockOracle = new MockOracle();

//         address pool = factory.createPool(mockOracle, 1, 'BTC', 50, true);
//         // deposit some initial liquidities in the pool
//         Pool(pool).mint{value: 0.5 ether}(
//             vm.envAddress('DEPLOYER_ADDRESS'),
//             -1200
//         );

//         Pool(pool).mint{value: 0.5 ether}(
//             vm.envAddress('DEPLOYER_ADDRESS'),
//             -600
//         );

//         Pool(pool).mint{value: 3 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

//         Pool(pool).enter{value: 2 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log(
//             'position value',
//             // Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')),
//             // Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(
//                     -600,
//                     vm.envAddress('DEPLOYER_ADDRESS')
//                 ) +
//                 Pool(pool).positionValue(
//                     -1200,
//                     vm.envAddress('DEPLOYER_ADDRESS')
//                 )
//         );

//         // simulate a 10% price increase, the trader should be able to exit with a profit
//         mockOracle.setPrice(1.1 ether);

//         Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log(
//             'position value',
//             // Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')),
//             // Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(
//                     -600,
//                     vm.envAddress('DEPLOYER_ADDRESS')
//                 ) +
//                 Pool(pool).positionValue(
//                     -1200,
//                     vm.envAddress('DEPLOYER_ADDRESS')
//                 )
//         );

//         vm.stopPrank();
//     }

//     function testTwoEnterExit() public {
//         vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
//         factory = new PoolFactory();

//         // have a price consumer of BTC/USD
//         // https://docs.chain.link/data-feeds/price-feeds/addresses
//         // BTC/USD price feed
//         // PriceConsumer btcConsumer = new PriceConsumer(
//         //     0xA39434A63A52E749F02807ae27335515BA4b07F7,
//         //     100, // 1%
//         //     8
//         // );

//         address pool = factory.createPool(mockOracle, 1, 'BTC', 50, true);
//         // deposit some initial liquidities in the pool
//         // Pool(pool).mint{value: 1 ether}(
//         //     vm.envAddress('DEPLOYER_ADDRESS'),
//         //     -1200
//         // );

//         Pool(pool).mint{value: 4 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

//         Pool(pool).enter{value: 2 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log(
//             'position value 0',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         );
//         // simulate a 10% price increase, the trader should be able to exit with a profit
//         mockOracle.setPrice(1.1 ether);

//         Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log('pool tick ratio', getSlot1(Pool(pool)).tickRatio);
//         console.log('pool liquidities', getSlot0(Pool(pool)).totalLiquidities);
//         console.log(
//             'position value 1',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         Pool(pool).enter{value: 2 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log(
//             'position value 2',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log(
//             'position value 3',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         );
//         console.log(getSlot1(Pool(pool)).tickRatio);
//         vm.stopPrank();
//     }

//     function testTwoMintAndEnterExit() public {
//         vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
//         factory = new PoolFactory();

//         // have a price consumer of BTC/USD
//         // https://docs.chain.link/data-feeds/price-feeds/addresses
//         // BTC/USD price feed
//         // PriceConsumer btcConsumer = new PriceConsumer(
//         //     0xA39434A63A52E749F02807ae27335515BA4b07F7,
//         //     100, // 1%
//         //     8
//         // );

//         address pool = factory.createPool(mockOracle, 1, 'BTC', 50, true);
//         // deposit some initial liquidities in the pool
//         // Pool(pool).mint{value: 1 ether}(
//         //     vm.envAddress('DEPLOYER_ADDRESS'),
//         //     -1200
//         // );

//         Pool(pool).mint{value: 1 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);
//         Pool(pool).mint{value: 3 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 200);

//         Pool(pool).enter{value: 2 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log(
//             'position value 0',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         );
//         // simulate a 10% price increase, the trader should be able to exit with a profit
//         mockOracle.setPrice(1.1 ether);

//         Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log(
//             'position value 1',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         );
//         console.log(getSlot1(Pool(pool)).tickRatio);

//         Pool(pool).enter{value: 2 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log(
//             'position value 2',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log(
//             'position value 3',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         );
//         console.log(getSlot1(Pool(pool)).tickRatio);
//         vm.stopPrank();
//     }

//     function testEnterExitMintEnterExit() public {
//         vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

//         factory = new PoolFactory();
//         address pool = factory.createPool(mockOracle, 1, 'BTC', 50, true);

//         Pool(pool).mint{value: 1 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);
//         Pool(pool).mint{value: 3 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 200);

//         Pool(pool).enter{value: 2 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log(
//             'position value',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         // Pool(pool).burn(
//         //     200,
//         //     1998372314293161719,
//         //     vm.envAddress('DEPLOYER_ADDRESS')
//         // );

//         Pool(pool).mint{value: 2 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

//         console.log(
//             'position value',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         Pool(pool).exit(
//             (Pool(pool).balanceOf(vm.envAddress('DEPLOYER_ADDRESS')) * 3) / 4,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log('ttl', getSlot0(Pool(pool)).totalLiquidities);

//         console.log(
//             'position value',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         // Pool(pool).swap(1 ether);

//         console.log('---tick ratio----', getSlot1(Pool(pool)).tickRatio);

//         console.log('ttl', getSlot0(Pool(pool)).totalLiquidities);

//         // revert('stop');

//         Pool(pool).exit(
//             // (Pool(pool).balanceOf(vm.envAddress('DEPLOYER_ADDRESS')) * 3) / 4,
//             0,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log(
//             'position value 1',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
//             Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS')),
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         // Pool(pool).swap(3 ether);

//         // console.log(
//         //     'position value 2',
//         //     Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
//         //     Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS')),
//         //     Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//         //         Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         // );

//         // revert('stop');

//         // Pool(pool).mint{value: 1 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

//         Pool(pool).enter{value: 2 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log(
//             'position value 2',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         Pool(pool).exit(
//             (Pool(pool).balanceOf(vm.envAddress('DEPLOYER_ADDRESS')) / 2),
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log(
//             'position value 3',
//             Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
//                 Pool(pool).positionValue(200, vm.envAddress('DEPLOYER_ADDRESS'))
//         );
//         console.log(getSlot1(Pool(pool)).tickRatio);

//         vm.stopPrank();
//     }
// }
