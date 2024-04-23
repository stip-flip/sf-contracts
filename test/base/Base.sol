pragma solidity ^0.8.6;

import '../../src/Pool.sol';

import '../../src/test/MockOracle.sol';

import 'forge-std/Test.sol';

abstract contract Base is Test {
    using Pack for int24;

    MockOracle mockOracle = new MockOracle();
    Pool public pool = new Pool();

    address[] public enterees;
    bytes32[] public mintees;
    address[] public exitees;
    bytes32[] public burnees;

    address public periphery = vm.addr(9);

    function getSlot0() public view returns (IPoolState.Slot0 memory) {
        (uint128 pnl, uint96 totalLiquidities) = pool.slot0();
        return IPoolState.Slot0(pnl, totalLiquidities);
    }

    function getSlot1() public view returns (IPoolState.Slot1 memory) {
        (
            uint128 liquidityPerTickX24,
            int24 tick,
            int24 leftMostInitializedTick,
            int24 rightMostInitializedTick
        ) = pool.slot1();
        return
            IPoolState.Slot1(
                liquidityPerTickX24,
                tick,
                leftMostInitializedTick,
                rightMostInitializedTick
            );
    }

    function getSlot2() public view returns (IPoolState.Slot2 memory) {
        (uint128 totalShares, uint64 lastUpdate, uint64 lastPrice) = pool
            .slot2();
        return IPoolState.Slot2(totalShares, lastUpdate, lastPrice);
    }

    function swapFees(uint amount) public view returns (uint) {
        return (amount * pool.fee()) / 1e4;
    }

    function oracleFee(uint amount) public view returns (uint) {
        return (swapFees(amount) * pool.ORACLE_FEE()) / 1e4;
    }

    function mintFees(uint amount) public view returns (uint) {
        return (swapFees(amount) * (1e4 - pool.ORACLE_FEE())) / 1e4;
    }

    function enterAndClaim(uint amount, address from) public {
        delete enterees;
        delete exitees;
        uint64 r = mockOracle.getCurrentRound();
        vm.startPrank(from);
        pool.enter{value: amount}(periphery);
        mockOracle.incrementRound();

        enterees.push(from);

        vm.startPrank(periphery);
        pool.claimAllSwap(enterees, exitees, r - 1, 0);

        vm.stopPrank();
    }

    function exitAndClaim(uint amount, address from) public {
        delete enterees;
        delete exitees;
        vm.startPrank(from);
        uint64 r = mockOracle.getCurrentRound();
        pool.exit(amount, periphery);

        mockOracle.incrementRound();

        exitees.push(from);

        vm.startPrank(periphery);
        pool.claimAllSwap(enterees, exitees, r - 1, 0);

        vm.stopPrank();
    }

    function mintAndClaim(uint amount, int24 tick, address from) public {
        delete mintees;
        delete burnees;
        vm.startPrank(from);
        uint64 r = mockOracle.getCurrentRound();
        pool.mint{value: amount}(tick, periphery);
        mockOracle.incrementRound();

        mintees.push(tick.pack(from));

        vm.startPrank(periphery);

        pool.claimAllPosition(mintees, burnees, r - 1, 0);

        vm.stopPrank();
    }

    function burnAndClaim(uint128 shares, int24 tick, address from) public {
        delete mintees;
        delete burnees;
        vm.startPrank(from);

        uint64 r = mockOracle.getCurrentRound();

        pool.burn(tick, shares, periphery);

        mockOracle.incrementRound();

        burnees.push(tick.pack(from));

        vm.startPrank(periphery);

        pool.claimAllPosition(mintees, burnees, r - 1, 0);

        vm.stopPrank();
    }
}
