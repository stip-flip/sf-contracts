pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import '../src/chainlink/PriceConsumer.sol';

import '../src/test/MockERC20.sol';

import 'forge-std/Test.sol';

address constant STIP_BTC = 0x357169d2cC9E30fe1C89b9A36c00935e49B30a67;
address constant STIP_ETH = 0x870b33f44C69E765EEf7a810eC5BC088140DfB4e;

contract PoolGoerli is Test {
    PoolFactory public factory;
    address mockERC20;
    PriceConsumer mockOracle;

    Pool stipETH;
    Pool stipBTC;

    function setUp() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'), 10321355);
        vm.selectFork(goerliFork);
        stipETH = Pool(STIP_ETH);
        stipBTC = Pool(STIP_BTC);
        ERC1967(payable(STIP_ETH)).upgradeTo(address(new Pool()));
        ERC1967(payable(STIP_BTC)).upgradeTo(address(new Pool()));
        vm.stopPrank();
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

    function testLive() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

        // int24 tick = -1200;

        // (uint96 liquidity, uint128 sharesRatio) = stipETH.positions(
        //     keccak256(abi.encodePacked(vm.envAddress('DEPLOYER_ADDRESS'), tick))
        // );

        // console.log('liquidity', liquidity);
        // console.log('sr', sharesRatio);

        // stipETH.mint{value: 2 ether}(vm.envAddress('DEPLOYER_ADDRESS'), tick);

        // (liquidity, sharesRatio) = stipETH.positions(
        //     keccak256(abi.encodePacked(vm.envAddress('DEPLOYER_ADDRESS'), tick))
        // );

        // (int swapOut, uint96 feeAmount, int80 frAfter) = stipETH.previewEnter(
        //     3 ether
        // );

        // stipETH.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

        // console.log(getSlot0(stipETH).totalLiquidities);

        (uint96 liquidityMoved, uint feeAmount, uint oracleSwapFees) = stipETH
            .enter(
                2 ether,
                604462000000000000000000,
                vm.envAddress('DEPLOYER_ADDRESS')
            );

        (liquidityMoved, feeAmount, oracleSwapFees) = stipBTC.enter(
            2 ether,
            604462000000000000000000,
            vm.envAddress('DEPLOYER_ADDRESS')
        );

        // stipETH.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

        // console.log('liquidityMoved', liquidityMoved);

        vm.stopPrank();
    }

    // function testClean() public {
    //     vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
    //     factory = new PoolFactory();

    //     // have a price consumer of BTC/USD
    //     // https://docs.chain.link/data-feeds/price-feeds/addresses
    //     // BTC/USD price feed
    //     PriceConsumer btcConsumer = new PriceConsumer(
    //         0xA39434A63A52E749F02807ae27335515BA4b07F7,
    //         100, // 1%
    //         8
    //     );

    //     address pool = factory.createPool(btcConsumer, 1, 'BTC', 50, true);
    //     // deposit some initial liquidities in the pool
    //     Pool(pool).mint{value: 2 ether}(
    //         vm.envAddress('DEPLOYER_ADDRESS'),
    //         -1200
    //     );

    //     console.log('ok');

    //     Pool(pool).enter{value: 1 ether}(
    //         1 ether,
    //         1200 * 1e18,
    //         vm.envAddress('DEPLOYER_ADDRESS')
    //     );

    //     console.log('pool balance 0:', pool.balance);

    //     console.log(
    //         'position value: ',
    //         Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS'))
    //     );

    //     Pool(pool).burn(-1200, 1 ether, vm.envAddress('DEPLOYER_ADDRESS'));

    //     console.log('pool balance 1:', pool.balance);
    //     console.log(
    //         'position value: ',
    //         Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS'))
    //     );

    //     Pool(pool).exit(0.5 ether, vm.envAddress('DEPLOYER_ADDRESS'));

    //     console.log('pool balance 2:', pool.balance);
    //     console.log('ttl', getSlot0(Pool(pool)).totalLiquidities);
    //     console.log(
    //         'position value: ',
    //         Pool(pool).positionValue(-1200, vm.envAddress('DEPLOYER_ADDRESS'))
    //     );
    //     // int pnl = Pool(pool).positionPnL(
    //     //     -1200,
    //     //     1200,
    //     //     vm.envAddress('DEPLOYER_ADDRESS')
    //     // );

    //     // console.logInt(pnl);

    //     // uint balanceBefore = (vm.envAddress('DEPLOYER_ADDRESS').balance);

    //     // Pool(pool).burn(
    //     //     -1200,
    //     //     1200,
    //     //     1 ether,
    //     //     vm.envAddress('DEPLOYER_ADDRESS')
    //     // );

    //     vm.stopPrank();
    // }
}
