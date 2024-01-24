pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import '../src/chainlink/PriceConsumer.sol';

import '../src/test/MockERC20.sol';

import '../src/test/MockOracle.sol';

import 'forge-std/Test.sol';

address constant STIP_BTC = 0x6A64736b2c455b54B02De4717551Dc7EdEd9154A;
address constant FLIP_BTC = 0x5E70A1145005D10CaA603E3f033BEE9dfF13f8Be;
address constant STIP_ETH = 0x868E4F5Ab8C7049B01e3bf0628a0CAc88b0570b0;

contract PoolGoerli is Test {
    PoolFactory public factory;
    address mockERC20;
    MockOracle mockOracle = new MockOracle();

    Pool stipETH;
    Pool stipBTC;
    Pool flipBTC;

    function setUp() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'));
        vm.selectFork(goerliFork);
        // stipETH = Pool(STIP_ETH);
        stipBTC = Pool(STIP_BTC);
        flipBTC = Pool(FLIP_BTC);
        // ERC1967(payable(STIP_ETH)).upgradeTo(address(new Pool()));
        ERC1967(payable(STIP_BTC)).upgradeTo(address(new Pool()));
        ERC1967(payable(FLIP_BTC)).upgradeTo(address(new Pool()));
        // vm.stopPrank();
        // mockOracle.setPrice(1 ether);
        deal(vm.envAddress('DEPLOYER_ADDRESS'), 100 ether);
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

    function testClean() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        // flipBTC.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

        uint balance = flipBTC.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'));
        console.log(balance);
        uint8 decimals = 8;

        console.log(10 ** decimals);
        console.log('bal', address(flipBTC).balance);

        // flipBTC.previewExit(0);

        flipBTC.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

        console.log('bal', address(flipBTC).balance);

        vm.stopPrank();
    }
}
