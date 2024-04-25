// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.6;

import '../src/SynthFactory.sol';
import '../src/Synth.sol';
import '../src/test/MockERC20.sol';

import '../src/interfaces/IOracleView.sol';
import './lib/Strings.sol';
import 'forge-std/Script.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

contract SynthScript is Script {
    IOracleView cryptoOracle =
        IOracleView(
            vm.envAddress(
                string(
                    abi.encodePacked(
                        'CRYPTO_ORACLE_',
                        Strings.toString(block.chainid)
                    )
                )
            )
        );

    string path =
        string(
            abi.encodePacked(
                './addresses/',
                Strings.toString(block.chainid),
                '/synth'
            )
        );

    SynthFactory factory;

    function fillMarket(address pool) public {
        // Synth(pool).mint{value: 1 ether}(300, vm.envAddress('BOT_ADDRESS'));
        // Synth(pool).mint{value: 2 ether}(350, vm.envAddress('BOT_ADDRESS'));
        // Synth(pool).mint{value: 3 ether}(400, vm.envAddress('BOT_ADDRESS'));
        // Synth(pool).mint{value: 5 ether}(600, vm.envAddress('BOT_ADDRESS'));
    }

    function createSynth(
        uint8 slot,
        bool long,
        bool leveraged,
        string memory name,
        string memory description
    ) internal {
        address synth = factory.createSynth(
            cryptoOracle,
            slot,
            name,
            description,
            30,
            long,
            IOracleView.Leverage.NONE
        );

        vm.writeLine(
            path,
            string(abi.encodePacked(long ? 'Stip-' : 'Flip-', name, ': '))
        );
        vm.writeLine(path, addressToString(address(synth)));

        if (!leveraged) return;
        // create it again squared
        address synthSquared = factory.createSynth(
            cryptoOracle,
            slot,
            name,
            string(abi.encodePacked(description, ' Squared')),
            30,
            long,
            IOracleView.Leverage.SQUARED
        );

        vm.writeLine(
            path,
            string(abi.encodePacked(long ? 'Stip-' : 'Flip-', name, '^2: '))
        );
        vm.writeLine(path, addressToString(address(synthSquared)));

        // create it again cubed
        address synthCubed = factory.createSynth(
            cryptoOracle,
            slot,
            name,
            string(abi.encodePacked(description, ' Cubed')),
            30,
            long,
            IOracleView.Leverage.CUBED
        );

        vm.writeLine(
            path,
            string(abi.encodePacked(long ? 'Stip-' : 'Flip-', name, '^3: '))
        );
        vm.writeLine(path, addressToString(address(synthCubed)));
    }

    function run() public {
        vm.startBroadcast();
        // factory = SynthFactory(vm.envAddress('SYNTH_FACTORY'));
        factory = new SynthFactory();

        vm.writeLine(path, '--------------------------------------');
        vm.writeLine(path, 'SYNTH_FACTORY: ');
        vm.writeLine(path, addressToString(address(factory)));

        console.log('Oracle address: ', addressToString(address(cryptoOracle)));

        createSynth(0, true, false, 'USD', 'Synthetic USD');

        createSynth(1, true, true, 'BTC', 'Synthetic Bitcoin');

        createSynth(1, false, true, 'BTC', 'Flip Synthetic Bitcoin');

        createSynth(2, true, true, 'ETH', 'Synthetic Ether');

        createSynth(2, false, true, 'ETH', 'Flip Synthetic Ether');

        createSynth(3, true, true, 'DOGE', 'Synthetic Doge');

        createSynth(3, false, true, 'DOGE', 'Flip Synthetic Doge');

        createSynth(4, true, true, 'XMR', 'Synthetic Monero');

        createSynth(5, true, true, 'SOL', 'Synthetic Solana');

        createSynth(6, true, true, 'BNB', 'Synthetic Binance Coin');

        createSynth(7, true, true, 'ADA', 'Synthetic Cardano');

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
        // deploy a new synth implementation
        Synth synth = new Synth();

        ERC1967(payable(USD)).upgradeTo(address(synth));
        // ERC1967(payable(DGS6MO)).upgradeTo(address(synth));
        // ERC1967(payable(DGS1)).upgradeTo(address(synth));
        // ERC1967(payable(DGS2)).upgradeTo(address(synth));
        // ERC1967(payable(DGS5)).upgradeTo(address(synth));
        // ERC1967(payable(DGS10)).upgradeTo(address(synth));
        // ERC1967(payable(DGS20)).upgradeTo(address(synth));
        // ERC1967(payable(DGS30)).upgradeTo(address(synth));

        vm.stopBroadcast();
    }
}
