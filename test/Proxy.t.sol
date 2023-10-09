pragma solidity ^0.8.0;

import 'forge-std/Test.sol';
import '../src/PoolFactory.sol';
import '../src/test/MockERC20.sol';
import '../src/chainlink/PriceConsumer.sol';

import '@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol';

contract Dummy {
    function dumb() public pure returns (string memory) {
        return 'dumb';
    }

    function getPrice() public pure returns (string memory) {
        return 'price';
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
            8
        );
        (address short, address long) = factory.createMarket(
            address(mockERC20),
            btcConsumer,
            'BTC'
        );

        // check that before upgrade, calling dummy will revert
        // Dummy dummy = Dummy(long);
        // vm.expectRevert();
        // dummy.dumb();

        // and show that lastUpdate on the pool implementation will return
        Pool(long).getPrice();
        console.log('hey');

        //change the implementation
        // factory.setPoolImplementation(address(new Dummy()));

        // Pool(long).getPrice();

        // string memory price = dummy.getPrice();

        // query dumb on the long pool
        // Dummy dummy = Dummy(long);
        // string memory result = dummy.dumb();

        // console.log(result);
    }
}
