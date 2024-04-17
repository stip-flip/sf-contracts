pragma solidity ^0.8.6;

import '../src/libraries/Pack.sol';

import 'forge-std/Test.sol';

contract PackTest is Test {
    mapping(uint64 => mapping(address => bytes32)) internal packs;
    function testPackMint(int24 tick, uint96 amount) public {
        bytes32 packed = Pack.packMint(tick, 1);

        (int24 t, uint96 amount) = Pack.unpackMint(packed);

        assertEq(t, tick, 'tick');
        assertEq(amount, 1, 'amount');
    }

    function testPackBurn(int24 tick, uint96 amount) public {
        bytes32 packed = Pack.packBurn(tick, 1);

        (int24 t, uint128 amount) = Pack.unpackBurn(packed);

        assertEq(t, tick, 'tick');
        assertEq(amount, 1, 'amount');
    }

    function testUnpackEmptyMint() public {
        (int24 t, uint96 amount) = Pack.unpackMint(packs[0][address(0)]);

        assertEq(t, 0, 'tick');
        assertEq(amount, 0, 'amount');
    }

    function testUnpackEmptyBurn() public {
        (int24 t, uint128 amount) = Pack.unpackBurn(packs[0][address(0)]);

        assertEq(t, 0, 'tick');
        assertEq(amount, 0, 'amount');
    }
}
