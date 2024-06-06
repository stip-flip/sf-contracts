// SPDX-License-Identifier: UNLICENSED
pragma solidity >=0.8.6;

import '../src/SynthFactory.sol';
import '../src/Synth.sol';
import '../test/mock/MockERC20.sol';

import '../src/interfaces/IOracleView.sol';
import './lib/Strings.sol';
import 'forge-std/Script.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

contract SynthScript is Script {
    SynthFactory public factory;
    // Synth public pool;
    address mockERC20;

    // function fillMarket(address pool) public {
    //     Synth(pool).mint{value: 1 ether}(msg.sender, msg.sender, 300);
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
        factory = SynthFactory(vm.envAddress('POOL_FACTORY'));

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
