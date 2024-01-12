pragma solidity ^0.8.6;

import '../src/PoolFactory.sol';
import '../src/test/MockOracle.sol';
import 'forge-std/Test.sol';

contract EnterExitTest is Test {
    PoolFactory public factory;
    MockOracle mockOracle = new MockOracle();

    function setUp() public {
        mockOracle.setPrice(1 ether);
        deal(vm.envAddress('DEPLOYER_ADDRESS'), 100 ether);
    }

    function testClean() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        factory = new PoolFactory();

        // have a price consumer of BTC/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // BTC/USD price feed
        // PriceConsumer btcConsumer = new PriceConsumer(
        //     0xA39434A63A52E749F02807ae27335515BA4b07F7,
        //     100, // 1%
        //     8
        // );

        address pool = factory.createPool(mockOracle, 1, 'BTC', 50, true);
        // deposit some initial liquidities in the pool
        // Pool(pool).mint{value: 1 ether}(
        //     vm.envAddress('DEPLOYER_ADDRESS'),
        //     -1200
        // );

        Pool(pool).mint{value: 4 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

        Pool(pool).enter{value: 2 ether}(
            604462000000000000000000,
            vm.envAddress('DEPLOYER_ADDRESS')
        );

        console.log(
            'position value',
            Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
        );
        // simulate a 10% price increase, the trader should be able to exit with a profit
        // mockOracle.setPrice(1.1 ether);

        Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

        console.log(
            'position value',
            Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
        );

        vm.stopPrank();
    }

    function testTwoMint() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        factory = new PoolFactory();

        // have a price consumer of BTC/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // BTC/USD price feed
        // PriceConsumer btcConsumer = new PriceConsumer(
        //     0xA39434A63A52E749F02807ae27335515BA4b07F7,
        //     100, // 1%
        //     8
        // );

        address pool = factory.createPool(mockOracle, 1, 'BTC', 50, true);
        // deposit some initial liquidities in the pool
        Pool(pool).mint{value: 1 ether}(
            vm.envAddress('DEPLOYER_ADDRESS'),
            -1200
        );

        Pool(pool).mint{value: 3 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

        Pool(pool).enter{value: 2 ether}(
            604462000000000000000000,
            vm.envAddress('DEPLOYER_ADDRESS')
        );

        console.log(
            'position value',
            // Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')),
            // Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
            Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
                Pool(pool).positionValue(
                    -1200,
                    vm.envAddress('DEPLOYER_ADDRESS')
                )
        );

        // simulate a 10% price increase, the trader should be able to exit with a profit
        // mockOracle.setPrice(1.1 ether);

        Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

        console.log(
            'position value',
            // Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')),
            // Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
            Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')) +
                Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS'))
        );

        vm.stopPrank();
    }

    function testZThreeMint() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        factory = new PoolFactory();

        // have a price consumer of BTC/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // BTC/USD price feed
        // MockOracle mockOracle = new MockOracle();

        address pool = factory.createPool(mockOracle, 1, 'BTC', 50, true);
        // deposit some initial liquidities in the pool
        Pool(pool).mint{value: 0.5 ether}(
            vm.envAddress('DEPLOYER_ADDRESS'),
            -1200
        );

        Pool(pool).mint{value: 0.5 ether}(
            vm.envAddress('DEPLOYER_ADDRESS'),
            -600
        );

        Pool(pool).mint{value: 3 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 100);

        Pool(pool).enter{value: 2 ether}(
            604462000000000000000000,
            vm.envAddress('DEPLOYER_ADDRESS')
        );

        console.log(
            'position value',
            // Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')),
            // Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
            Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
                Pool(pool).positionValue(
                    -600,
                    vm.envAddress('DEPLOYER_ADDRESS')
                ) +
                Pool(pool).positionValue(
                    -1200,
                    vm.envAddress('DEPLOYER_ADDRESS')
                )
        );

        // simulate a 10% price increase, the trader should be able to exit with a profit
        // mockOracle.setPrice(1.1 ether);

        Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

        console.log(
            'position value',
            // Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS')),
            // Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')),
            Pool(pool).positionValue(100, vm.envAddress('DEPLOYER_ADDRESS')) +
                Pool(pool).positionValue(
                    -600,
                    vm.envAddress('DEPLOYER_ADDRESS')
                ) +
                Pool(pool).positionValue(
                    -1200,
                    vm.envAddress('DEPLOYER_ADDRESS')
                )
        );

        vm.stopPrank();
    }
}
