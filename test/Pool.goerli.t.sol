pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import 'forge-std/Test.sol';

address constant FLIP_ETH = 0xf3C485A1F735d6Cf564829f6993CC9099e216430;
address constant STUP_ETH = 0x1e2c1b2935d4D179F21A3Bd0274e873216c6da25;

address constant FLIP_BTC = 0xB35EF04e113eB0F7788C54e6550A7c3b9cEc9C74;
address constant STUP_BTC = 0x6cBa223Bc99488bdd40c50939e24602C6D2dd26B;

contract PoolGoerli is Test {
    function setUp() public {
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'));
        vm.selectFork(goerliFork);
        // create a new pool implementation
        // Pool pool = new Pool();
        PoolFactory factory = PoolFactory(vm.envAddress('POOL_FACTORY'));

        factory.setPoolImplementation(address(new Pool()));
    }

    function testLive() public {
        PoolFactory factory = PoolFactory(vm.envAddress('POOL_FACTORY'));

        factory.setPoolImplementation(address(new Pool()));
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        Pool stupEth = Pool(STUP_ETH);

        console.log(msg.sender, vm.envAddress('DEPLOYER_ADDRESS'));

        (
            uint liquidityMoved,
            uint feeAmount,
            int160 frAfter,
            int pnlBefore
        ) = stupEth.previewExit(
                stupEth.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'))
            );

        console.log(liquidityMoved, feeAmount);

        // console.logInt(pnlBefore);

        uint totalLiquiditiesBefore = stupEth.totalLiquidities();

        // if an LP remove liquidities, the trader pnl should be left untouched
        // the sharesValue should not change either
        stupEth.burn(-1200, 1200, 100_000 ether);

        uint totalLiquiditiesAfter = stupEth.totalLiquidities();

        console.log(totalLiquiditiesBefore, totalLiquiditiesAfter);

        (, , , int pnlAfter) = stupEth.previewExit(
            stupEth.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'))
        );

        console.logInt(pnlBefore);
        console.logInt(pnlAfter);

        vm.stopPrank();
    }
}
