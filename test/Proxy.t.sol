pragma solidity ^0.8.0;

import 'forge-std/Test.sol';

import '../src/ERC1967.sol';
import '../src/PoolFactory.sol';
import '../src/test/MockERC20.sol';
import '../src/chainlink/PriceConsumer.sol';

contract Dummy {
    function dumb() public pure returns (string memory) {
        return 'dumb';
    }

    function getPrice() public pure returns (uint) {
        return 100;
    }
}

// contract UUPSDummy is UUPSUpgradeable {
//     function dumb() public pure returns (string memory) {
//         return 'dumb';
//     }

//     function _authorizeUpgrade(address) internal override {}
// }

contract ProxyTest is Test {
    function setUp() public {
        uint forked = vm.createFork(vm.envString('RPC_GOERLI'));
        vm.selectFork(forked);
    }

    function testProxy() public {
        // create the factory
        PoolFactory factory = new PoolFactory();

        MockERC20 mockERC20 = new MockERC20('TST');

        PriceConsumer btcConsumer = new PriceConsumer(
            0xA39434A63A52E749F02807ae27335515BA4b07F7,
            100, // 1%
            [8, 0, 0, 0, 0, 0, 0, 0]
        );

        address long = factory.createSynth(
            btcConsumer,
            1,
            'BTC',
            'BTC',
            50,
            true,
            IOracleView.Leverage.NONE
        );

        // check that before upgrade, calling dummy will revert
        Dummy dummy = Dummy(long);
        vm.expectRevert();
        dummy.dumb();

        // and show that lastUpdate on the pool implementation will return
        Pool(long).getPrice();

        Dummy dummyImplementation = new Dummy();

        ERC1967(payable(long)).upgradeTo(address(dummyImplementation));

        //change the implementation
        // factory.setPoolImplementation(address(new Dummy()));
        // vm.expectRevert();
        uint price = Pool(long).getPrice();

        console.log('price', price);

        // string memory price = dummy.getPrice();

        // query dumb on the long pool
        string memory result = dummy.dumb();
        price = dummy.getPrice();

        console.log('result', result, price);

        // console.log(result);
    }
}
