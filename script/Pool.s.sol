// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.6;

import '../src/PoolFactory.sol';
import '../src/Pool.sol';
import '../src/test/MockERC20.sol';
import '../src/chainlink/PriceConsumer.sol';

import '../src/interfaces/IOracle.sol';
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
        Pool(pool).mint{value: 5 ether}(msg.sender, -1200, 1200);
    }

    function run() public {
        string memory path = string(
            abi.encodePacked(
                './addresses/',
                Strings.toString(block.chainid),
                '/pool'
            )
        );

        vm.startBroadcast();
        factory = new PoolFactory();

        vm.writeLine(path, 'POOL_FACTORY: ');
        vm.writeLine(path, addressToString(address(factory)));

        // have a price consumer of BTC/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // BTC/USD price feed
        IOracle commodityOracle = IOracle(
            vm.envAddress(
                string(
                    abi.encodePacked('ORACLE_', Strings.toString(block.chainid))
                )
            )
        );

        address gold = factory.createPool(commodityOracle, 1, 'GLD', 30, true);
        vm.writeLine(path, 'GOLD POOL: ');
        vm.writeLine(path, addressToString(address(gold)));

        address silver = factory.createPool(
            commodityOracle,
            2,
            'SLV',
            30,
            true
        );
        vm.writeLine(path, 'SILVER POOL: ');
        vm.writeLine(path, addressToString(address(silver)));

        address copper = factory.createPool(
            commodityOracle,
            3,
            'CPR',
            30,
            true
        );
        vm.writeLine(path, 'COPPER POOL: ');
        vm.writeLine(path, addressToString(address(copper)));

        address aluminium = factory.createPool(
            commodityOracle,
            4,
            'ALM',
            30,
            true
        );
        vm.writeLine(path, 'ALUMINIUM POOL: ');
        vm.writeLine(path, addressToString(address(aluminium)));

        address oil = factory.createPool(commodityOracle, 5, 'OIL', 30, true);
        vm.writeLine(path, 'OIL POOL: ');
        vm.writeLine(path, addressToString(address(oil)));

        address coffee = factory.createPool(
            commodityOracle,
            6,
            'CFE',
            30,
            true
        );
        vm.writeLine(path, 'COFFEE POOL: ');
        vm.writeLine(path, addressToString(address(coffee)));

        address wheat = factory.createPool(commodityOracle, 7, 'WHT', 30, true);
        vm.writeLine(path, 'WHEAT POOL: ');
        vm.writeLine(path, addressToString(address(wheat)));

        address corn = factory.createPool(commodityOracle, 8, 'CRN', 30, true);
        vm.writeLine(path, 'CORN POOL: ');
        vm.writeLine(path, addressToString(address(corn)));

        vm.stopBroadcast();
    }
}

address constant STEEP_BTC = 0x422423B2Cca2f6007995F52Bbac19B3C56446735;
address constant STEEP_ETH = 0x4FE9e1Aecce84c4B7B7F55777b9f264e971672CB;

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
