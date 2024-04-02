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
        // PoolFactory factory = PoolFactory(vm.envAddress('POOL_FACTORY'));
        PoolFactory factory = new PoolFactory();

        vm.writeLine(path, 'POOL_FACTORY: ');
        vm.writeLine(path, addressToString(address(factory)));

        IOracleView cryptoOracle = IOracleView(
            vm.envAddress(
                string(
                    abi.encodePacked(
                        'CRYPTO_ORACLE_',
                        Strings.toString(block.chainid)
                    )
                )
            )
        );

        console.log('Oracle address: ', addressToString(address(cryptoOracle)));

        address usd = factory.createSynth(
            cryptoOracle,
            0,
            'USD',
            'Synthetic USD',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'USD: ');
        vm.writeLine(path, addressToString(address(usd)));

        address bitcoin = factory.createSynth(
            cryptoOracle,
            1,
            'BTC',
            'Synthetic Bitcoin',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'BTC: ');
        vm.writeLine(path, addressToString(address(bitcoin)));

        address flipBitcoin = factory.createSynth(
            cryptoOracle,
            1,
            'BTC',
            'Flip Synthetic Bitcoin',
            30,
            false,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'FBTC: ');
        vm.writeLine(path, addressToString(address(flipBitcoin)));

        address eth = factory.createSynth(
            cryptoOracle,
            2,
            'ETH',
            'Synthetic Ether',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'ETH: ');
        vm.writeLine(path, addressToString(address(eth)));
        address flipEth = factory.createSynth(
            cryptoOracle,
            2,
            'ETH',
            'Flip Synthetic Ether',
            30,
            false,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'FETH: ');
        vm.writeLine(path, addressToString(address(flipEth)));

        address doge = factory.createSynth(
            cryptoOracle,
            3,
            'DOGE',
            'Synthetic Doge',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'DOGE: ');
        vm.writeLine(path, addressToString(address(doge)));

        address xmr = factory.createSynth(
            cryptoOracle,
            4,
            'XMR',
            'Synthetic Monero',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'XMR: ');
        vm.writeLine(path, addressToString(address(xmr)));

        address sol = factory.createSynth(
            cryptoOracle,
            5,
            'SOL',
            'Synthetic Solana',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'SOL: ');
        vm.writeLine(path, addressToString(address(sol)));

        address bnb = factory.createSynth(
            cryptoOracle,
            6,
            'BNB',
            'Synthetic Binance Coin',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, addressToString(address(bnb)));

        address ada = factory.createSynth(
            cryptoOracle,
            7,
            'ADA',
            'Synthetic Cardano',
            30,
            true,
            IOracleView.Leverage.NONE
        );
        vm.writeLine(path, 'ADA: ');
        vm.writeLine(path, addressToString(address(ada)));

        vm.stopBroadcast();
    }
}

address constant USD = 0xFdd9000BAbD5999C3F70EA7350Dc7F69410bEb3a;

// address constant DGS6MO = 0x259033f10E74ab34CDFD684e6542D0d89F9ED2A7;
// address constant DGS1 = 0x0C26f76469Df22Becc6702607A7C0A571012Af0A;
// address constant DGS2 = 0xFe675037fFaa294fd504F27d07569870d3701852;
// address constant DGS5 = 0x9982A5282415B21Ec964f2052682bE00c709d14a;
// address constant DGS10 = 0xbC124AC704c97a67002f151e65b9e8B04E01AF8C;
// address constant DGS20 = 0x9e920B04C6be7C76f6cC2f813825dA3b390427Aa;
// address constant DGS30 = 0x85856d164183dD8797CCEb39d8879744F5d908c3;

contract UpgradeScript is Script {
    function run() public {
        vm.startBroadcast();
        // deploy a new pool implementation
        Pool pool = new Pool();

        ERC1967(payable(USD)).upgradeTo(address(pool));
        // ERC1967(payable(DGS6MO)).upgradeTo(address(pool));
        // ERC1967(payable(DGS1)).upgradeTo(address(pool));
        // ERC1967(payable(DGS2)).upgradeTo(address(pool));
        // ERC1967(payable(DGS5)).upgradeTo(address(pool));
        // ERC1967(payable(DGS10)).upgradeTo(address(pool));
        // ERC1967(payable(DGS20)).upgradeTo(address(pool));
        // ERC1967(payable(DGS30)).upgradeTo(address(pool));

        vm.stopBroadcast();
    }
}
