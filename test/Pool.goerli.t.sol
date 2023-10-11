pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import 'forge-std/Test.sol';

address constant FLIP_ETH = 0x7D04A2167718128c21e4fe627647d29C2f5Ca1bF;
address constant STUP_ETH = 0xA94EeB310B15740a57aDae6fb1cc4cCc8C60eD60;

address constant FLIP_BTC = 0x29f31f92F649E47FEC5edB0d178Da3CDe59adF43;
address constant STUP_BTC = 0x26A808F70Faf39b8De2f97E3c9644ab76f90C40D;

contract PoolGoerli is Test {
    function setUp() public {
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'), 9847675);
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
            10000 ether,
            20000 ether,
            887000000000000,
            vm.envAddress('DEPLOYER_ADDRESS')
        );

        (
            uint liquidityMoved,
            uint feeAmount,
            int160 frAfter,
            int pnl_
        ) = flipBTC.previewExit(
                flipBTC.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'))
            );

        console.log(liquidityMoved, feeAmount);

        console.logInt(frAfter);
        console.logInt(pnl_);

        vm.stopPrank();
    }
}
