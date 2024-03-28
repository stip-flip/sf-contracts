pragma solidity ^0.8.6;

import 'forge-std/Test.sol';

import '../../src/Pool.sol';
import '../../src/test/MockOracle.sol';

contract ClaimTest is Test {
    MockOracle mockOracle = new MockOracle();
    Pool public pool;

    address public periphery = vm.addr(9);

    address[] public enterees;
    address[] public exitees;

    function setUp() public {
        pool = new Pool();
        pool.initialize(
            500,
            address(mockOracle),
            1,
            'TST',
            'Testing',
            true,
            IOracleView.Leverage.NONE
        );

        mockOracle.setPrice(1e6);
        for (uint i = 1; i < 10; i++) {
            vm.deal(vm.addr(i), 100 ether);
        }

        vm.prank(vm.addr(1));
        pool.mint{value: 10 ether}(300, vm.addr(1));
    }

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

    // function getSlot2() public view returns (IPoolState.Slot2 memory) {
    //     (
    //         uint128 totalShares,
    //         uint64 lastUpdate,
    //         uint64 lastPrice,
    //         bool unlocked
    //     ) = pool.slot2();
    //     return IPoolState.Slot2(totalShares, lastUpdate, lastPrice, unlocked);
    // }

    function enterAndClaim(address from) public {
        delete enterees;
        delete exitees;
        vm.startPrank(from);
        uint64 r = mockOracle.getCurrentRound();
        pool.enter{value: 1 ether}(periphery);
        mockOracle.incrementRound();

        enterees.push(from);

        vm.startPrank(periphery);

        pool.claimAllSwap(enterees, exitees, r - 1, 0);

        vm.stopPrank();
    }

    function exitAndClaim(address from) public {
        delete enterees;
        delete exitees;
        vm.startPrank(from);
        uint64 r = mockOracle.getCurrentRound();
        pool.exit(0, from, periphery);

        mockOracle.incrementRound();

        exitees.push(from);

        vm.startPrank(periphery);

        pool.claimAllSwap(enterees, exitees, r - 1, 0);

        vm.stopPrank();
    }

    function testEnterExit() public {
        console.log('------enter------');
        enterAndClaim(vm.addr(1));
        uint totalLiquidities = getSlot0().totalLiquidities;
        // uint shares = getSlot2().totalShares;

        // console.log(shares, totalLiquidities);

        console.log('------exit------');
        exitAndClaim(vm.addr(1));

        totalLiquidities = getSlot0().totalLiquidities;
        // shares = getSlot2().totalShares;

        // console.log(shares, totalLiquidities);
    }
}
