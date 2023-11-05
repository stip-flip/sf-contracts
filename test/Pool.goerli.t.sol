pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import '../src/chainlink/PriceConsumer.sol';

import '../src/test/MockERC20.sol';

import 'forge-std/Test.sol';

address constant STEEP_BTC = 0xb96b763514a7e4a2a9410A75DeB09bB6EB7d3f5E;
address constant STEEP_ETH = 0x4e411752f571838243B8E38c1957B968B3aa37cD;

contract PoolGoerli is Test {
    PoolFactory public factory;
    address mockERC20;
    PriceConsumer mockOracle;

    function setUp() public {
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'), 9990422);
        vm.selectFork(goerliFork);
        // create a new pool implementation
        // Pool pool = new Pool();
    }

    function getSlot0(Pool pool) public view returns (IPoolState.Slot0 memory) {
        (int80 fr, int80 pnl, uint96 totalLiquidities) = pool.slot0();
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

    function testLive() public {
        // factory.setPoolImplementation(address(new Pool()));
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

        Pool steepETH = Pool(STEEP_ETH);
        Pool steepBTC = Pool(STEEP_BTC);

        ERC1967(payable(STEEP_ETH)).upgradeTo(address(new Pool()));
        ERC1967(payable(STEEP_BTC)).upgradeTo(address(new Pool()));

        console.log(steepETH.balanceOf(vm.envAddress('DEPLOYER_ADDRESS')));

        (uint96 lm, uint feeAmount) = steepETH.enter(
            10000 ether,
            10000 ether,
            604462000000000000000000,
            vm.envAddress('DEPLOYER_ADDRESS')
        );

        console.log(feeAmount);
        console.log('position pnl');
        console.logInt(
            steepETH.positionPnL(-1200, 1200, vm.envAddress('DEPLOYER_ADDRESS'))
        );
        console.logInt(getSlot0(steepETH).fr);
        console.log(getSlot0(steepETH).totalLiquidities);
        console.log(getSlot2(steepETH).traderLiquidities);
        // steepETH.exit(5229000000000000000, vm.envAddress('DEPLOYER_ADDRESS'));

        // steepETH.mint(
        //     vm.envAddress('DEPLOYER_ADDRESS'),
        //     -980,
        //     -930,
        //     10_000 ether
        // );

        vm.stopPrank();
    }
}
