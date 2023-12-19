pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import '../src/chainlink/PriceConsumer.sol';

import '../src/test/MockERC20.sol';

import 'forge-std/Test.sol';

address constant STIP_BTC = 0x714f6545CD0Cff3cBdD5d104c871fE19C275063c;
address constant STIP_ETH = 0xB755ea1DBBa3998bd35Ddc8D257dBD3b3d207B87;

contract PoolGoerli is Test {
    PoolFactory public factory;
    address mockERC20;
    PriceConsumer mockOracle;

    Pool stipETH;
    Pool stipBTC;

    function setUp() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'), 10201624);
        vm.selectFork(goerliFork);
        stipETH = Pool(STIP_ETH);
        stipBTC = Pool(STIP_BTC);
        ERC1967(payable(STIP_ETH)).upgradeTo(address(new Pool()));
        ERC1967(payable(STIP_BTC)).upgradeTo(address(new Pool()));
        vm.stopPrank();
    }

    function getSlot0(Pool pool) public view returns (IPoolState.Slot0 memory) {
        (int80 fr, uint128 pnl, uint96 totalLiquidities) = pool.slot0();
        return IPoolState.Slot0(fr, pnl, totalLiquidities);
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

    //     // stipETH.burn(
    //     //     -1200,
    //     //     1200,
    //     //     997734834403844085,
    //     //     vm.envAddress('DEPLOYER_ADDRESS')
    //     // );

    //     stipETH.mint{value: 5 ether}(
    //         vm.envAddress('DEPLOYER_ADDRESS'),
    //         -1200,
    //         1200
    //     );
    //     revert('ok');
    //     // stipETH.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

    //     // deposit some initial liquidities in the pool
    //     stipETH.enter{value: 2 ether}(
    //         2 ether,
    //         1200 * 1e18,
    //         vm.envAddress('DEPLOYER_ADDRESS')
    //     );

    //     vm.stopPrank();
    // }

    function testClean() public {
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

        address pool = factory.createPool(btcConsumer, 1, 'BTC', 50, true);
        // deposit some initial liquidities in the pool
        Pool(pool).mint{value: 2 ether}(
            vm.envAddress('DEPLOYER_ADDRESS'),
            -1200,
            1200
        );

        Pool(pool).enter{value: 1 ether}(
            1 ether,
            1200 * 1e18,
            vm.envAddress('DEPLOYER_ADDRESS')
        );

        console.log('pool balance 0:', pool.balance);

        console.log(
            'position value: ',
            Pool(pool).positionValue(
                -1200,
                1200,
                vm.envAddress('DEPLOYER_ADDRESS')
            )
        );

        // Pool(pool).burn(
        //     -1200,
        //     1200,
        //     1 ether,
        //     vm.envAddress('DEPLOYER_ADDRESS')
        // );

        // console.log('pool balance 1:', pool.balance);
        // console.log(
        //     'position value: ',
        //     Pool(pool).positionValue(
        //         -1200,
        //         1200,
        //         vm.envAddress('DEPLOYER_ADDRESS')
        //     )
        // );

        Pool(pool).exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

        console.log('pool balance 2:', pool.balance);
        console.log(
            'position value: ',
            Pool(pool).positionValue(
                -1200,
                1200,
                vm.envAddress('DEPLOYER_ADDRESS')
            )
        );
        // int pnl = Pool(pool).positionPnL(
        //     -1200,
        //     1200,
        //     vm.envAddress('DEPLOYER_ADDRESS')
        // );

        // console.logInt(pnl);

        // uint balanceBefore = (vm.envAddress('DEPLOYER_ADDRESS').balance);

        // Pool(pool).burn(
        //     -1200,
        //     1200,
        //     1 ether,
        //     vm.envAddress('DEPLOYER_ADDRESS')
        // );

        vm.stopPrank();
    }
}
