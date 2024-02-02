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
        Pool(pool).mint{value: 1 ether}(msg.sender, 300);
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
        IOracle treasuryOracle = IOracle(
            vm.envAddress(
                string(
                    abi.encodePacked('ORACLE_', Strings.toString(block.chainid))
                )
            )
        );

        console.log(
            'Oracle address: ',
            addressToString(address(treasuryOracle))
        );

        address dgs1mo = factory.createPool(
            treasuryOracle,
            0,
            'DGS1MO',
            30,
            true
        );
        vm.writeLine(path, 'DGS1MO: ');
        vm.writeLine(path, addressToString(address(dgs1mo)));

        address dgs6mo = factory.createPool(
            treasuryOracle,
            1,
            'DGS6MO',
            30,
            true
        );

        vm.writeLine(path, 'DGS6MO: ');
        vm.writeLine(path, addressToString(address(dgs6mo)));

        address dgs1 = factory.createPool(treasuryOracle, 2, 'DGS1', 30, true);
        vm.writeLine(path, 'DGS1: ');
        vm.writeLine(path, addressToString(address(dgs1)));

        address dgs2 = factory.createPool(treasuryOracle, 3, 'DGS2', 30, true);
        vm.writeLine(path, 'DGS2: ');
        vm.writeLine(path, addressToString(address(dgs2)));

        address dgs5 = factory.createPool(treasuryOracle, 4, 'DGS5', 30, true);
        vm.writeLine(path, 'DGS5: ');
        vm.writeLine(path, addressToString(address(dgs5)));

        address dgs10 = factory.createPool(
            treasuryOracle,
            5,
            'DGS10',
            30,
            true
        );
        vm.writeLine(path, 'DGS10: ');
        vm.writeLine(path, addressToString(address(dgs10)));

        address dgs20 = factory.createPool(
            treasuryOracle,
            6,
            'DGS20',
            30,
            true
        );
        vm.writeLine(path, 'DGS20: ');
        vm.writeLine(path, addressToString(address(dgs20)));

        address dgs30 = factory.createPool(
            treasuryOracle,
            7,
            'DGS30',
            30,
            true
        );
        vm.writeLine(path, 'DGS30: ');
        vm.writeLine(path, addressToString(address(dgs30)));

        vm.stopBroadcast();
    }
}

address constant STIP_BTC = 0x7c9f76eEc15bE00836852A4318970978946E6Ee8;
address constant STIP_ETH = 0x79DCcFe27160C2b5c67e866E5edD51596f46Af53;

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
