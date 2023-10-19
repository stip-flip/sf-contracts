pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import 'forge-std/Test.sol';

address constant FLIP_ETH = 0xAF2C343C94c555B36442eBbf06BB7fA486BB0c94;
address constant STUP_ETH = 0xf6B0538afeD1d0A6d39332E6F79Fa13506a50455;

address constant FLIP_BTC = 0x99A8F4CB6D07A37613269498D4bF78E309dE0477;
address constant STUP_BTC = 0x8Df93D5a1f373b4cFC2c85097b9C99bF93034a6A;

contract PoolGoerli is Test {
    function setUp() public {
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'), 9875940);
        vm.selectFork(goerliFork);
        // create a new pool implementation
        // Pool pool = new Pool();
    }

    function testLive() public {
        // factory.setPoolImplementation(address(new Pool()));
        vm.startPrank(vm.envAddress('USER_ADDRESS'));
        Pool flipBTC = Pool(FLIP_BTC);
        Pool stupETH = Pool(STUP_ETH);

        ERC1967(payable(FLIP_BTC)).upgradeTo(address(new Pool()));
        ERC1967(payable(STUP_ETH)).upgradeTo(address(new Pool()));

        console.log(
            'balance: ',
            stupETH.balanceOf(vm.envAddress('USER_ADDRESS'))
        );

        console.log(stupETH.totalLiquidities() / 1e18);
        console.log(stupETH.traderLiquidities() / 1e18);

        (
            uint liquidityMoved,
            uint feeAmount,
            uint shares,
            int160 frAfter
        ) = stupETH.previewEnter(
                10000 ether,
                40000 ether,
                887000000000000000000000
            );

        console.log('after previewEnter');
        console.log('liquidityMoved: ', liquidityMoved);
        console.log('feeAmount: ', feeAmount);
        console.log('shares: ', shares);

        (liquidityMoved, feeAmount) = stupETH.enter(
            10000 ether,
            40000 ether,
            887000000000000000000000,
            vm.envAddress('USER_ADDRESS')
        );

        console.log('after enter');
        console.log(stupETH.totalLiquidities() / 1e18);
        console.log(stupETH.traderLiquidities() / 1e18);
        console.log('liquidityMoved: ', liquidityMoved);
        console.log('feeAmount: ', feeAmount);
        console.log(
            'shares: ',
            stupETH.balanceOf(vm.envAddress('USER_ADDRESS'))
        );
        // console.logInt(frAfter);

        vm.stopPrank();
    }
}
