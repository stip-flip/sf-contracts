pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import 'forge-std/Test.sol';

address constant FLIP_ETH = 0x9287BA9716Aaa17c194aa31C1079833FfD231Dd6;
address constant STUP_ETH = 0x9b7FDde330Ab04d138210b0eA47a332Ef4a63424;

address constant FLIP_BTC = 0x24b6EF531575f8946B6E1560D202222d18b24eca;
address constant STUP_BTC = 0x17334ce221702C27A40fe2c749198FD8AF0Fe1A9;

contract PoolGoerli is Test {
    function setUp() public {
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'), 9848082);
        vm.selectFork(goerliFork);
        // create a new pool implementation
        // Pool pool = new Pool();
    }

    function testLive() public {
        // factory.setPoolImplementation(address(new Pool()));
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        Pool flipBTC = Pool(FLIP_BTC);

        ERC1967(payable(FLIP_BTC)).upgradeTo(address(new Pool()));

        console.log(
            'balance: ',
            flipBTC.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'))
        );

        flipBTC.enter(
            20000 ether,
            20000 ether,
            887000000000000,
            vm.envAddress('DEPLOYER_ADDRESS')
        );

        int pnl_ = flipBTC.positionPnL(
            -1200,
            1200,
            vm.envAddress('DEPLOYER_ADDRESS')
        );
        console.log('pnl');
        console.logInt(pnl_);

        vm.stopPrank();
    }
}
