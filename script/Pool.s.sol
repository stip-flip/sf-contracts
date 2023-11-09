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
    // Pool public pool;
    address mockERC20;
    PriceConsumer mockOracle;

    function fillMarket(address pool) public {
        if (MockERC20(mockERC20).balanceOf(msg.sender) < 1_000_000 ether) {
            MockERC20(mockERC20).mintFor(1_000_000 ether);
        }
        MockERC20(mockERC20).approve(pool, type(uint).max);
        // fill the market
        Pool(pool).mint(msg.sender, -1200, 1200, 500_000 ether);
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

        address pool = factory.createPool(mockERC20, btcConsumer, 'BTC', true);
        // deposit some initial liquidities in the pool
        fillMarket(pool);

        // have a price consumer of ETH/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // ETH/USD price feed
        PriceConsumer ethConsumer = new PriceConsumer(
            0xD4a33860578De61DBAbDc8BFdb98FD742fA7028e,
            100, // 1%
            8
        );

        pool = factory.createPool(mockERC20, ethConsumer, 'ETH', true);

        vm.writeLine(path, 'POOL_FACTORY: ');
        vm.writeLine(path, addressToString(address(factory)));
        // deposit some initial liquidities in the pool
        fillMarket(pool);

        vm.stopBroadcast();
    }
}

address constant STEEP_BTC = 0x10a218FA2AaCa6bcaC70B6aF60A00479d4c6f2D4;
address constant STEEP_ETH = 0xA0D3948200c6e24a67971eB58BCd76e190519F0a;

contract UpgradeScript is Script {
    function run() public {
        vm.startBroadcast();
        // deploy a new pool implementation
        Pool pool = new Pool();

        ERC1967(payable(STEEP_ETH)).upgradeTo(address(pool));
        ERC1967(payable(STEEP_BTC)).upgradeTo(address(pool));

        vm.stopBroadcast();
    }
}
