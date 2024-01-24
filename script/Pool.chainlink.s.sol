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
        Pool(pool).mint{value: 2 ether}(msg.sender, -1200);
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
            [8, 0, 0, 0, 0, 0, 0, 0]
        );

        address long = factory.createPool(btcConsumer, 0, 'BTC', 50, true);
        address short = factory.createPool(btcConsumer, 0, 'BTC', 50, false);
        // deposit some initial liquidities in the pool
        fillMarket(long);
        fillMarket(short);

        vm.writeLine(path, 'STIP_BTC: ');
        vm.writeLine(path, addressToString(address(long)));

        vm.writeLine(path, 'FLIP_BTC: ');
        vm.writeLine(path, addressToString(address(short)));

        // have a price consumer of ETH/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // ETH/USD price feed
        PriceConsumer ethConsumer = new PriceConsumer(
            0xD4a33860578De61DBAbDc8BFdb98FD742fA7028e,
            100, // 1%
            [8, 0, 0, 0, 0, 0, 0, 0]
        );

        long = factory.createPool(ethConsumer, 0, 'ETH', 50, true);
        short = factory.createPool(ethConsumer, 0, 'ETH', 50, false);
        // deposit some initial liquidities in the pool
        fillMarket(long);
        fillMarket(short);

        vm.writeLine(path, 'STIP_ETH: ');
        vm.writeLine(path, addressToString(address(long)));

        vm.writeLine(path, 'FLIP_ETH: ');
        vm.writeLine(path, addressToString(address(short)));

        vm.stopBroadcast();
    }
}

address constant STIP_BTC = 0x357169d2cC9E30fe1C89b9A36c00935e49B30a67;
address constant FLIP_BTC = 0x5E70A1145005D10CaA603E3f033BEE9dfF13f8Be;
address constant STIP_ETH = 0x870b33f44C69E765EEf7a810eC5BC088140DfB4e;

contract UpgradeScript is Script {
    function run() public {
        vm.startBroadcast();
        // deploy a new pool implementation
        Pool pool = new Pool();

        // ERC1967(payable(STIP_ETH)).upgradeTo(address(pool));
        // console.log(STIP_ETH);
        ERC1967(payable(FLIP_BTC)).upgradeTo(address(pool));

        vm.stopBroadcast();
    }
}
