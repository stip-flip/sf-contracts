pragma solidity >=0.8.6;

import '../src/libraries/LiquidityMath.sol';
import 'forge-std/Test.sol';

contract LiquidityTest is Test {
    using SafeCast for uint;
    using SafeCast for int;
    using LiquidityMath for uint24;
    using LiquidityMath for uint160;

    function testCastingUint24(uint24 test) public {
        int test2 = test.uint24toInt();
        assertEq(uint(test2), test);
    }

    function testCastingUint160(uint160 test) public {
        int test2 = test.uint160toInt();
        assertEq(uint(test2), test);
    }

    function testTickDelta(int24 tick0, int24 tick1) public {
        // just make sure this does not overflow/revert in any cases
        uint24 delta = LiquidityMath.tickDelta(tick0, tick1);
    }

    function testTickDelta() public {
        uint24 delta = LiquidityMath.tickDelta(
            type(int24).min,
            type(int24).max
        );
        assertEq(delta, 2 ** 23 + 2 ** 23 - 1);
    }

    function testFRDelta(int80 fr0, int80 fr1) public {
        // just make sure this does not overflow in any cases
        uint160 delta = LiquidityMath.frDelta(fr0, fr1);
    }

    function testLiquidityDeltaFromTick(
        uint24 tickRange,
        int128 liquidityPerTick
    ) public {
        int128 liquidityPerTickX24 = LiquidityMath.x24(liquidityPerTick).i128();
        int liquidityDelta = LiquidityMath.liquidityDeltaFromTick(
            tickRange,
            liquidityPerTickX24
        );
    }

    function testLiquidityDeltaFromTick() public {
        uint24 tickRange = 1;
        int128 liquidityPerTick = -1;
        int128 liquidityPerTickX24 = LiquidityMath.x24(liquidityPerTick).i128();
        int liquidityDelta = LiquidityMath.liquidityDeltaFromTick(
            tickRange,
            liquidityPerTickX24
        );
        assertEq(liquidityDelta, -1);
    }

    function testLiquidityPerTickX24FromTick(
        int128 liquidityDelta,
        uint24 tickRange
    ) public {
        // console.log(uint(liquidityDelta), tickRange);
        LiquidityMath.liquidityPerTickX24FromTick(liquidityDelta, tickRange);
    }

    function testLiquidityPerTickX24FromTick() public {
        int liquidityDelta = 4771112767815133993419189331108040341934;
        uint24 tickRange = 37;
        int liquidityPerTickX24 = LiquidityMath.liquidityPerTickX24FromTick(
            liquidityDelta,
            tickRange
        );
        assertEq(liquidityPerTickX24, LiquidityMath.x24(liquidityDelta) / 37);
    }
}
