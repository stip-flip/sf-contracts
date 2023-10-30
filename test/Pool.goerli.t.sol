pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import '../src/chainlink/PriceConsumer.sol';

import '../src/test/MockERC20.sol';

import 'forge-std/Test.sol';

address constant FLIP_ETH = 0x81cd0010dFaB6f6697Fa6981E28816B8386665B1;
address constant STUP_ETH = 0x3deee607Ba2d1377368F0B2adB122956e43A7F28;

address constant FLIP_BTC = 0x70c611DDf363916DBD9E7D034dd40cdA8F5781A8;
address constant STUP_BTC = 0x31427B8302f68553559Dc5DAb7B5Ca4B7B42CEA9;

contract PoolGoerli is Test {
    PoolFactory public factory;
    Pool public pool;
    address mockERC20;
    PriceConsumer mockOracle;

    function setUp() public {
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'));
        vm.selectFork(goerliFork);
        // create a new pool implementation
        // Pool pool = new Pool();
    }

    function fillMarket(address short, address long) public {
        if (MockERC20(mockERC20).balanceOf(msg.sender) < 1_000_000 ether) {
            MockERC20(mockERC20).mintFor(1_000_000 ether);
        }
        MockERC20(mockERC20).approve(short, type(uint).max);
        MockERC20(mockERC20).approve(long, type(uint).max);
        // fill the market
        Pool(short).mint(msg.sender, -1200, 1200, 500_000 ether);
        Pool(long).mint(msg.sender, -1200, 1200, 500_000 ether);
    }

    function testLive() public {
        // factory.setPoolImplementation(address(new Pool()));
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

        Pool flipBTC = Pool(FLIP_BTC);
        Pool stupBTC = Pool(STUP_BTC);

        ERC1967(payable(FLIP_BTC)).upgradeTo(address(new Pool()));
        ERC1967(payable(STUP_BTC)).upgradeTo(address(new Pool()));

        console.log(
            'balance: ',
            stupBTC.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'))
        );

        (int swapOut, uint96 feeAmount, int80 frAfter) = stupBTC.previewEnter(
            -292021067748433758
        );

        console.logInt(frAfter);

        vm.stopPrank();
    }
}
