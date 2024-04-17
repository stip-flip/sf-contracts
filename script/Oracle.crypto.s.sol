pragma solidity ^0.8.6;

import 'forge-std/Script.sol';

import './lib/Strings.sol';
import './lib/Date.sol';
import '../src/oracles/Oracle.sol';

function addressToString(address a) pure returns (string memory) {
    return Strings.toHexString(uint(uint160(a)), 20);
}

contract CryptoOracleScript is Script {
    uint8[] public drops;

    function run() public {
        string memory path = string(
            abi.encodePacked(
                './addresses/',
                Strings.toString(block.chainid),
                '/oracle'
            )
        );

        vm.startBroadcast();
        /// all "crypto" prices expressed in ETC
        Oracle cryptoOracle = new Oracle(
            [6, 3, 3, 8, 4, 4, 4, 8],
            [9, 12, 12, 10, 9, 9, 10, 12],
            drops,
            0,
            0,
            10 minutes, // 10 min frequency
            1 minutes, // 1 min round duration
            0.1 ether,
            'usd, bitcoin, ethereum, dogecoin, monero, solana, binancecoin, cardano, price comming from coingecko.com/, price expressed in ETC, except for ETC'
        );

        // be the first staker
        cryptoOracle.deposit{value: 0.1 ether}();

        vm.writeLine(path, 'CRYPTO_ORACLE: ');
        vm.writeLine(path, addressToString(address(cryptoOracle)));
    }
}
