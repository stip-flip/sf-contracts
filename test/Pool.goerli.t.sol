pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import 'forge-std/Test.sol';

address constant FLIP_ETH = 0x7D04A2167718128c21e4fe627647d29C2f5Ca1bF;
address constant STUP_ETH = 0xA94EeB310B15740a57aDae6fb1cc4cCc8C60eD60;

address constant FLIP_BTC = 0x4c8B5fcCD97793507ee25BC98B86c6Cd9e0D8654;
address constant STUP_BTC = 0x26A808F70Faf39b8De2f97E3c9644ab76f90C40D;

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

        // factory.setPoolImplementation(address(new Pool()));
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        Pool stupEth = Pool(STUP_ETH);

        ERC1967(payable(STUP_ETH)).upgradeTo(address(new Pool()));

        console.log(msg.sender, vm.envAddress('DEPLOYER_ADDRESS'));

        (
            uint liquidityMoved,
            uint feeAmount,
            int160 frAfter,
            int pnlBefore
        ) = stupEth.previewExit(
                stupEth.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'))
            );

        // if an LP remove liquidities, the trader pnl should be left untouched
        // the sharesValue should not change either
        stupEth.burn(-1200, 1200, 100_000 ether);

        (, , , int pnlAfter) = stupEth.previewExit(
            stupEth.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'))
        );

        console.logInt(pnlBefore);
        console.logInt(pnlAfter);

        vm.stopPrank();
    }
}
