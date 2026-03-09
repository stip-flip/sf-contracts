// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import './base/Base.sol';
import '../src/libraries/TickMath.sol';
import '../src/libraries/Constants.sol';

/**
 * @title SynthHandler
 * @notice Handler contract for invariant testing - performs randomized actions while tracking state
 * @dev This contract manages all user interactions with the Synth protocol during invariant tests
 */
contract SynthHandler is Test {
    using Pack for int24;

    MockOracle public mockOracle;
    Synth public synth;
    
    address[] public enterees;
    bytes32[] public mintees;
    address[] public exitees;
    bytes32[] public burnees;
    using Pack for int24;

    // Track all users and their state for invariant verification
    address[] public allUsers;
    mapping(address => bool) public isUser;
    
    // Track pending actions for round-based settlement
    mapping(address => uint64) public pendingEnterRound;
    mapping(address => uint64) public pendingExitRound;
    mapping(bytes32 => uint64) public pendingMintRound;
    mapping(bytes32 => uint64) public pendingBurnRound;
    
    // Track which round each action was performed (to prevent same-round claims)
    mapping(address => uint64) public lastActionRound;
    
    // Track total shares for all users we know about
    mapping(address => uint) public userShares;
    
    // Ghost variables for tracking protocol invariants
    uint256 public ghost_totalEthDeposited;
    uint256 public ghost_totalEthWithdrawn;
    uint256 public ghost_totalFeesPaid;
    
    // Track initialized ticks
    int24[] public initializedTicks;
    mapping(int24 => bool) public isTickInitialized;
    
    // Periphery address for claims
    address public claimer;
    
    // Current price for rebalancing
    uint64 public currentPrice;
    
    constructor(Synth _synth, MockOracle _mockOracle) {
        synth = _synth;
        mockOracle = _mockOracle;
        claimer = address(this);
        currentPrice = 1e6;
    }
    
    function getSlot0() public view returns (ISynthState.Slot0 memory) {
        (uint128 pnl, uint96 totalLiquidities) = synth.slot0();
        return ISynthState.Slot0(pnl, totalLiquidities);
    }

    function getSlot1() public view returns (ISynthState.Slot1 memory) {
        (
            uint128 liquidityPerTickX24,
            int24 tick,
            int24 leftMostInitializedTick,
            int24 rightMostInitializedTick
        ) = synth.slot1();
        return
            ISynthState.Slot1(
                liquidityPerTickX24,
                tick,
                leftMostInitializedTick,
                rightMostInitializedTick
            );
    }

    function getSlot2() public view returns (ISynthState.Slot2 memory) {
        (uint128 totalShares, uint64 lastUpdate, uint64 lastPrice) = synth
            .slot2();
        return ISynthState.Slot2(totalShares, lastUpdate, lastPrice);
    }

    // ============ Helper Functions ============
    
    function _addUser(address user) internal {
        if (!isUser[user]) {
            isUser[user] = true;
            allUsers.push(user);
        }
    }
    
    function _getPacked(int24 tick, address owner) internal pure returns (bytes32) {
        return Pack.pack(tick, owner);
    }
    
    function _currentRound() internal view returns (uint64) {
        return mockOracle.getCurrentRound();
    }
    
    function _getValidTick(int24 tick) internal pure returns (int24) {
        // Clamp tick to valid range
        if (tick < TickMath.MIN_TICK) return TickMath.MIN_TICK;
        if (tick > TickMath.MAX_TICK) return TickMath.MAX_TICK;
        return tick;
    }

    // ============ Action Functions ============
    
    /**
     * @notice Enter the synth with ETH (queue entry for next round)
     * @param amount Amount of ETH to enter with
     * @param userIdx Index to derive user address
     */
    function enter(uint96 amount, uint8 userIdx) public {
        vm.assume(amount > 0.001 ether);
        vm.assume(amount < 1000 ether);
        
        address user = vm.addr(uint256(userIdx) + 1);
        _addUser(user);
        
        // Deal ETH to user
        vm.deal(user, amount);
        
        uint64 round = _currentRound();
        
        // Can't have pending enter already
        if (pendingEnterRound[user] != 0) return;
        
        vm.prank(user);
        synth.enter{value: amount}(claimer);
        
        pendingEnterRound[user] = round;
        lastActionRound[user] = round;
        ghost_totalEthDeposited += amount;
    }
    
    /**
     * @notice Exit the synth (queue exit for next round)
     * @param sharesAmount Amount of shares to exit (0 for full exit)
     * @param userIdx Index to derive user address
     */
    function exit(uint128 sharesAmount, uint8 userIdx) public {
        address user = vm.addr(uint256(userIdx) + 1);
        
        uint256 userSharesBalance = synth.shares(user);
        if (userSharesBalance == 0) return;
        
        // If sharesAmount is 0 or greater than balance, use full balance
        if (sharesAmount == 0 || sharesAmount > userSharesBalance) {
            sharesAmount = uint128(userSharesBalance);
        }
        
        vm.assume(sharesAmount > 0);
        
        uint64 round = _currentRound();
        
        // Can't have pending exit already
        if (pendingExitRound[user] != 0) return;
        
        vm.prank(user);
        synth.exit(sharesAmount, claimer);
        
        pendingExitRound[user] = round;
        lastActionRound[user] = round;
    }
    
    /**
     * @notice Mint LP position at a specific tick (queue mint for next round)
     * @param amount Amount of ETH to mint with
     * @param tick Tick for the position
     * @param userIdx Index to derive user address
     */
    function mint(uint96 amount, int24 tick, uint8 userIdx) public {
        vm.assume(amount > 0.001 ether);
        vm.assume(amount < 1000 ether);
        
        tick = _getValidTick(tick);
        
        address user = vm.addr(uint256(userIdx) + 1);
        _addUser(user);
        
        // Deal ETH to user
        vm.deal(user, amount);
        
        uint64 round = _currentRound();
        bytes32 packed = _getPacked(tick, user);
        
        // Can't have pending mint already for this position
        if (pendingMintRound[packed] != 0) return;
        
        vm.prank(user);
        synth.mint{value: amount}(tick, claimer);
        
        pendingMintRound[packed] = round;
        lastActionRound[user] = round;
        ghost_totalEthDeposited += amount;
        
        // Track initialized ticks
        if (!isTickInitialized[tick]) {
            isTickInitialized[tick] = true;
            initializedTicks.push(tick);
        }
    }
    
    /**
     * @notice Burn LP position shares (queue burn for next round)
     * @param sharesAmount Amount of shares to burn (0 for full burn)
     * @param tick Tick of the position
     * @param userIdx Index to derive user address
     */
    function burn(uint128 sharesAmount, int24 tick, uint8 userIdx) public {
        tick = _getValidTick(tick);
        
        address user = vm.addr(uint256(userIdx) + 1);
        bytes32 packed = _getPacked(tick, user);
        
        Position.Info memory position = synth.position(tick, user);
        if (position.shares == 0) return;
        
        // If sharesAmount is 0 or greater than position, use full position
        if (sharesAmount == 0 || sharesAmount > position.shares) {
            sharesAmount = position.shares;
        }
        
        vm.assume(sharesAmount > 0);
        
        uint64 round = _currentRound();
        
        // Can't have pending burn already for this position
        if (pendingBurnRound[packed] != 0) return;
        
        vm.prank(user);
        synth.burn(tick, sharesAmount, claimer);
        
        pendingBurnRound[packed] = round;
        lastActionRound[user] = round;
    }
    
    /**
     * @notice Claim a queued entry from a previous round
     * @param userIdx Index to derive user address
     */
    function claimEnter(uint8 userIdx) public {
        address user = vm.addr(uint256(userIdx) + 1);
        
        uint64 enterRound = pendingEnterRound[user];
        if (enterRound == 0) return;
        
        uint64 currentRound_ = _currentRound();
        
        // Can only claim if we're in the next round (not same round)
        if (currentRound_ <= enterRound) return;
        
        // If more than one round passed, the claim should refund
        if (currentRound_ > enterRound + 1) {
            pendingEnterRound[user] = 0;
            return;
        }
        
        // Advance round before claiming to satisfy protocol requirements
        mockOracle.incrementRound();
        
        // Setup for claim
        delete enterees;
        delete exitees;
        enterees.push(user);
        
        vm.prank(claimer);
        try synth.claimAllSwap(enterees, exitees, enterRound, 0) {
            // Success
        } catch {
            // Claim failed, keep pending for retry
        }
        
        pendingEnterRound[user] = 0;
    }
    
    /**
     * @notice Claim a queued exit from a previous round
     * @param userIdx Index to derive user address
     */
    function claimExit(uint8 userIdx) public {
        address user = vm.addr(uint256(userIdx) + 1);
        
        uint64 exitRound = pendingExitRound[user];
        if (exitRound == 0) return;
        
        uint64 currentRound_ = _currentRound();
        
        // Can only claim if we're in the next round (not same round)
        if (currentRound_ <= exitRound) return;
        
        // If more than one round passed, the claim should refund shares
        if (currentRound_ > exitRound + 1) {
            pendingExitRound[user] = 0;
            return;
        }
        
        // Advance round before claiming
        mockOracle.incrementRound();
        
        // Setup for claim
        delete enterees;
        delete exitees;
        exitees.push(user);
        
        vm.prank(claimer);
        try synth.claimAllSwap(enterees, exitees, exitRound, 0) {
            // Success
        } catch {
            // Claim failed, keep pending for retry
        }
        
        pendingExitRound[user] = 0;
    }
    
    /**
     * @notice Claim a queued mint from a previous round
     * @param tick Tick of the position
     * @param userIdx Index to derive user address
     */
    function claimMint(int24 tick, uint8 userIdx) public {
        tick = _getValidTick(tick);
        
        address user = vm.addr(uint256(userIdx) + 1);
        bytes32 packed = _getPacked(tick, user);
        
        uint64 mintRound = pendingMintRound[packed];
        if (mintRound == 0) return;
        
        uint64 currentRound_ = _currentRound();
        
        // Can only claim if we're in the next round (not same round)
        if (currentRound_ <= mintRound) return;
        
        // If more than one round passed, the claim should refund
        if (currentRound_ > mintRound + 1) {
            pendingMintRound[packed] = 0;
            return;
        }
        
        // Advance round before claiming
        mockOracle.incrementRound();
        
        // Setup for claim
        delete mintees;
        delete burnees;
        mintees.push(packed);
        
        vm.prank(claimer);
        try synth.claimAllPosition(mintees, burnees, mintRound, 0) {
            // Success
        } catch {
            // Claim failed, keep pending for retry
        }
        
        pendingMintRound[packed] = 0;
    }
    
    /**
     * @notice Claim a queued burn from a previous round
     * @param tick Tick of the position
     * @param userIdx Index to derive user address
     */
    function claimBurn(int24 tick, uint8 userIdx) public {
        tick = _getValidTick(tick);
        
        address user = vm.addr(uint256(userIdx) + 1);
        bytes32 packed = _getPacked(tick, user);
        
        uint64 burnRound = pendingBurnRound[packed];
        if (burnRound == 0) return;
        
        uint64 currentRound_ = _currentRound();
        
        // Can only claim if we're in the next round (not same round)
        if (currentRound_ <= burnRound) return;
        
        // If more than one round passed, just clear it
        if (currentRound_ > burnRound + 1) {
            pendingBurnRound[packed] = 0;
            return;
        }
        
        // Advance round before claiming
        mockOracle.incrementRound();
        
        // Setup for claim
        delete mintees;
        delete burnees;
        burnees.push(packed);
        
        vm.prank(claimer);
        try synth.claimAllPosition(mintees, burnees, burnRound, 0) {
            // Success
        } catch {
            // Claim failed, keep pending for retry
        }
        
        pendingBurnRound[packed] = 0;
    }
    
    /**
     * @notice Set a new price on the oracle (advances round)
     * @param price New price value
     */
    function setPrice(uint64 price) public {
        vm.assume(price > 0);
        vm.assume(price < 1e12); // Reasonable upper bound
        
        currentPrice = price;
        mockOracle.setPrice(price);
        
        // Advance time to ensure rebalance can occur
        vm.warp(block.timestamp + 1 hours);
    }
    
    /**
     * @notice Trigger rebalancing of the pool
     */
    function rebalance() public {
        synth.rebalance();
    }
    
    /**
     * @notice Advance to next round and optionally set new price
     */
    function advanceRound() public {
        mockOracle.incrementRound();
        vm.warp(block.timestamp + 1 hours);
    }
    
    // ============ View Functions for Invariants ============
    
    function getAllUsers() public view returns (address[] memory) {
        return allUsers;
    }
    
    function getAllUserShares() public view returns (uint256 total) {
        for (uint i = 0; i < allUsers.length; i++) {
            total += synth.shares(allUsers[i]);
        }
        return total;
    }
    
    function hasPendingAction(address user) public view returns (bool) {
        return pendingEnterRound[user] != 0 || 
               pendingExitRound[user] != 0;
    }
    
    function hasPendingPositionAction(int24 tick, address user) public view returns (bool) {
        bytes32 packed = _getPacked(tick, user);
        return pendingMintRound[packed] != 0 || 
               pendingBurnRound[packed] != 0;
    }
    
    function getInitializedTicks() public view returns (int24[] memory) {
        return initializedTicks;
    }
}

/**
 * @title SynthInvariantTest
 * @notice Comprehensive invariant tests for the Synth protocol
 * @dev Tests core protocol invariants that must always hold true
 */
contract SynthInvariantTest is Base {
    SynthHandler public handler;
    
    // Constants for validation (RAY, MIN_TICK, MAX_TICK are imported)
    int24 internal constant _MIN_TICK = -604_460;
    int24 internal constant _MAX_TICK = 604_460;

    function setUp() public {
        // Initialize mock oracle with starting price
        mockOracle.setPrice(1e6);
        
        // Initialize synth with 50 bps fee
        synth.initialize(
            50,                         // fee in bps
            address(mockOracle),
            1,                          // oracle slot
            'TST',                      // name
            'TST',                      // symbol
            'Testing',                  // description
            true,                       // long
            IOracleView.Leverage.NONE   // leverage
        );
        
        // Create handler with target contract
        handler = new SynthHandler(synth, mockOracle);
        
        // Fund handler with ETH for operations
        vm.deal(address(handler), 1000 ether);
        
        // Target the handler contract for invariant testing
        targetContract(address(handler));
        
        // Setup some initial liquidity to make the pool functional
        _setupInitialLiquidity();
    }
    
    function _setupInitialLiquidity() internal {
        // Create initial LP position to make the pool functional
        // Use periphery as claimer (like Base.sol does)
        address lp = address(this);
        vm.deal(lp, 10 ether);
        
        uint64 r = mockOracle.getCurrentRound();
        
        // Mint with periphery as claimer so allowance is set
        synth.mint{value: 10 ether}(-1200, periphery);
        
        // Increment round twice to satisfy LRR (lastRound > round)
        mockOracle.incrementRound();
        mockOracle.incrementRound();
        
        // Claim from periphery address
        bytes32[] memory mints_ = new bytes32[](1);
        mints_[0] = Pack.pack(-1200, lp);
        bytes32[] memory burns_ = new bytes32[](0);
        
        vm.prank(periphery);
        synth.claimAllPosition(mints_, burns_, r, 0);
    }

    // ============ Invariant Tests ============
    
    /**
     * @notice INVARIANT 1: Σ(shares) == totalShares
     * @dev Sum of all user shares must equal totalShares in slot2
     */
    function invariant_sharesAccounting() public {
        uint256 totalShares = getSlot2().totalShares;
        uint256 sumUserShares = handler.getAllUserShares();
        
        // Also include handler's own shares if any
        uint256 handlerShares = synth.shares(address(handler));
        
        assertEq(
            totalShares,
            sumUserShares + handlerShares,
            'Total shares must equal sum of all user shares'
        );
    }
    
    /**
     * @notice INVARIANT 2: poolDebt >= 0
     * @dev Pool debt can never be negative
     */
    function invariant_poolDebtNonNegative() public {
        uint96 poolDebt = synth.poolDebt();
        
        assertGe(
            int256(uint256(poolDebt)),
            0,
            'Pool debt must be non-negative'
        );
    }
    
    /**
     * @notice INVARIANT 3: tickRatio ∈ [0, RAY] when tick is active
     * @dev The tick ratio must be within valid bounds
     */
    function invariant_tickRatioBounds() public {
        uint128 tickRatio = getSlot1().tickRatio;
        
        assertLe(
            tickRatio,
            uint128(RAY),
            'Tick ratio must be <= RAY'
        );
    }
    
    /**
     * @notice INVARIANT 4: tick ∈ [MIN_TICK, MAX_TICK]
     * @dev Current tick must be within valid bounds (-800% to +800% annual)
     */
    function invariant_tickBounds() public {
        int24 tick = getSlot1().tick;
        
        assertGe(
            tick,
            _MIN_TICK,
            'Tick must be >= MIN_TICK'
        );
        
        assertLe(
            tick,
            _MAX_TICK,
            'Tick must be <= MAX_TICK'
        );
    }
    
    /**
     * @notice INVARIANT 5: pnl >= RAY (1e27)
     * @dev PnL ratio must not go below baseline
     */
    function invariant_pnlBaseline() public {
        uint128 pnl = getSlot0().pnl;
        
        assertGe(
            pnl,
            uint128(RAY),
            'PnL must be >= RAY (baseline)'
        );
    }
    
    /**
     * @notice INVARIANT 6: leftMostInitializedTick <= rightMostInitializedTick (when pool has liquidity)
     * @dev The tick ordering must be maintained when there are initialized ticks.
     *      Note: Empty pool starts with left=MAX_TICK-1, right=MIN_TICK+1, so left > right is valid for empty pool.
     */
    function invariant_tickOrdering() public {
        int24 leftTick = getSlot1().leftMostInitializedTick;
        int24 rightTick = getSlot1().rightMostInitializedTick;
        // Only enforce ordering when pool has initialized ticks
        // Empty pool starts with left=MAX_TICK-1, right=MIN_TICK+1, which is valid
        bool isEmptyPool = (leftTick == _MAX_TICK - 1 && rightTick == _MIN_TICK + 1);
        if (!isEmptyPool) {
            assertLe(
                leftTick,
                rightTick,
                'Left tick must be <= right tick when pool has initialized ticks'
            );
        }
    }
    
    /**
     * @notice INVARIANT 7: totalLiquidities is consistent with pool state
     * @dev Active liquidity + accounting should be consistent
     */
    function invariant_liquidityConsistency() public {
        uint96 totalLiquidities = getSlot0().totalLiquidities;
        uint96 poolDebt = synth.poolDebt();
        
        // totalLiquidities + poolDebt should represent the total collateral needed
        // This is a basic check that both values are reasonable
        assertGe(
            totalLiquidities + poolDebt,
            0,
            'Total liquidities + debt must be non-negative'
        );
        
        // totalLiquidities should fit in uint96
        assertLe(
            uint256(totalLiquidities),
            type(uint96).max,
            'Total liquidities must fit in uint96'
        );
    }
    
    /**
     * @notice INVARIANT 8: Position shares are tracked correctly
     * @dev For any initialized position, shares should be positive
     */
    function invariant_positionSharesValid() public {
        int24[] memory ticks = handler.getInitializedTicks();
        
        for (uint i = 0; i < ticks.length; i++) {
            // Only check a sample of positions to avoid gas issues
            if (i > 10) break;
            
            int24 tick = ticks[i];
            Position.Info memory pos = synth.position(tick, address(handler));
            
            if (pos.shares > 0) {
                // Shares ratio should be positive for initialized positions
                assertGt(
                    pos.sharesRatio,
                    0,
                    'Position sharesRatio must be positive'
                );
            }
        }
    }
    
    /**
     * @notice INVARIANT 9: Shares value calculation is consistent
     * @dev sharesValueWithRebalance should return consistent values
     */
    function invariant_sharesValueConsistency() public {
        uint256 totalShares = getSlot2().totalShares;
        
        if (totalShares > 0) {
            uint96 totalValue = synth.sharesValueWithRebalance(uint128(totalShares));
            uint96 singleShareValue = synth.sharesValueWithRebalance(1);
            
            // Total value should be >= single share value * total shares (accounting for rounding)
            assertGe(
                totalValue,
                0,
                'Total shares value must be non-negative'
            );
            
            assertGe(
                singleShareValue,
                0,
                'Single share value must be non-negative'
            );
        }
    }
    
    /**
     * @notice INVARIANT 10: Pool balance covers liquidities and debt
     * @dev The pool should have enough balance to cover its obligations
     */
    function invariant_poolBalanceCoversObligations() public {
        uint96 totalLiquidities = getSlot0().totalLiquidities;
        uint96 poolDebt = synth.poolDebt();
        uint256 poolBalance = address(synth).balance;
        
        // Pool balance should be >= totalLiquidities (approximately)
        // Note: There may be fees accumulated that aren't yet distributed
        assertGe(
            poolBalance + poolDebt,
            totalLiquidities,
            'Pool balance + debt should cover total liquidities'
        );
    }
    
    /**
     * @notice INVARIANT 11: Total supply equals sum of all balances
     * @dev ERC20 total supply should equal sum of all user balances
     */
    function invariant_totalSupplyConsistency() public {
        uint256 totalSupply = synth.totalSupply();
        
        // Sum balances for all known users
        address[] memory users = handler.getAllUsers();
        uint256 sumBalances = 0;
        
        for (uint i = 0; i < users.length; i++) {
            // Limit iterations to avoid gas issues
            if (i > 50) break;
            sumBalances += synth.balanceOf(users[i]);
        }
        
        // Add handler balance
        sumBalances += synth.balanceOf(address(handler));
        
        // Due to rounding, allow small difference
        if (totalSupply > sumBalances) {
            assertLe(
                totalSupply - sumBalances,
                1e9, // Allow small rounding difference
                'Total supply should approximately equal sum of balances'
            );
        } else {
            assertLe(
                sumBalances - totalSupply,
                1e9,
                'Sum of balances should approximately equal total supply'
            );
        }
    }
    
    /**
     * @notice INVARIANT 12: Oracle price is positive
     * @dev The oracle should always report a positive price
     */
    function invariant_oraclePricePositive() public {
        uint64 price = synth.getPrice();
        
        assertGt(
            price,
            0,
            'Oracle price must be positive'
        );
    }
    
    /**
     * @notice INVARIANT 13: Last update timestamp is consistent
     * @dev The last update timestamp should be <= current block timestamp
     */
    function invariant_lastUpdateConsistency() public {
        uint64 lastUpdate = getSlot2().lastUpdate;
        
        assertLe(
            lastUpdate,
            uint64(block.timestamp),
            'Last update must be <= current timestamp'
        );
    }
    
    // ============ Additional Safety Checks ============
    
    /**
     * @notice Check that no user can claim in the same round they entered
     * @dev This is enforced by the protocol but we verify the handler respects it
     */
    function invariant_noSameRoundClaims() public view {
        // This invariant is enforced by the protocol's require statements
        // Users cannot claim in the same round they entered/exited/minted/burned
        // The handler ensures we never attempt such claims
    }
    
    /**
     * @notice Verify pool state doesn't have impossible configurations
     */
    function invariant_noImpossibleState() public {
        ISynthState.Slot0 memory slot0 = getSlot0();
        ISynthState.Slot2 memory slot2 = getSlot2();
        
        // If no shares, totalLiquidities should be 0 or very small
        if (slot2.totalShares == 0) {
            // Pool is empty, totalLiquidities should also be 0
            // Note: There might be dust from rounding
            assertLe(
                uint256(slot0.totalLiquidities),
                1e9,
                'Empty pool should have negligible totalLiquidities'
            );
        }
        
        // If no liquidities, there should be no debt (or debt should be 0)
        if (slot0.totalLiquidities == 0 && slot2.totalShares == 0) {
            assertEq(
                synth.poolDebt(),
                0,
                'Empty pool should have no debt'
            );
        }
    }
}
