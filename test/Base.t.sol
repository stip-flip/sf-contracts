pragma solidity >=0.8.6;

import '../src/libraries/Tick.sol';
import '../src/libraries/TickBitmap.sol';
import '../src/libraries/TickMath.sol';
// import '../src/libraries/SwapMath.sol';

import 'forge-std/Test.sol';

abstract contract Base is Test {
    using Tick for mapping(int24 => Tick.Info);
    using TickBitmap for mapping(int16 => uint);
    using TickMath for int;
    using TickMath for uint;
    // using SwapMath for SwapMath.SwapState;

    mapping(int24 => Tick.Info) public ticks;
    mapping(int16 => uint) public tickBitmap;

    int public pnl;
    uint24 public constant fee = 100;
    int24 public tick;
    int24 public constant tickSpacing = 10;
    int160 public fr;
    uint public liquidityPerTickX24;

    // fee growth inside
    int public fgi;
    // fee growth outside
    int public fgo;
}
