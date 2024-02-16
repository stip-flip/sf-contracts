// pragma solidity ^0.8.6;

// import '../src/PoolFactory.sol';
// import '../src/test/MockOracle.sol';
// import 'forge-std/Test.sol';

// contract DebtTest is Test {
//     Pool public pool;
//     PoolFactory public factory;
//     MockOracle mockOracle = new MockOracle();

//     function setUp() public {
//         mockOracle.setPrice(1 ether);
//         deal(vm.envAddress('DEPLOYER_ADDRESS'), 100 ether);

//         factory = new PoolFactory();

//         // have a price consumer of BTC/USD
//         // https://docs.chain.link/data-feeds/price-feeds/addresses
//         // BTC/USD price feed
//         // PriceConsumer btcConsumer = new PriceConsumer(
//         //     0xA39434A63A52E749F02807ae27335515BA4b07F7,
//         //     100, // 1%
//         //     8
//         // );

//         pool = Pool(factory.createPool(mockOracle, 1, 'BTC', 50, true));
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

//     function testDebtIncreaseDecrease() public {
//         vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

//         // deposit some initial liquidities in the pool
//         // pool.mint{value: 1 ether}(
//         //     vm.envAddress('DEPLOYER_ADDRESS'),
//         //     -1200
//         // );

//         pool.mint{value: 1 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

//         pool.enter{value: 1 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         console.log('total liquidities', getSlot0().totalLiquidities);

//         // // simulate a 10% price increase, the trader should be able to exit with a profit
//         mockOracle.setPrice(1.1 ether);

//         // pool.rebalance();

//         console.log('pool debt', pool.poolDebt());

//         // set the price back to 1 ether
//         mockOracle.setPrice(1 ether);

//         // pool.rebalance();

//         console.log('pool debt', pool.poolDebt());

//         console.log('total liquidities', getSlot0().totalLiquidities);
//         // pool.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         // console.log(
//         //     'position value',
//         //     pool.positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         // );

//         vm.stopPrank();
//     }

//     function testExitInDebt() public {
//         vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

//         // have a price consumer of BTC/USD
//         // https://docs.chain.link/data-feeds/price-feeds/addresses
//         // BTC/USD price feed
//         // PriceConsumer btcConsumer = new PriceConsumer(
//         //     0xA39434A63A52E749F02807ae27335515BA4b07F7,
//         //     100, // 1%
//         //     8
//         // );

//         pool.mint{value: 1 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

//         pool.enter{value: 1 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );

//         mockOracle.setPrice(1.1 ether);

//         pool.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log('pool debt', pool.poolDebt());

//         console.log('total liquidities', getSlot0().totalLiquidities);
//     }

//     function testMintDebt() public {
//         vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
//         pool.mint{value: 1 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

//         pool.enter{value: 1 ether}(
//             604462000000000000000000,
//             vm.envAddress('DEPLOYER_ADDRESS')
//         );
//         console.log('ttl', getSlot0().totalLiquidities);
//         console.log(
//             'position value 0',
//             pool.positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         pool.burn(100, 0.5 ether, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log(
//             'position value 1',
//             pool.positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         console.log('ttl', getSlot0().totalLiquidities);
//         console.log('pool debt', pool.poolDebt());

//         pool.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

//         console.log('pool balance', address(pool).balance);

//         console.log(
//             'position value 2',
//             pool.positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
//         );

//         console.log('tickRatio', getSlot1().tickRatio);
//         console.log('ttl', getSlot0().totalLiquidities);

//         vm.stopPrank();
//     }
// }
