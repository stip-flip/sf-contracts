pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import '../src/chainlink/PriceConsumer.sol';

import '../src/test/MockERC20.sol';

import '../src/test/MockOracle.sol';

import 'forge-std/Test.sol';

address constant STIP_BTC = 0x876423AED96C2139573F0E0160deC04E2c449B68;
address constant STIP_ETH = 0x868E4F5Ab8C7049B01e3bf0628a0CAc88b0570b0;

contract PoolGoerli is Test {
    PoolFactory public factory;
    address mockERC20;
    MockOracle mockOracle = new MockOracle();

    Pool stipETH;
    Pool stipBTC;

    function setUp() public {
        // vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        // uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'), 10321632);
        // vm.selectFork(goerliFork);
        // stipETH = Pool(STIP_ETH);
        // stipBTC = Pool(STIP_BTC);
        // ERC1967(payable(STIP_ETH)).upgradeTo(address(new Pool()));
        // ERC1967(payable(STIP_BTC)).upgradeTo(address(new Pool()));
        // vm.stopPrank();
        mockOracle.setPrice(1 ether);
        deal(vm.envAddress('DEPLOYER_ADDRESS'), 100 ether);
    }

    function getSlot0(Pool pool) public view returns (IPoolState.Slot0 memory) {
        (uint128 pnl, uint96 totalLiquidities) = pool.slot0();
        return IPoolState.Slot0(pnl, totalLiquidities);
    }

    function getSlot1(Pool pool) public view returns (IPoolState.Slot1 memory) {
        (
            uint128 liquidityPerTickX24,
            int24 tick,
            int24 leftMostInitializedTick,
            int24 rightMostInitializedTick
        ) = pool.slot1();
        return
            IPoolState.Slot1(
                liquidityPerTickX24,
                tick,
                leftMostInitializedTick,
                rightMostInitializedTick
            );
    }

    function getSlot2(Pool pool) public view returns (IPoolState.Slot2 memory) {
        (
            uint96 traderLiquidities,
            uint64 lastUpdate,
            uint64 lastPrice,
            bool unlocked
        ) = pool.slot2();
        return
            IPoolState.Slot2(
                traderLiquidities,
                lastUpdate,
                lastPrice,
                unlocked
            );
    }

    // function testLive() public {
    //     vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

    //     // int24 tick = -1200;

    //     // (uint96 liquidity, uint128 sharesRatio) = stipETH.positions(
    //     //     keccak256(abi.encodePacked(vm.envAddress('DEPLOYER_ADDRESS'), tick))
    //     // );

    //     // console.log('liquidity', liquidity);
    //     // console.log('sr', sharesRatio);

    //     // stipETH.mint{value: 2 ether}(vm.envAddress('DEPLOYER_ADDRESS'), tick);

    //     // (liquidity, sharesRatio) = stipETH.positions(
    //     //     keccak256(abi.encodePacked(vm.envAddress('DEPLOYER_ADDRESS'), tick))
    //     // );

    //     // (int swapOut, uint96 feeAmount, int80 frAfter) = stipETH.previewEnter(
    //     //     3 ether
    //     // );

    //     stipETH.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

    //     // console.log(getSlot0(stipETH).totalLiquidities);

    //     // (uint96 liquidityMoved, uint feeAmount, uint oracleSwapFees) = stipETH
    //     //     .enter(
    //     //         2 ether,
    //     //         604462000000000000000000,
    //     //         vm.envAddress('DEPLOYER_ADDRESS')
    //     //     );

    //     // (liquidityMoved, feeAmount, oracleSwapFees) = stipBTC.enter(
    //     //     2 ether,
    //     //     604462000000000000000000,
    //     //     vm.envAddress('DEPLOYER_ADDRESS')
    //     // );

    //     // stipETH.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

    //     // console.log('liquidityMoved', liquidityMoved);

    //     vm.stopPrank();
    // }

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
        mockOracle.setPrice(1.1 ether);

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
        mockOracle.setPrice(1.1 ether);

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
        PriceConsumer btcConsumer = new PriceConsumer(
            0xA39434A63A52E749F02807ae27335515BA4b07F7,
            100, // 1%
            8
        );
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
        mockOracle.setPrice(1.1 ether);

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
