// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.8.6;

import './libraries/Pack.sol';
import './libraries/SafeCast.sol';
import './libraries/Tick.sol';
import './libraries/TickBitmap.sol';
import './libraries/Position.sol';
import './libraries/TransferHelper.sol';
import './libraries/TickMath.sol';
import './libraries/LiquidityMath.sol';
import './interfaces/IOracle.sol';
import './interfaces/IERC20.sol';

import './logic/Enter.sol';
import './logic/Exit.sol';
import './logic/Swap.sol';
import './logic/Position.sol';
import './logic/Claim.sol';

contract Pool is IPool, IERC20 {
    using Pack for bytes32;
    using Pack for int24;
    using TickMath for int24;
    using TickMath for int;
    using SafeCast for uint;
    using SafeCast for int;
    using Tick for mapping(int24 => Tick.Info);
    using TickBitmap for mapping(int16 => uint);
    using Position for mapping(bytes32 => Position.Info);
    using Position for Position.Info;
    using PositionLogic for Position.Info;

    /// @inheritdoc IPoolState
    Slot0 public override slot0;

    /// @inheritdoc IPoolState
    Slot1 public override slot1;

    Slot2 internal slot2;

    // immutable variables (not mark as such because of the upgradeable nature of the pool)

    // the pool debt, ie the amount of liquidities that are not backed by collateral
    uint96 public poolDebt;

    IOracle public oracle;

    uint8 public oracleSlot;

    uint24 public oracleFee;

    uint24 public fee;

    int24 internal constant tickSpacing = 10; // tickSpacing is always 0.1% on all markets

    string public name;

    string public symbol;

    string public description;

    uint8 public decimals;

    bool public long;

    /// @notice on entry, keep track of the amount locked
    mapping(uint64 => mapping(address => uint96)) internal entries;

    /// @notice on exit, keep a track of the shares burned
    mapping(uint64 => mapping(address => uint128)) internal exits;

    /// @notice on mint, keep track of the amount locked and the tick: round => minter => amount locked
    mapping(uint64 => mapping(address => bytes32)) internal mints;

    /// @notice on burn, keep track of the amount burnt and the tick: round => burner => shares burned
    mapping(uint64 => mapping(address => bytes32)) internal burns;

    mapping(address => uint) internal shares;

    mapping(address => mapping(address => uint)) public override allowance;

    /// @notice the allowance for a claimer to claim the funds for a given user, only valid for one round
    mapping(address => mapping(address => uint)) internal swapAllowance;
    mapping(address => mapping(address => uint)) internal positionAllowance;

    // for each user, we keep track of the average value of their shares
    // this let us compute their PnL easily.
    mapping(address => uint) internal averageSharesValue;

    // mapping(address => uint) public nonces;

    mapping(int24 => Tick.Info) internal ticks;

    mapping(int16 => uint) internal tickBitmap;

    mapping(bytes32 => Position.Info) internal positions;

    // uint internal INITIAL_CHAIN_ID;

    // bytes32 internal INITIAL_DOMAIN_SEPARATOR;

    uint public constant FR_TIME_BASIS = 365 days; // a year

    /// @dev Mutually exclusive reentrancy protection into the pool to/from a method. This method also prevents entrance
    /// to a function before the pool is initialized. The reentrancy guard is required throughout the contract because
    /// we use balance checks to determine the payment status of interactions such as mint, swap and flash.
    modifier lock() {
        require(slot2.unlocked, 'LOK');
        slot2.unlocked = false;
        _;
        slot2.unlocked = true;
    }

    function initialize(
        uint24 fee_,
        address oracle_,
        uint8 oracleSlot_,
        string memory name_,
        string memory description_,
        bool long_
    ) external {
        require(slot2.unlocked == false, 'initialized');

        slot0.pnl = uint128(RAY);

        slot1.rightMostInitializedTick = TickMath.MIN_TICK + 1;
        slot1.leftMostInitializedTick = TickMath.MAX_TICK - 1;

        fee = fee_;
        long = long_;
        oracle = IOracle(oracle_);
        oracleSlot = oracleSlot_;

        //@todo see if we should rather check the block, as timestamp can easily be manipulated
        slot2.lastUpdate = uint64(block.timestamp);
        slot2.lastPrice = getPrice();

        // initialise the pool as an ERC20
        name = long_
            ? string(abi.encodePacked('Stip-', name_))
            : string(abi.encodePacked('Flip-', name_));

        symbol = long_
            ? string(abi.encodePacked('S-', name_))
            : string(abi.encodePacked('F-', name_));

        decimals = 18;

        description = description_;

        // INITIAL_CHAIN_ID = block.chainid;
        // INITIAL_DOMAIN_SEPARATOR = computeDomainSeparator();

        slot2.unlocked = true;
    }

    /// @notice get the last updated price submitted to the oracle, (not the last price of the pool)
    function getPrice() public view returns (uint64 price) {
        price = oracle.lastPrice(oracleSlot);
        if (!long) {
            uint8 decimals_ = oracle.getDecimals(oracleSlot);
            price = FixedPointMathLib
                .mulDivDown(10 ** decimals_, 10 ** decimals_, price)
                .u64();
        }
    }

    function position(
        int24 positionTick,
        address owner
    ) external view returns (Position.Info memory) {
        return positions.get(owner, positionTick);
    }

    function positionPnL(
        int24 positionTick,
        address owner
    ) external view returns (int) {
        Position.Info storage position_ = positions.get(owner, positionTick);
        uint128 newRatio = ticks.getSharesRatioInside(
            Tick.SharesRatioInsideParams({
                pnl: slot0.pnl,
                currentTick: slot1.tick,
                positionTick: positionTick
            })
        );

        return position_.pnl(newRatio);
    }

    function positionValue(
        int24 positionTick,
        address owner
    ) external view returns (uint) {
        Position.Info storage position_ = positions.get(owner, positionTick);

        uint128 newRatio = ticks.getSharesRatioInside(
            Tick.SharesRatioInsideParams({
                pnl: slot0.pnl,
                currentTick: slot1.tick,
                positionTick: positionTick
            })
        );
        return position_.value(newRatio);
    }

    function claimAllPosition(
        address[] calldata enterees,
        address[] calldata exitees,
        uint64 round,
        uint96 claimFee
    ) external {
        rebalance();

        ClaimLogic.ClaimPositionState memory state;

        for (uint i = 0; i < enterees.length; i++) {
            state.from = enterees[i];
            if (round != positionAllowance[state.from][msg.sender]) continue;

            state = ClaimLogic.mint(
                slot0,
                slot1,
                positions,
                ticks,
                tickBitmap,
                state,
                ClaimLogic.MintParams({
                    mint: mints[round][state.from],
                    round: round,
                    // from: from,
                    claimFee: claimFee
                })
            );
            // delete the mints to avoid double claiming
            delete mints[round][state.from];
        }

        for (uint i = 0; i < exitees.length; i++) {
            state.from = exitees[i];
            if (round != positionAllowance[state.from][msg.sender]) continue;

            ClaimLogic.burn(
                slot0,
                slot1,
                positions,
                ticks,
                tickBitmap,
                state,
                ClaimLogic.BurnParams({
                    burn: burns[round][state.from],
                    round: round,
                    // roundAllowed: uint64(positionAllowance[from][msg.sender]),
                    // from: state.from,
                    claimFee: claimFee
                })
            );

            // delete the burns to avoid double claiming
            delete burns[round][state.from];
        }

        _swapWithDebt(int96(poolDebt) + state.amountToSwap, false);

        // send the bot fees to the bot
        if (state.botFees > 0) {
            TransferHelper.safeTransferETH(msg.sender, state.botFees);
        }
    }

    function mint(
        int24 positionTick,
        address claimer
    ) external payable override {
        uint96 amountSent = uint96(msg.value);
        uint64 oracleLastRound = oracle.getLastRound();

        // lock the amount sent
        mints[oracleLastRound][msg.sender] = positionTick.packMint(amountSent);

        if (claimer != msg.sender) {
            positionAllowance[msg.sender][claimer] = oracleLastRound;
        }

        emit Mint(msg.sender, positionTick, oracleLastRound, amountSent);
    }

    function claimMint(uint64 round, address recipient) public override {
        (int24 positionTick, uint96 amountSent) = mints[round][msg.sender]
            .unpackMint();
        require(amountSent > 0, 'NES');

        _claimMint(positionTick, amountSent, round, msg.sender, recipient);

        emit ClaimedMint(msg.sender, positionTick, round, recipient);
    }

    function claimMintFrom(uint64 round, address from) external override {
        uint roundAllowed = positionAllowance[from][msg.sender];
        require(roundAllowed == round, 'NAR');

        (int24 positionTick, uint96 amountSent) = mints[round][from]
            .unpackMint();
        require(amountSent > 0, 'NES');

        _claimMint(positionTick, amountSent, round, from, from);

        emit ClaimedMint(from, positionTick, round, from);
    }

    function _claimMint(
        int24 positionTick,
        uint96 amountSent,
        uint64 round,
        address from,
        address recipient
    ) internal {
        uint64 lastRound = oracle.getLastRound();

        require(lastRound > round, 'NPR');
        // if the current round is higher than the entered round + 1, refund and cancel the entry
        if (lastRound != (round + 1)) {
            // pay back the locked eth
            TransferHelper.safeTransferETH(recipient, amountSent);
            delete mints[round][from];
            return;
        }

        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();

        // if depositing in the active range, liquidityActive will be positive
        (, int96 liquidityActive, ) = PositionLogic.mintPosition(
            slot0,
            slot1,
            positions,
            ticks,
            tickBitmap,
            PositionLogic.MintPositionParams({
                owner: recipient,
                positionTick: positionTick,
                tickSpacing: tickSpacing,
                liquidityDelta: uint96(msg.value)
            })
        );
        if (positionTick > slot1.rightMostInitializedTick) {
            slot1.rightMostInitializedTick = positionTick;
        }
        if (positionTick < slot1.leftMostInitializedTick) {
            slot1.leftMostInitializedTick = positionTick;
        }

        _swapWithDebt(int96(poolDebt) - liquidityActive, false);
    }

    function burn(
        int24 positionTick,
        uint128 shares_,
        address claimer
    ) external override {
        uint64 oracleLastRound = oracle.getLastRound();

        // lock the amount sent
        burns[oracleLastRound][msg.sender] = positionTick.packBurn(shares_);

        if (claimer != msg.sender) {
            positionAllowance[msg.sender][claimer] = oracleLastRound;
        }

        emit Burn(msg.sender, positionTick, oracleLastRound, shares_);
    }

    function claimBurn(uint64 round, address recipient) external override {
        (int24 positionTick, uint128 shares_) = burns[round][msg.sender]
            .unpackBurn();
        require(shares_ > 0, 'NES');

        uint64 lastRound = oracle.getLastRound();

        require(lastRound > round, 'NPR');
        // if the current round is higher than the entered round + 1, just cancel the burn
        if (lastRound != (round + 1)) {
            delete burns[round][msg.sender];
            return;
        }

        _claimBurn(positionTick, shares_, round, msg.sender, recipient);

        emit ClaimedBurn(msg.sender, positionTick, round, recipient);
    }

    function claimBurnFrom(uint64 round, address from) external override {
        uint roundAllowed = positionAllowance[from][msg.sender];
        require(roundAllowed == round, 'NAR');

        (int24 positionTick, uint128 shares_) = burns[round][from].unpackBurn();
        require(shares_ > 0, 'NES');

        uint64 lastRound = oracle.getLastRound();

        require(lastRound > round, 'NPR');
        // if the current round is higher than the entered round + 1, just cancel the burn
        if (lastRound != (round + 1)) {
            delete burns[round][from];
            return;
        }

        _claimBurn(positionTick, shares_, round, from, from);

        emit ClaimedBurn(from, positionTick, round, from);
    }

    function _claimBurn(
        int24 positionTick,
        uint128 shares_,
        uint64 round,
        address from,
        address recipient
    ) internal {
        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();

        // if removing some liquidity active, liquidityActive will be negative
        (int96 liquidityActive, int96 liquidityInactive) = PositionLogic
            .burnPosition(
                slot0,
                slot1,
                positions,
                ticks,
                tickBitmap,
                PositionLogic.BurnPositionParams({
                    owner: msg.sender,
                    positionTick: positionTick,
                    tickSpacing: tickSpacing,
                    shares: shares_
                })
            );

        // we can't secure more liquidities than the liquidity active before the burn
        // this is to avoid rounding error that could happen in burnPosition method
        if (uint96(-liquidityActive) > slot0.totalLiquidities) {
            liquidityActive = -int96(slot0.totalLiquidities);
        }

        _swapWithDebt(int96(poolDebt) - liquidityActive, false);

        TransferHelper.safeTransferETH(
            recipient,
            uint96(-liquidityInactive) + uint96(-liquidityActive)
        );
    }

    // TODO remove, test function only
    // function swap(int96 liquidityToMove) public {
    //     uint96 liquidityMoved = SwapLogic.swap(
    //         slot0,
    //         slot1,
    //         ticks,
    //         tickBitmap,
    //         SwapLogic.SwapParams({
    //             amountToSwap: liquidityToMove,
    //             frLimit: liquidityToMove > 0
    //                 ? TickMath.MAX_TICK.iToFR()
    //                 : TickMath.MIN_TICK.iToFR(),
    //             tickSpacing: tickSpacing
    //         })
    //     );

    //     if (liquidityToMove > 0) {
    //         slot0.totalLiquidities += liquidityMoved;
    //     } else {
    //         // if liquidityToMove is negative, the debt was repaid already
    //         slot0.totalLiquidities -= liquidityMoved;
    //     }
    // }

    /// @notice utility function used to get a given user position
    // function position(
    //     int24 positionTick,
    //     address owner
    // ) external view returns (Position.Info memory) {
    //     return positions.get(owner, positionTick);
    // }

    function claimAllSwap(
        uint64[] calldata entries_,
        uint64[] calldata exits_,
        address recipient
    ) external {
        for (uint i = 0; i < entries_.length; i++) {
            claimEnter(entries_[i], recipient);
        }
        for (uint i = 0; i < exits_.length; i++) {
            claimExit(exits_[i], recipient);
        }
    }

    /// @notice used to bundle multiple entries/exits in a single call
    /// we can avoid doing a swap/trade and have it done once for all following trades
    /// we then mint/burn the shares for each trader
    /// @param enterees the address of all round enterers
    /// @param exitees the address of all round exiters
    /// @param round the round for which the claim is made
    /// @param claimFee the fixed fees to be collected by the sender, per claim
    function claimAllSwap(
        address[] calldata enterees,
        address[] calldata exitees,
        uint64 round,
        uint96 claimFee
    ) external override {
        ClaimLogic.ClaimState memory state;

        state.lastRound = oracle.getLastRound();

        // first of all rebalance the pool
        rebalance();

        for (uint i = 0; i < enterees.length; i++) {
            address from = enterees[i];
            uint roundAllowed = swapAllowance[from][msg.sender];
            if (roundAllowed != round) return;
            if (entries[round][from] == 0) return;

            state = ClaimLogic.enter(
                entries,
                shares,
                averageSharesValue,
                state,
                ClaimLogic.EnterParams({
                    round: round,
                    from: from,
                    amountSent: entries[round][from],
                    totalLiquidities: slot0.totalLiquidities,
                    totalShares: slot2.totalShares,
                    poolDebt: poolDebt,
                    fee: fee,
                    oracleFee: oracleFee
                }),
                claimFee
            );
        }
        for (uint i = 0; i < exitees.length; i++) {
            address from = exitees[i];
            uint roundAllowed = swapAllowance[from][msg.sender];
            if (roundAllowed != round) return;
            if (exits[round][from] == 0) return;

            uint128 shares_ = exits[round][from];

            uint96 sv = uint96(sharesValue(shares_));
            uint96 asv = uint96((shares_ * averageSharesValue[from]) / WAD);

            state = ClaimLogic.exit(
                exits,
                shares,
                state,
                ClaimLogic.ExitParams({
                    round: round,
                    from: from,
                    shares: shares_,
                    sv: sv,
                    asv: asv,
                    totalLiquidities: slot0.totalLiquidities,
                    poolDebt: poolDebt,
                    fee: fee,
                    oracleFee: oracleFee
                }),
                claimFee
            );
        }
        if (state.amountToSwap > 0) {
            _swapWithDebt(int96(poolDebt) + state.amountToSwap, true);

            Exit.accumulatePnL(
                slot0,
                slot1,
                ticks,
                state.lpPnL + int96(state.swapFees)
            );
        } else {
            Exit.accumulatePnL(
                slot0,
                slot1,
                ticks,
                state.lpPnL + int96(state.swapFees)
            );

            _swapWithDebt(int96(poolDebt) + state.amountToSwap, true);
        }
        if (state.sharesDiff > 0) {
            slot2.totalShares += uint128(state.sharesDiff);
        } else {
            slot2.totalShares -= uint128(-state.sharesDiff);
        }

        if (state.oracleFees > 0) {
            TransferHelper.safeTransferETH(address(oracle), state.oracleFees);
        }

        if (state.botFees > 0) {
            TransferHelper.safeTransferETH(msg.sender, state.botFees);
        }
    }

    /// @notice preview the impact of an enter on the pool for the trader, and how much shares they will receive
    /// @param swapIn the amount of token to swap, if positive we swap liquidities else we swap the derivative
    function previewEnter(
        int swapIn
    ) external view returns (Enter.PreviewResult memory) {
        return
            Enter.preview(
                slot0,
                slot1,
                ticks,
                tickBitmap,
                Enter.PreviewParams({
                    swapIn: swapIn,
                    decimals: oracle.getDecimals(oracleSlot),
                    fee: fee,
                    tickSpacing: tickSpacing,
                    accFR: _accumulatedFR(),
                    price: getPrice(),
                    lastPrice: slot2.lastPrice
                })
            );
    }

    /// @notice enter an OTC trade in the pool, this trade will be claimable at the next oracle price round
    /// @param claimer the address that will also be able to claim the enter later on (if none set to msg.sender)
    function enter(address claimer) external payable override {
        uint96 amountSent = uint96(msg.value);
        uint64 oracleLastRound = oracle.getLastRound();
        // lock the amount sent
        entries[oracleLastRound][msg.sender] += amountSent;

        if (claimer != msg.sender) {
            swapAllowance[msg.sender][claimer] = oracleLastRound;
        }
        emit Entered(msg.sender, oracleLastRound, claimer, amountSent);
    }

    /// @notice claim the minted shares for a given round
    /// this should not change the pool ratio, the shares diff between entry and settlement will be burned at the current pool ratio
    function claimEnter(uint64 round, address recipient) public override {
        uint96 amountSent = entries[round][msg.sender];
        require(amountSent > 0, 'NES');

        _claimEnter(amountSent, round, msg.sender, recipient);
    }

    function claimEnterFrom(uint64 round, address from) external override {
        uint roundAllowed = swapAllowance[from][msg.sender];
        require(roundAllowed == round, 'NAR');

        uint96 amountSent = entries[round][from];

        require(amountSent > 0, 'NES');
        // don't make use of recipient, set it to from
        _claimEnter(amountSent, round, from, from);
    }

    function _claimEnter(
        uint96 amountSent,
        uint64 round,
        address from,
        address recipient
    ) internal {
        uint64 lastRound = oracle.getLastRound();

        require(lastRound > round, 'NPR');
        // if the current round is higher than the entered round + 1, refund and cancel the entry
        if (lastRound != (round + 1)) {
            TransferHelper.safeTransferETH(recipient, amountSent);
            delete entries[round][from];
            emit ClaimedEnter(from, recipient, round);
            return;
        }

        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();

        (, int96 amountToSwap, uint96 swapFees, uint96 oracleFees) = ClaimLogic
            .compoundEnter(
                entries,
                shares,
                averageSharesValue,
                ClaimLogic.EnterParams({
                    round: round,
                    from: from,
                    amountSent: amountSent,
                    totalLiquidities: slot0.totalLiquidities,
                    totalShares: slot2.totalShares,
                    poolDebt: poolDebt,
                    fee: fee,
                    oracleFee: oracleFee
                })
            );

        _swapWithDebt(int96(poolDebt) + int96(amountToSwap), true);

        // settle the swapFees in the pool
        Exit.accumulatePnL(slot0, slot1, ticks, int96(swapFees));

        if (oracleFees > 0) {
            TransferHelper.safeTransferETH(address(oracle), oracleFees);
        }

        emit ClaimedEnter(from, recipient, round);
    }

    /// @notice preview the impact of an exit on the pool for the trader, and how much liquidity/derivative they will burn/receive
    /// @param swapIn the amount of token to swap, if positive we swap the derivative in else we swap the liquidities in
    function previewExit(
        int swapIn
    ) external view returns (Exit.PreviewResult memory) {
        return
            Exit.preview(
                slot1,
                slot2,
                ticks,
                tickBitmap,
                Exit.PreviewParams({
                    swapIn: swapIn,
                    sharesBalance: shares[msg.sender],
                    balance: balanceOf(msg.sender),
                    averageSharesValue: averageSharesValue[msg.sender],
                    fee: fee,
                    price: getPrice(),
                    pnl: slot0.pnl,
                    totalLiquidities: slot0.totalLiquidities,
                    // tickSpacing: tickSpacing,
                    accFR: _accumulatedFR(),
                    poolDebt: poolDebt
                })
            );
    }

    /// @notice exit the pool, burning the shares and receiving the collateral
    /// @param amount the amount of **derivative** to burn
    /// @param recipient the address to send the collateral to
    /// @param claimer the address that will also be able to actually claim the enter later on, if none set to msg.sender
    function exit(
        uint amount,
        address recipient,
        address claimer
    ) public override {
        // passing amount 0 will fully exit the trader position
        if (amount == 0) amount = balanceOf(msg.sender);

        // translate the amount of derivatives to shares
        uint128 shares_ = FixedPointMathLib
            .mulDivDown(amount, shares[msg.sender], balanceOf(msg.sender))
            .u128();

        uint sharesBalance = shares[msg.sender];

        require(shares_ <= sharesBalance, 'NES');

        // remove the shares from the sender balance, don't touch the total supply (keep them in the pool for now)
        shares[msg.sender] -= shares_;

        uint64 oracleLastRound = oracle.getLastRound();

        // lock the shares
        exits[oracleLastRound][recipient] += shares_;

        if (claimer != msg.sender) {
            swapAllowance[msg.sender][claimer] = oracleLastRound;
        }

        emit Exited(msg.sender, recipient, oracleLastRound, claimer, shares_);
    }

    function claimExit(uint64 round, address recipient) public override {
        uint128 shares_ = exits[round][msg.sender];

        require(shares_ > 0, 'NES');
        require(oracle.getLastRound() > round, 'NPR');

        // if the current round is higher than the entered round + 1, refund and cancel the exit
        if (oracle.getLastRound() != (round + 1)) {
            // refund the shares
            shares[msg.sender] += shares_;
            delete entries[round][msg.sender];
            emit ClaimedExit(msg.sender, recipient, round);
            return;
        }

        uint96 sv = sharesValue(shares_).u96();

        uint96 asv = FixedPointMathLib
            .mulDivDown(shares_, averageSharesValue[msg.sender], WAD)
            .u96();

        (
            int96 amountToSwap,
            int96 traderPnL,
            uint96 swapFees,
            uint96 oracleSwapFees,
            uint96 totalEarned
        ) = ClaimLogic.compoundExit(
                exits,
                ClaimLogic.ExitParams({
                    round: round,
                    from: msg.sender,
                    shares: shares_,
                    sv: sv,
                    asv: asv,
                    totalLiquidities: slot0.totalLiquidities,
                    poolDebt: poolDebt,
                    fee: fee,
                    oracleFee: oracleFee
                })
            );
        int96 liquidityProviderPnL = int96(swapFees) - traderPnL;
        // accumulate the trader PnL resulting from the price change
        Exit.accumulatePnL(slot0, slot1, ticks, liquidityProviderPnL);

        _swapWithDebt(int96(poolDebt) - amountToSwap, true);

        TransferHelper.safeTransferETH(recipient, totalEarned);

        if (oracleSwapFees > 0) {
            TransferHelper.safeTransferETH(address(oracle), oracleSwapFees);
        }

        // Cannot underflow because a user's balance
        // will never be larger than the total supply.
        unchecked {
            slot2.totalShares -= shares_;
        }
        // if all shares have been burnt, take it as an opportunity to erase all dust leftovers in the pool
        if (slot2.totalShares == 0) {
            slot1.tickRatio = 0;
            slot0.totalLiquidities = 0;
        }

        emit ClaimedExit(msg.sender, recipient, round);
    }

    /// @notice public function used to update price and accumulated FR of the pool
    /// on each rebalance, we'll try to repay the debt of the pool, if any
    /// can be called by anyone but only once by block
    function rebalance() public {
        uint64 price = getPrice();
        // just return if no price has been set ever, meaning the pool is still not activated yet
        // liquidities can already start to be deposited though
        if (price == 0) return;
        // if price is not 0 and lastPrice is 0, activate the pool by setting lastPrice to price
        if (slot2.lastPrice == 0) {
            slot2.lastPrice = price;
        }

        int96 liquidityToMove = LiquidityMath.rebalance(
            slot0.totalLiquidities + poolDebt,
            slot2.lastPrice,
            price
        );

        // if no time has passed and price did not change, do nothing
        if (block.timestamp - slot2.lastUpdate == 0 && liquidityToMove == 0) {
            // do nothing as no time has passed and price did not change
            return;
        }

        slot2.lastPrice = price;

        // mark a checkpoint before moving the liquidities around
        if (slot0.totalLiquidities == 0) {
            // always update lastUpdate, even if liquidityToMove and totalLiquidities is zero
            // because it will serve as a reference for the next rebalance, where totalLiquidities might then be positive
            slot2.lastUpdate = uint64(block.timestamp);
            return;
        }
        int96 accFR = _accumulatedFR();

        slot2.lastUpdate = uint64(block.timestamp);

        // pnl += (accFR * PRECISION) / int(totalLiquidities);
        // if the accumulated FR is positive, it is a gain for the pool, so we remove active liquidities (totalLiquidities)
        liquidityToMove -= accFR;

        if (poolDebt != 0) {
            // try to secure the pool debt if any
            liquidityToMove += int96(poolDebt);
        }
        // we do have to swap on each update to avoid inconsistencies with the value of the shares
        uint96 liquidityMoved = SwapLogic.swap(
            slot0,
            slot1,
            ticks,
            tickBitmap,
            SwapLogic.SwapParams({
                amountToSwap: liquidityToMove,
                frLimit: liquidityToMove > 0
                    ? slot1.rightMostInitializedTick.iToFR()
                    : slot1.leftMostInitializedTick.iToFR(),
                tickSpacing: tickSpacing
            })
        );

        if (liquidityToMove > 0) {
            poolDebt = uint96(liquidityToMove) - liquidityMoved;
            slot0.totalLiquidities += liquidityMoved;
        } else {
            // if liquidityToMove is negative, the debt was repaid already
            poolDebt = 0;
            slot0.totalLiquidities -= liquidityMoved;
        }
    }

    /// @notice internal utility function that will preform a swap and keep accounting of the pool debt as well
    /// @param amountToSwap the amount of liquidities to swap, the amountToSwap is concatenated with the current debt hence 'swapWithDebt'
    /// @param updateTTL if true, slot0.totalLiquidities will be updated
    function _swapWithDebt(int96 amountToSwap, bool updateTTL) internal {
        if (amountToSwap > 0) {
            // swapping left to right
            uint96 liquidityMoved = SwapLogic.swap(
                slot0,
                slot1,
                ticks,
                tickBitmap,
                SwapLogic.SwapParams({
                    amountToSwap: amountToSwap,
                    frLimit: slot1.rightMostInitializedTick.iToFR(),
                    tickSpacing: tickSpacing
                })
            );

            if (liquidityMoved != uint96(amountToSwap)) {
                uint96 newPoolDebt = uint96(amountToSwap) - liquidityMoved;

                slot0.totalLiquidities += poolDebt - newPoolDebt;
                poolDebt = newPoolDebt;
            } else {
                if (updateTTL) {
                    slot0.totalLiquidities += uint96(amountToSwap);
                }
            }
        } else if (amountToSwap < 0) {
            //if the swap result in a release of active liquidities, the debt has been resolved
            if (poolDebt != 0) {
                poolDebt = 0;
            }
            // release the added liquidities, swapping right to left
            uint96 liquidityMoved = SwapLogic.swap(
                slot0,
                slot1,
                ticks,
                tickBitmap,
                SwapLogic.SwapParams({
                    amountToSwap: amountToSwap,
                    frLimit: slot1.leftMostInitializedTick.iToFR(),
                    tickSpacing: tickSpacing
                })
            );
            if (updateTTL) {
                slot0.totalLiquidities -= liquidityMoved;
            }
        }
    }

    function _accumulatedFR() internal view returns (int96 frAccumulated) {
        // compute the fr from the tick
        int80 fr = slot1.tick.iToFR();
        frAccumulated = FixedPointMathLib
            .iMulDivDown(
                fr * int(block.timestamp - slot2.lastUpdate),
                slot0.totalLiquidities,
                FR_TIME_BASIS * 1e4 * TickMath.FR_PRECISION
            )
            .i96();
    }

    // function DOMAIN_SEPARATOR() public view virtual returns (bytes32) {
    //     return
    //         block.chainid == INITIAL_CHAIN_ID
    //             ? INITIAL_DOMAIN_SEPARATOR
    //             : computeDomainSeparator();
    // }

    // function computeDomainSeparator() internal view virtual returns (bytes32) {
    //     return
    //         keccak256(
    //             abi.encode(
    //                 keccak256(
    //                     'EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)'
    //                 ),
    //                 keccak256(bytes(name)),
    //                 keccak256('1'),
    //                 block.chainid,
    //                 address(this)
    //             )
    //         );
    // }

    /// @notice return the current user PnL
    /// @param user the address of the user
    // function traderPnL(address user) public view returns (int) {
    //     return
    //         int(sharesValueWithRebalance(shares[user])) -
    //         int(
    //             FixedPointMathLib.mulDivDown(
    //                 averageSharesValue[user],
    //                 shares[user],
    //                 1e18
    //             )
    //         );
    // }

    /// @notice return the balance of a trader, expressed in derivatives
    /// @param owner the address of the user balance
    function balanceOf(address owner) public view override returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                sharesValueWithRebalance(shares[owner]),
                10 ** oracle.getDecimals(oracleSlot),
                getPrice()
            );
    }

    function totalSupply() public view returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                sharesValueWithRebalance(slot2.totalShares),
                10 ** oracle.getDecimals(oracleSlot),
                getPrice()
            );
    }

    function approve(
        address spender,
        uint amount
    ) public override returns (bool) {
        allowance[msg.sender][spender] = amount;

        emit Approval(msg.sender, spender, amount);

        return true;
    }

    // @deprecated to be removed
    function sharesValue(uint shares_) internal view returns (uint) {
        if (slot2.totalShares == 0) return 0;
        return
            FixedPointMathLib.mulDivDown(
                shares_,
                slot0.totalLiquidities + poolDebt,
                slot2.totalShares
            );
    }

    /// @notice get the shares value, while applying a virtual rebalancing to the pool before, ie updating the accumulated FR and price change
    function sharesValueWithRebalance(
        uint shares_
    ) public view returns (uint96) {
        if (slot2.totalShares == 0) return 0;

        int96 liquidityToMove = LiquidityMath.rebalance(
            slot0.totalLiquidities + poolDebt,
            slot2.lastPrice,
            getPrice()
        );

        int96 accFR = _accumulatedFR();

        liquidityToMove -= accFR;

        uint96 ttl = slot0.totalLiquidities + poolDebt;

        if (liquidityToMove > 0) {
            ttl += uint96(liquidityToMove);
        } else if (liquidityToMove < 0) {
            ttl -= uint96(-liquidityToMove);
        }

        return
            FixedPointMathLib.mulDivDown(shares_, ttl, slot2.totalShares).u96();
    }

    function transfer(address to, uint amount) public override returns (bool) {
        // translate the amount passed in to shares or scaled tokens
        uint scaled = FixedPointMathLib.mulDivDown(
            amount,
            shares[msg.sender],
            balanceOf(msg.sender)
        );

        return _transferShares(to, scaled);
    }

    function _transferShares(address to, uint amount) public returns (bool) {
        // just let it underflow if amount is too high
        shares[msg.sender] -= amount;

        averageSharesValue[to] = _averageSharesValueOnTransfer(
            msg.sender,
            to,
            amount
        );
        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            shares[to] += amount;
        }

        emit Transfer(msg.sender, to, amount);

        return true;
    }

    function transferFrom(
        address sender,
        address recipient,
        uint amount
    ) public override returns (bool) {
        // translate the amount passed in to shares or scaled tokens
        uint scaled = FixedPointMathLib.mulDivDown(
            amount,
            shares[msg.sender],
            balanceOf(msg.sender)
        );

        return _transferSharesFrom(sender, recipient, scaled);
    }

    function _transferSharesFrom(
        address from,
        address to,
        uint amount
    ) public returns (bool) {
        uint allowed = allowance[from][msg.sender]; // Saves gas for limited approvals.

        if (allowed != type(uint).max)
            allowance[from][msg.sender] = allowed - amount;

        // just let it underflow if amount is higher than balance
        shares[from] -= amount;

        averageSharesValue[to] = _averageSharesValueOnTransfer(
            from,
            to,
            amount
        );
        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            shares[to] += amount;
        }

        emit Transfer(from, to, amount);

        return true;
    }

    // function permit(
    //     address owner,
    //     address spender,
    //     uint value,
    //     uint deadline,
    //     uint8 v,
    //     bytes32 r,
    //     bytes32 s
    // ) public virtual {
    //     require(deadline >= block.timestamp, 'PERMIT_DEADLINE_EXPIRED');

    //     // Unchecked because the only math done is incrementing
    //     // the owner's nonce which cannot realistically overflow.
    //     unchecked {
    //         address recoveredAddress = ecrecover(
    //             keccak256(
    //                 abi.encodePacked(
    //                     '\x19\x01',
    //                     DOMAIN_SEPARATOR(),
    //                     keccak256(
    //                         abi.encode(
    //                             keccak256(
    //                                 'Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)'
    //                             ),
    //                             owner,
    //                             spender,
    //                             value,
    //                             nonces[owner]++,
    //                             deadline
    //                         )
    //                     )
    //                 )
    //             ),
    //             v,
    //             r,
    //             s
    //         );

    //         require(
    //             recoveredAddress != address(0) && recoveredAddress == owner,
    //             'INVALID_SIGNER'
    //         );

    //         allowance[recoveredAddress][spender] = value;
    //     }

    //     emit Approval(owner, spender, value);
    // }

    /// @notice re-compute the average shares value (in case of a transfer)
    function _averageSharesValueOnTransfer(
        address from,
        address to,
        uint amount
    ) internal view returns (uint) {
        unchecked {
            return
                (shares[to] *
                    averageSharesValue[to] +
                    amount *
                    averageSharesValue[from]) / (shares[to] + amount);
        }
    }
}
