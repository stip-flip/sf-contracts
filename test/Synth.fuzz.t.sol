// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import './base/Base.sol';

/// @title Fuzz tests for Synth contract
/// @notice Tests various scenarios with randomized inputs using vm.assume for validation
contract FuzzTest is Base {
    using Pack for int24;

    function setUp() public {
        mockOracle.setPrice(1e6);

        synth.initialize(
            50,
            address(mockOracle),
            1,
            'TST',
            'TST',
            'Testing',
            true,
            IOracleView.Leverage.NONE
        );
    }

    /// @notice Test fuzzing LP minting at tick 0
    /// @param amount The amount of ETH to mint with
    function testFuzzMint(uint96 amount) public {
        // Exclude 0 amount - contract requires msg.value > 0
        vm.assume(amount > 0);
        // Exclude very small amounts that can't create meaningful liquidity
        vm.assume(amount > 1e6);
        // Avoid overflow scenarios
        vm.assume(amount < type(uint96).max / 2);
        // Ensure amount is large enough to create active liquidity
        vm.assume(amount > 0.001 ether);

        address minter = vm.addr(1);
        deal(minter, amount);

        uint256 balanceBefore = minter.balance;

        mintAndClaim(amount, 0, minter);

        // Verify LP got shares
        Position.Info memory p = synth.position(0, minter);
        assertGt(p.shares, 0, 'LP should have received shares');

        // Verify tick was initialized
        ISynthState.Slot1 memory slot1 = getSlot1();
        assertEq(slot1.tick, 0, 'Active tick should be 0');

        // Verify minter's ETH was used
        assertLt(minter.balance, balanceBefore, 'Minter should have spent ETH');
    }

    /// @notice Test fuzzing trader entry into the pool
    /// @param amount The amount of ETH to enter with
    function testFuzzEnter(uint96 amount) public {
        // First, provide some liquidity so there's something to trade against
        uint96 mintAmount = 10 ether;
        address lp = vm.addr(1);
        address trader = vm.addr(2);

        deal(lp, mintAmount);
        mintAndClaim(mintAmount, 0, lp);

        // Fuzz trader entry amount
        vm.assume(amount > 0);
        vm.assume(amount > 1e6);
        vm.assume(amount < type(uint96).max / 2);
        // Ensure trader has enough for the trade
        vm.assume(amount < mintAmount / 2);

        deal(trader, amount);

        uint256 traderBalanceBefore = trader.balance;
        uint256 totalSharesBefore = getSlot2().totalShares;

        enterAndClaim(amount, trader);

        // Verify trader received shares
        uint256 traderShares = synth.shares(trader);
        assertGt(traderShares, 0, 'Trader should have received shares');

        // Verify total shares increased
        assertGt(getSlot2().totalShares, totalSharesBefore, 'Total shares should increase');

        // Verify trader's ETH was used
        assertLt(trader.balance, traderBalanceBefore, 'Trader should have spent ETH');
    }

    /// @notice Test fuzzing trader exit from the pool
    /// @param shares The amount of shares to exit with
    function testFuzzExit(uint128 shares) public {
        // Setup: LP provides liquidity and trader enters
        address lp = vm.addr(1);
        address trader = vm.addr(2);

        // Provide liquidity
        deal(lp, 10 ether);
        mintAndClaim(10 ether, 0, lp);

        // Trader enters with fixed amount
        uint96 enterAmount = 1 ether;
        deal(trader, enterAmount);
        enterAndClaim(enterAmount, trader);

        uint256 traderSharesBefore = synth.shares(trader);

        // Fuzz exit shares amount
        vm.assume(shares > 0);
        vm.assume(shares <= traderSharesBefore);

        uint256 traderBalanceBefore = trader.balance;
        uint256 totalSharesBefore = getSlot2().totalShares;

        exitAndClaim(shares, trader);

        // Verify trader's shares decreased
        assertLt(synth.shares(trader), traderSharesBefore, 'Trader shares should decrease');

        // Verify total shares decreased
        assertLt(getSlot2().totalShares, totalSharesBefore, 'Total shares should decrease');

        // Verify trader received ETH
        assertGt(trader.balance, traderBalanceBefore, 'Trader should have received ETH');
    }

    /// @notice Test fuzzing LP mint then burn
    /// @param mintAmount The amount to mint
    /// @param burnAmount The amount of shares to burn
    function testFuzzMintBurn(uint96 mintAmount, uint96 burnAmount) public {
        // Exclude 0 and very small amounts for mint
        vm.assume(mintAmount > 1e6);
        vm.assume(mintAmount < type(uint96).max / 2);
        vm.assume(mintAmount > 0.001 ether);

        address lp = vm.addr(1);
        deal(lp, mintAmount);

        // Mint position
        mintAndClaim(mintAmount, 0, lp);

        Position.Info memory positionAfterMint = synth.position(0, lp);
        uint128 sharesMinted = positionAfterMint.shares;

        // Verify mint worked
        assertGt(sharesMinted, 0, 'Should have minted shares');

        // Fuzz burn amount
        vm.assume(burnAmount > 0);
        vm.assume(burnAmount <= sharesMinted);

        uint256 lpBalanceBefore = lp.balance;

        // Burn some shares
        burnAndClaim(burnAmount, 0, lp);

        Position.Info memory positionAfterBurn = synth.position(0, lp);

        // Verify shares were burned
        assertEq(
            positionAfterBurn.shares,
            sharesMinted - burnAmount,
            'Remaining shares should be minted - burned'
        );

        // Verify LP received ETH back
        assertGt(lp.balance, lpBalanceBefore, 'LP should have received ETH from burn');
    }

    /// @notice Test fuzzing trader enter then exit
    /// @param enterAmount The amount to enter with
    /// @param exitShares The amount of shares to exit
    function testFuzzEnterExit(uint96 enterAmount, uint128 exitShares) public {
        // Setup: LP provides liquidity
        address lp = vm.addr(1);
        address trader = vm.addr(2);

        deal(lp, 10 ether);
        mintAndClaim(10 ether, 0, lp);

        // Fuzz enter amount
        vm.assume(enterAmount > 1e6);
        vm.assume(enterAmount < type(uint96).max / 2);
        vm.assume(enterAmount < 5 ether); // Keep it reasonable relative to LP

        deal(trader, enterAmount);

        // Enter
        enterAndClaim(enterAmount, trader);

        uint256 traderShares = synth.shares(trader);

        // Fuzz exit shares
        vm.assume(exitShares > 0);
        vm.assume(exitShares <= traderShares);

        uint256 traderBalanceBefore = trader.balance;

        // Exit
        exitAndClaim(exitShares, trader);

        // Verify trader's position updated correctly
        if (exitShares == traderShares) {
            assertEq(synth.shares(trader), 0, 'Trader should have no shares after full exit');
        } else {
            assertEq(
                synth.shares(trader),
                traderShares - exitShares,
                'Trader should have remaining shares'
            );
        }

        // Verify trader received ETH
        assertGt(trader.balance, traderBalanceBefore, 'Trader should have received ETH');
    }

    /// @notice Test fuzzing price movements and their effect on positions
    /// @param price The new price to set (6 decimals precision)
    function testFuzzPriceMove(uint32 price) public {
        // Exclude invalid price ranges
        // Price should be reasonable (between 0.000001 and 1,000,000 with 6 decimals)
        vm.assume(price > 0);
        vm.assume(price > 1e3); // Minimum meaningful price
        vm.assume(price < 1e12); // Maximum reasonable price

        address lp = vm.addr(1);
        address trader = vm.addr(2);

        // Provide liquidity
        deal(lp, 10 ether);
        mintAndClaim(10 ether, 0, lp);

        // Trader enters
        deal(trader, 1 ether);
        enterAndClaim(1 ether, trader);

        uint256 sharesBefore = synth.shares(trader);

        // Change the oracle price
        mockOracle.setPrice(price);

        // Trigger a rebalance
        vm.warp(block.timestamp + 1);
        synth.rebalance();

        // Verify state updated correctly after price move
        ISynthState.Slot2 memory slot2 = getSlot2();
        assertGt(slot2.lastPrice, 0, 'Last price should be set');

        // Shares should remain the same (only value changes)
        assertEq(synth.shares(trader), sharesBefore, 'Shares should not change on price move');

        // Balance may change based on price direction
        uint256 balanceAfter = synth.balanceOf(trader);
        assertGe(balanceAfter, 0, 'Balance should be non-negative');
    }
}
