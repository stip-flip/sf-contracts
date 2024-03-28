// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.6;

import '../src/PoolFactory.sol';
import '../src/Pool.sol';
import '../src/test/MockERC20.sol';
import '../src/chainlink/PriceConsumer.sol';

import '../src/interfaces/IOracleView.sol';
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

    // function fillMarket(address pool) public {
    //     Pool(pool).mint{value: 1 ether}(msg.sender, msg.sender, 300);
    // }

    function run() public {
        string memory path = string(
            abi.encodePacked(
                './addresses/',
                Strings.toString(block.chainid),
                '/pool'
            )
        );

        vm.startBroadcast();
        factory = PoolFactory(vm.envAddress('POOL_FACTORY'));

        vm.writeLine(path, 'POOL_FACTORY: ');
        vm.writeLine(path, addressToString(address(factory)));

        // have a price consumer of BTC/USD
        // https://docs.chain.link/data-feeds/price-feeds/addresses
        // BTC/USD price feed
        IOracleView treasuryOracle = IOracleView(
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

        address dgs1mo = factory.createSynth(
            treasuryOracle,
            0,
            'DGS1MO',
            'Market Yield on U.S. Treasury Securities at 1-Month Constant Maturity, one percent equal one ETC',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'DGS1MO: ');
        vm.writeLine(path, addressToString(address(dgs1mo)));

        address dgs6mo = factory.createSynth(
            treasuryOracle,
            1,
            'DGS6MO',
            'Market Yield on U.S. Treasury Securities at 6-Month Constant Maturity, one percent equal one ETC',
            30,
            true,
            IOracleView.Leverage.NONE
        );

        vm.writeLine(path, 'DGS6MO: ');
        vm.writeLine(path, addressToString(address(dgs6mo)));

        address dgs1 = factory.createSynth(
            treasuryOracle,
            2,
            'DGS1',
            'Market Yield on U.S. Treasury Securities at 1-Year Constant Maturity, one percent equal one ETC',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'DGS1: ');
        vm.writeLine(path, addressToString(address(dgs1)));

        address dgs2 = factory.createSynth(
            treasuryOracle,
            3,
            'DGS2',
            'Market Yield on U.S. Treasury Securities at 2-Year Constant Maturity, one percent equal one ETC',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'DGS2: ');
        vm.writeLine(path, addressToString(address(dgs2)));

        address dgs5 = factory.createSynth(
            treasuryOracle,
            4,
            'DGS5',
            'Market Yield on U.S. Treasury Securities at 5-Year Constant Maturity, one percent equal one ETC',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'DGS5: ');
        vm.writeLine(path, addressToString(address(dgs5)));

        address dgs10 = factory.createSynth(
            treasuryOracle,
            5,
            'DGS10',
            'Market Yield on U.S. Treasury Securities at 10-Year Constant Maturity, one percent equal one ETC',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'DGS10: ');
        vm.writeLine(path, addressToString(address(dgs10)));

        address dgs20 = factory.createSynth(
            treasuryOracle,
            6,
            'DGS20',
            'Market Yield on U.S. Treasury Securities at 20-Year Constant Maturity, one percent equal one ETC',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'DGS20: ');
        vm.writeLine(path, addressToString(address(dgs20)));

        address dgs30 = factory.createSynth(
            treasuryOracle,
            7,
            'DGS30',
            'Market Yield on U.S. Treasury Securities at 30-Year Constant Maturity, one percent equal one ETC',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'DGS30: ');
        vm.writeLine(path, addressToString(address(dgs30)));

        vm.stopBroadcast();
    }
}

address constant DGS1MO = 0x91867b01Bf023E636C5bcf140389F516b3d2BFE5;
address constant DGS6MO = 0x259033f10E74ab34CDFD684e6542D0d89F9ED2A7;
address constant DGS1 = 0x0C26f76469Df22Becc6702607A7C0A571012Af0A;
address constant DGS2 = 0xFe675037fFaa294fd504F27d07569870d3701852;
address constant DGS5 = 0x9982A5282415B21Ec964f2052682bE00c709d14a;
address constant DGS10 = 0xbC124AC704c97a67002f151e65b9e8B04E01AF8C;
address constant DGS20 = 0x9e920B04C6be7C76f6cC2f813825dA3b390427Aa;
address constant DGS30 = 0x85856d164183dD8797CCEb39d8879744F5d908c3;

contract UpgradeScript is Script {
    function run() public {
        vm.startBroadcast();
        // deploy a new pool implementation
        Pool pool = new Pool();

        ERC1967(payable(DGS1MO)).upgradeTo(address(pool));
        ERC1967(payable(DGS6MO)).upgradeTo(address(pool));
        ERC1967(payable(DGS1)).upgradeTo(address(pool));
        ERC1967(payable(DGS2)).upgradeTo(address(pool));
        ERC1967(payable(DGS5)).upgradeTo(address(pool));
        ERC1967(payable(DGS10)).upgradeTo(address(pool));
        ERC1967(payable(DGS20)).upgradeTo(address(pool));
        ERC1967(payable(DGS30)).upgradeTo(address(pool));

        vm.stopBroadcast();
    }
}
