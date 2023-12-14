// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.6;

import '../src/PoolFactory.sol';
import '../src/Pool.sol';
import '../src/chainlink/PriceConsumer.sol';
import './lib/Strings.sol';
import 'forge-std/Script.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

contract PoolScript is Script {
    PoolFactory public factory;
    // Pool public pool;
    PriceConsumer mockOracle;

    function fillMarket(address pool) public {
        // fill the market
        Pool(pool).mint{value: 5 ether}(msg.sender, -1200, 1200);
    }

    function run() public {
        string memory path = './addresses/5/pool';
        vm.startBroadcast();
        factory = new PoolFactory();

        vm.writeLine(path, 'POOL_FACTORY: ');
        vm.writeLine(path, addressToString(address(factory)));

        // have a price consumer of BTC/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // BTC/USD price feed
        PriceConsumer btcConsumer = new PriceConsumer(
            0xA39434A63A52E749F02807ae27335515BA4b07F7,
            100, // 1%
            8
        );

        address pool = factory.createPool(btcConsumer, 1, 'BTC', 50, true);
        // deposit some initial liquidities in the pool
        fillMarket(pool);

        vm.writeLine(path, 'BTC_POOL: ');
        vm.writeLine(path, addressToString(address(pool)));

        // have a price consumer of ETH/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // ETH/USD price feed
        PriceConsumer ethConsumer = new PriceConsumer(
            0xD4a33860578De61DBAbDc8BFdb98FD742fA7028e,
            100, // 1%
            8
        );

        pool = factory.createPool(ethConsumer, 1, 'ETH', 50, true);
        // deposit some initial liquidities in the pool
        fillMarket(pool);

        vm.writeLine(path, 'ETH_POOL: ');
        vm.writeLine(path, addressToString(address(pool)));

        vm.stopBroadcast();
    }
}

address constant STIP_BTC = 0x714f6545CD0Cff3cBdD5d104c871fE19C275063c;
address constant STIP_ETH = 0xB755ea1DBBa3998bd35Ddc8D257dBD3b3d207B87;

contract UpgradeScript is Script {
    function run() public {
        vm.startBroadcast();
        // deploy a new pool implementation
        Pool pool = new Pool();

        ERC1967(payable(STIP_ETH)).upgradeTo(address(pool));
        ERC1967(payable(STIP_BTC)).upgradeTo(address(pool));

        vm.stopBroadcast();
    }
}
