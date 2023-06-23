pragma solidity ^0.8.6;

import '../src/Pool.sol';
import '../src/PoolFactory.sol';
import '../src/test/MockERC20.sol';
import '../src/test/MockOracle.sol';
import 'forge-std/Test.sol';

contract PoolTest is Test {
    PoolFactory public factory;
    Pool public pool;
    MockERC20 mockERC20 = new MockERC20('TST');
    MockOracle mockOracle = new MockOracle();

    function setUp() public {
        // @Todo, see how we could enable the fees
        factory = new PoolFactory();

        mockOracle.setPrice(1 ether);

        pool = new Pool();

        pool.initialize(
            500,
            address(mockERC20),
            address(mockOracle),
            'TST',
            true
        );

        for (uint i = 1; i < 10; i++) {
            vm.startPrank(vm.addr(i));
            mockERC20.approve(address(pool), type(uint).max);
            mockERC20.mintFor(100000 ether);
            vm.stopPrank();
        }
    }

    struct Position {
        uint liquidity;
        int feeGrowthInsideLast;
        int128 tokensOwed;
    }

    function getPosition(
        address owner,
        int24 tickLower,
        int24 tickUpper
    ) public view returns (Position memory) {
        (uint liquidity, int feeGrowthInsideLast, int128 tokensOwed) = pool
            .positions(
                keccak256(abi.encodePacked(owner, tickLower, tickUpper))
            );

        return Position(liquidity, feeGrowthInsideLast, tokensOwed);
    }

    function logPoolState() public {
        (int160 fr, int24 tick, , ) = pool.slot0();

        console.log('fr', uint160(fr));
        console.log('fr', uint160(-fr));
        console.log('tick', uint24(tick));
        console.log('tick', uint24(-tick));

        console.log('pnl', uint(pool.pnl()));
        console.log('pnl', uint(-pool.pnl()));
        // console.log('pnlSnapshot', uint(pool.pnlSnapshot()));
        // console.log('pnlSnapshot', uint(-pool.pnlSnapshot()));
        console.log('liquidity per tick', uint(pool.liquidityPerTickX24()));
    }

    struct Slot0 {
        int160 fr;
        int24 tick;
        uint8 feeProtocol;
        bool unlocked;
    }

    function getSlot0() public returns (Slot0 memory) {
        (int160 fr, int24 tick, uint8 feeProtocol, bool unlocked) = pool
            .slot0();
        return Slot0(fr, tick, feeProtocol, unlocked);
    }

    function testPreviewEnter() public {
        vm.startPrank(vm.addr(1));
        pool.mint(vm.addr(1), -1200, 1200, 1000 ether);
        vm.stopPrank();

        (
            uint liquidityMoved,
            uint feeAmount,
            uint shares,
            int160 frAfter
        ) = pool.previewEnter(
                100 ether,
                1000 ether,
                1200 * TickMath.IFR_PRECISION
            );

        assertEq(liquidityMoved, 1000 ether);
        assertEq(feeAmount, (1000 ether * 500) / 1e4);
        assertEq(shares, ((1000 ether * (1e4 - 500)) / 1e4));
        assertEq(frAfter, 1080 * TickMath.IFR_PRECISION);
    }

    function testMintOnly() public {
        vm.startPrank(vm.addr(1));
        assertEq(getSlot0().tick, 0, 'ct=0');
        pool.mint(vm.addr(1), -1200, 1200, 1000 ether);
        // since the deposit was wrappring the current tick, we expect the current tick to be at the leftmost of the range deposited
        assertEq(getSlot0().tick, -1201, 'ct=-1201');
        // no liquidities are being used atm
        assertEq(pool.totalLiquidities(), 0, 'ttl=0');
        assertEq(pool.traderLiquidities(), 0, 'trl=0');
        assertEq(pool.leftMostInitializedTick(), -1200, 'lm=-1201');
        assertEq(pool.rightMostInitializedTick(), 1200, 'rm=1201');

        Position memory p = getPosition(vm.addr(1), -1200, 1200);
        assertEq(uint(p.liquidity), 1000 ether, 'p.liquidity=1000');
        assertEq(uint(p.feeGrowthInsideLast), 0, 'p.feeGrowthInsideLast=0');
        assertEq(uint128(p.tokensOwed), 0, 'p.tokensOwed=0');
    }

    function testSubsequentMint() public {
        vm.startPrank(vm.addr(1));
        // mint 50_000 eth accross tick -1200 to 1200
        pool.mint(vm.addr(1), -1200, 1200, 50_000 ether);
        assertEq(getSlot0().tick, -1201, 'ct=-1201');
        assertEq(getSlot0().fr, -1200 * TickMath.IFR_PRECISION, 'fr=-1200');
        console.log('fr: ', uint160(-getSlot0().fr));
        // now mint 10_000 eth accross tick -500 to 500
        pool.mint(vm.addr(1), -500, 500, 10_000 ether);
        // the tick should still be at -1201
        assertEq(getSlot0().tick, -1201, 'ct=-1201');
        assertEq(getSlot0().fr, -1200 * TickMath.IFR_PRECISION, 'fr=-1200');
        vm.stopPrank();
    }

    function testEnterOnly() public {
        vm.startPrank(vm.addr(2));
        // we expect it to revert because the pool is empty
        vm.expectRevert();
        pool.enter(1000 ether, 1e18, type(int160).max, vm.addr(2));
        vm.stopPrank();
        vm.startPrank(vm.addr(1));
        pool.mint(vm.addr(1), -1200, 1200, 1000 ether);
        vm.stopPrank();

        vm.startPrank(vm.addr(2));
        // enter without leverage
        pool.enter(500 ether, 1000 ether, type(int160).max, vm.addr(2));
        console.log('t.debt', pool.debt(vm.addr(2)));
        assertGt(pool.debt(vm.addr(2)), 0, 't.debt>0');
        vm.stopPrank();
    }

    function testExitOnly() public {
        vm.startPrank(vm.addr(1));
        pool.mint(vm.addr(1), -1200, 1200, 1000 ether);
        vm.stopPrank();

        vm.startPrank(vm.addr(2));
        pool.enter(1000 ether, 1000 ether, type(int160).max, vm.addr(2));

        console.log('balanceOf: ', pool.balanceOf(vm.addr(2)));
        console.log('totalLiquidities: ', pool.totalLiquidities());
        console.log('traderLiquidities: ', pool.traderLiquidities());

        pool.exit(pool.balanceOf(vm.addr(2)), vm.addr(2));

        console.log('totalLiquidities: ', pool.totalLiquidities());
        console.log('traderLiquidities: ', pool.traderLiquidities());

        // there should be 0 liquidity active after the exit
        assertEq(pool.totalLiquidities(), 0, 'ttl=0');
        // traderLiquidities should also be 0, the trader fully exited his position, the swap fees have been realised and are stored in the ticks
        assertEq(pool.traderLiquidities(), 0, 'trl=0');
    }

    function testMintAndFeeAccrualsOnly() public {
        // go forward in time
        vm.warp(block.timestamp + 1 days);

        // block.timestamp should now be 1 day after the pool creation
        assertEq(block.timestamp, 1 days + 1, 'block.timestamp=1 days');

        vm.startPrank(vm.addr(1));
        pool.mint(vm.addr(1), -1200, 1200, 1000 ether);
        vm.stopPrank();
        // pool pnl should still be 0
        assertEq(pool.pnl(), 0, 'pnl=0');
        // pool lastUpdate should not be 0 anymore but equal to 1 day
        assertEq(pool.lastUpdate(), 1 days + 1, 'lastUpdate=1 days');

        // go forward in time
        vm.warp(block.timestamp + 1 days);

        // have a trader entering the pool to activate some liquidities
        vm.startPrank(vm.addr(2));
        (uint lm, uint feeAmount) = pool.enter(
            1000 ether,
            1000 ether,
            type(int160).max,
            vm.addr(2)
        );
        vm.stopPrank();
        assertEq(lm, 1000 ether, 'lm=1000');
        assertEq(feeAmount, (1000 ether * 500) / 1e4, 'feeAmount=500bps');
        assertEq(pool.totalLiquidities(), lm - feeAmount, 'ttl==lm-feeAmount');
        assertEq(getSlot0().fr, 1080 * TickMath.IFR_PRECISION, 'fr=1080');
        assertEq(getSlot0().tick, 1080, 'tick=1080');
        // the swap fees should have been accounted for
        assertEq(
            pool.pnl(),
            (1000 ether * 500 * PRECISION) / (1e4 * 1000 ether),
            'pnl>0'
        );

        // go forward in time to accumulate some FR now
        vm.warp(block.timestamp + 1 days);
        // change the price so that we can then trigger an updatePrice and move liquidities around
        // in effect diminish the price to avoid running out of liquidity, which is a scenario that will be covered later
        mockOracle.setPrice(0.9 ether);
        // test that the positionPnL view function do not need an actual updatePrice to reflect the most up to date pnl
        int previewPositionPnL = pool.positionPnL(-1200, 1200, vm.addr(1));
        // trigger an updatePrice to move the tick and accumulate some more FR
        pool.updatePrice();
        // trader pnl only get realised once the trader exits the pool, so we should still have pnl including only the swap fees
        assertEq(
            pool.pnl(),
            ((1000 ether * 500 * PRECISION) / (1e4 * 1000 ether)),
            'pnl>swapFees'
        );

        // get the feeGrowth since the pool inception
        int positionPnL = pool.positionPnL(-1200, 1200, vm.addr(1));
        // the trader did not realise his loss yet, so the positionPnL should be equal to the swap fees
        assertEq(positionPnL, int(50 ether), 'positionPnL');
        assertEq(previewPositionPnL, positionPnL, 'previewPositionPnL');

        console.log('position pnl: ', uint(positionPnL));
    }

    function testMintAndFeeAccrualsWithEnterExit() public {
        vm.startPrank(vm.addr(1));
        console.log('mint');
        pool.mint(vm.addr(1), -1200, 1200, 1000 ether);
        vm.stopPrank();

        // have a trader entering the pool to activate some liquidities
        vm.startPrank(vm.addr(2));
        (uint lm, uint feeAmount) = pool.enter(
            1000 ether,
            1000 ether,
            type(int160).max,
            vm.addr(2)
        );
        vm.stopPrank();
        assertEq(lm, 1000 ether, 'lm=1000');
        assertEq(pool.totalLiquidities(), lm - feeAmount, 'ttl==lm-feeAmount');
        assertEq(getSlot0().fr, 1080 * TickMath.IFR_PRECISION, 'fr=1080');
        assertEq(getSlot0().tick, 1080, 'tick=1080');
        // the swap fees should have been accounted for
        assertEq(
            pool.pnl(),
            (1000 ether * 500 * PRECISION) / (1e4 * 1000 ether),
            'pnl>0'
        );

        uint sharesValueBefore = pool.sharesValue(pool.balanceOf(vm.addr(2)));
        uint totalLiquiditiesBefore = pool.totalLiquidities();
        uint traderLiquiditiesBefore = pool.traderLiquidities();
        // sharesValueBefore should be 1000 ether minus the swap fees
        assertEq(
            sharesValueBefore,
            1000 ether - (1000 ether * 500) / 1e4,
            'sharesValueBefore=1000'
        );

        // go forward in time to accumulate some FR now
        vm.warp(block.timestamp + 1 days);

        // mark a checkpoint in the pool
        pool.updatePrice();
        // since the fr was positive, totalLiquidities should have decreased
        assertEq(
            pool.totalLiquidities(),
            totalLiquiditiesBefore - (totalLiquiditiesBefore * 1080) / 1e4,
            'ttl<ttlBefore'
        );
        console.log(pool.totalLiquidities(), pool.traderLiquidities());
        // since the fr was positive, the trader should have accumulated some negative pnl since entering the trade
        assertEq(
            pool.sharesValue(pool.balanceOf(vm.addr(2))),
            sharesValueBefore - (sharesValueBefore * 1080) / 1e4,
            'sharesValueAfter<sharesValueBefore'
        );

        // get the feeGrowth since the pool inception
        int positionPnLBeforeExit = pool.positionPnL(-1200, 1200, vm.addr(1));
        int pnlBeforeExit = pool.pnl();
        // only the swap fees on enter should accumulate on the position, ie 50 ether
        assertEq(positionPnLBeforeExit, 50 ether, 'positionPnL');
        uint exitSwapFees = (pool.sharesValue(pool.balanceOf(vm.addr(2))) *
            500) / 1e4;
        // have a trader exit the pool to increase the accumulated FR of the previous trade
        vm.startPrank(vm.addr(2));
        pool.exit(pool.balanceOf(vm.addr(2)), vm.addr(2));
        vm.stopPrank();

        int positionPnLAfterExit = pool.positionPnL(-1200, 1200, vm.addr(1));
        int pnlAfterExit = pool.pnl();
        // now the position pnl should have increased by the swap fees from the exit
        assertEq(
            positionPnLAfterExit,
            int((950 ether * 1080) / 1e4) + int(50 ether + exitSwapFees),
            'positionPnLAfterExit'
        );

        assertGt(
            positionPnLAfterExit,
            positionPnLBeforeExit,
            'pnlAfter>pnlBefore'
        );

        assertGt(pnlAfterExit, pnlBeforeExit, 'pnlAfter>pnlBefore');

        console.log('tick: ', uint24(-getSlot0().tick));
    }

    function testMintSubsequentPositions() public {
        vm.startPrank(vm.addr(1));
        pool.mint(vm.addr(1), -1200, 1200, 1000 ether);
        vm.stopPrank();

        vm.startPrank(vm.addr(2));
        (uint lm, uint feeAmount) = pool.enter(
            1000 ether,
            1000 ether,
            type(int160).max,
            vm.addr(2)
        );
        vm.stopPrank();
        assertEq(getSlot0().tick, 1080, 'tick=1080');

        // go forward in time to accumulate some FR now
        vm.warp(block.timestamp + 1 days);
        // change the price so that we can then trigger an updatePrice and move liquidities around
        // in effect diminish the price to avoid running out of liquidity, which is a scenario that will be covered later
        mockOracle.setPrice(0.9 ether);
        // trigger an updatePrice to move the tick and accumulate some more FR
        pool.updatePrice();
        // since the price decreased, the amount of total liquidities should have decreased
        assertLt(getSlot0().tick, 1080, 'tick<1080');
        console.log(uint24(getSlot0().tick));
    }
}
