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
        Pool(pool).mint{value: 2 ether}(-1200, msg.sender);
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

        address long = factory.createSynth(
            btcConsumer,
            0,
            'BTC',
            'Synthetic Bitcoin',
            50,
            true,
            IOracleView.Leverage.NONE
        );
        address short = factory.createSynth(
            btcConsumer,
            0,
            'BTC',
            'Flip Synthetic Bitcoin',
            50,
            false,
            IOracleView.Leverage.NONE
        );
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

        long = factory.createSynth(
            ethConsumer,
            0,
            'ETH',
            'Synthetic Ether',
            50,
            true,
            IOracleView.Leverage.NONE
        );
        short = factory.createSynth(
            ethConsumer,
            0,
            'ETH',
            'Flip Synthetic Ether',
            50,
            false,
            IOracleView.Leverage.NONE
        );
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

address constant STIP_BTC = 0xE2009451B6215703c5282c39fc127785f10Ef264;
address constant FLIP_BTC = 0x0177Dd0b3abb9CB3ba24745648D1b5e44f8C8148;
address constant STIP_ETH = 0x33466880D1F00bEAB339F24d8745A0CfcBAba536;
address constant FLIP_ETH = 0xDDE8AC2857d9cfaAC501718E5aE26b4bf16B3dEB;

contract UpgradeScript is Script {
    function run() public {
        vm.startBroadcast();
        // deploy a new pool implementation
        Pool pool = new Pool();

        ERC1967(payable(STIP_BTC)).upgradeTo(address(pool));
        ERC1967(payable(FLIP_BTC)).upgradeTo(address(pool));
        ERC1967(payable(STIP_ETH)).upgradeTo(address(pool));
        ERC1967(payable(FLIP_ETH)).upgradeTo(address(pool));

        vm.stopBroadcast();
    }
}
