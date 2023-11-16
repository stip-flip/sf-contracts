pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import '../src/chainlink/PriceConsumer.sol';

import '../src/test/MockERC20.sol';

import 'forge-std/Test.sol';

address constant STEEP_BTC = 0x422423B2Cca2f6007995F52Bbac19B3C56446735;
address constant STEEP_ETH = 0x4FE9e1Aecce84c4B7B7F55777b9f264e971672CB;

contract PoolGoerli is Test {
    PoolFactory public factory;
    address mockERC20;
    PriceConsumer mockOracle;

    Pool steepETH;
    Pool steepBTC;

    function setUp() public {
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'), 10015505);
        vm.selectFork(goerliFork);

        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        steepETH = Pool(STEEP_ETH);
        steepBTC = Pool(STEEP_BTC);

        ERC1967(payable(STEEP_ETH)).upgradeTo(address(new Pool()));
        ERC1967(payable(STEEP_BTC)).upgradeTo(address(new Pool()));

        vm.stopPrank();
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
        vm.prank(vm.envAddress('DEPLOYER_ADDRESS'));
        // steepBTC.enter(
        //     37000 ether,
        //     37000 ether,
        //     604462 * 1e18,
        //     vm.envAddress('DEPLOYER_ADDRESS')
        // );

        steepBTC.positionPnL(
            -2000,
            -1650,
            0x62310C887d21bAc7e3E3F7c080e5b517f495c1f5
        );
    }
}
