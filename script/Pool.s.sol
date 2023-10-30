// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.6;

import '../src/PoolFactory.sol';
import '../src/Pool.sol';
import '../src/test/MockERC20.sol';
import '../src/chainlink/PriceConsumer.sol';
import './lib/Strings.sol';
import 'forge-std/Script.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

contract PoolScript is Script {
    PoolFactory public factory;
    Pool public pool;
    address mockERC20;
    PriceConsumer mockOracle;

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

    function run() public {
        string memory path = './addresses/5/pool';
        vm.startBroadcast();
        factory = new PoolFactory();
        mockERC20 = vm.envAddress('MOCKERC20');

        // have a price consumer of BTC/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // BTC/USD price feed
        PriceConsumer btcConsumer = new PriceConsumer(
            0xA39434A63A52E749F02807ae27335515BA4b07F7,
            100, // 1%
            8
        );

        (address short, address long) = factory.createMarket(
            mockERC20,
            btcConsumer,
            'BTC'
        );
        // deposit some initial liquidities in the pool
        fillMarket(short, long);

        // have a price consumer of ETH/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // ETH/USD price feed
        PriceConsumer ethConsumer = new PriceConsumer(
            0xD4a33860578De61DBAbDc8BFdb98FD742fA7028e,
            100, // 1%
            8
        );

        (short, long) = factory.createMarket(mockERC20, ethConsumer, 'ETH');

        vm.writeLine(path, 'POOL_FACTORY: ');
        vm.writeLine(path, addressToString(address(factory)));
        // deposit some initial liquidities in the pool
        fillMarket(short, long);

        vm.stopBroadcast();
    }
}

address constant FLIP_ETH = 0x81cd0010dFaB6f6697Fa6981E28816B8386665B1;
address constant STUP_ETH = 0x3deee607Ba2d1377368F0B2adB122956e43A7F28;

address constant FLIP_BTC = 0x70c611DDf363916DBD9E7D034dd40cdA8F5781A8;
address constant STUP_BTC = 0x31427B8302f68553559Dc5DAb7B5Ca4B7B42CEA9;

contract UpgradeScript is Script {
    function run() public {
        vm.startBroadcast();
        // deploy a new pool implementation
        Pool pool = new Pool();

        ERC1967(payable(FLIP_ETH)).upgradeTo(address(pool));
        ERC1967(payable(STUP_ETH)).upgradeTo(address(pool));

        ERC1967(payable(FLIP_BTC)).upgradeTo(address(pool));
        ERC1967(payable(STUP_BTC)).upgradeTo(address(pool));

        vm.stopBroadcast();
    }
}
