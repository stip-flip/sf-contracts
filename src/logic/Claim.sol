pragma solidity >=0.8.6;

import '../libraries/SafeCast.sol';
import '../libraries/FixedPointMathLib.sol';
import '../libraries/Constants.sol';
import '../libraries/TransferHelper.sol';
import '../libraries/Position.sol';
import '../libraries/Pack.sol';

import '../interfaces/IPool.sol';

import './Position.sol';

import 'forge-std/console.sol';

library ClaimLogic {
    using SafeCast for uint;
    using SafeCast for int;

    using Pack for int24;
    using Pack for bytes32;

    event ClaimedMint(
        address indexed owner,
        int24 indexed positionTick,
        uint64 indexed round,
        address recipient
    );

    event ClaimedBurn(
        address indexed owner,
        int24 indexed positionTick,
        uint64 indexed round,
        address recipient
    );

    event ClaimedEnter(
        address indexed sender,
        address indexed recipient,
        uint64 indexed round
    );

    event ClaimedExit(
        address indexed sender,
        address indexed recipient,
        uint64 indexed round
    );

    struct ClaimPositionState {
        int96 amountToSwap;
        uint96 botFees;
        address from;
        uint64 lastRound;
    }

    struct MintParams {
        bytes32 mint;
        uint64 round;
        uint96 claimFee;
    }

    function mint(
        IPool.Slot0 storage slot0,
        IPool.Slot1 storage slot1,
        mapping(bytes32 => Position.Info) storage positions,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        ClaimPositionState memory state,
        MintParams memory p
    ) external returns (ClaimPositionState memory) {
        (int24 positionTick, uint96 amountSent) = p.mint.unpackMint();
        if (amountSent == 0) return state;

        if (amountSent < p.claimFee) {
            state.botFees += amountSent;
            return state;
        } else {
            amountSent -= p.claimFee;
            state.botFees += p.claimFee;
        }

        // if the current round is higher than the entered round + 1,
        // it's a canceling
        // refund and cancel the mint
        if (state.lastRound != (p.round + 1)) {
            TransferHelper.safeTransferETH(state.from, amountSent);
            emit ClaimedMint(state.from, positionTick, p.round, state.from);
            return state;
        }
        // if we deposited in the active range, liquidityActive is positive, 0 otherwise
        (, int96 liquidityActive, ) = PositionLogic.mintPosition(
            slot0,
            slot1,
            positions,
            ticks,
            tickBitmap,
            PositionLogic.MintPositionParams({
                owner: state.from,
                positionTick: positionTick,
                tickSpacing: 10,
                liquidityDelta: amountSent
            })
        );

        state.amountToSwap -= liquidityActive;

        emit ClaimedMint(state.from, positionTick, p.round, state.from);

        return state;
    }

    struct BurnParams {
        bytes32 burn;
        uint64 round;
        // uint64 roundAllowed;
        // address from;
        uint96 claimFee;
    }

    function burn(
        IPool.Slot0 storage slot0,
        IPool.Slot1 storage slot1,
        mapping(bytes32 => Position.Info) storage positions,
        mapping(int24 => Tick.Info) storage ticks,
        mapping(int16 => uint) storage tickBitmap,
        ClaimPositionState memory state,
        BurnParams memory p
    ) external returns (ClaimPositionState memory) {
        (int24 positionTick, uint128 sharesBurned) = p.burn.unpackBurn();

        if (sharesBurned == 0) return state;

        if (state.lastRound != (p.round + 1)) {
            emit ClaimedBurn(state.from, positionTick, p.round, state.from);
            return state;
        }

        (int96 liquidityActive, int96 liquidityInactive) = PositionLogic
            .burnPosition(
                slot0,
                slot1,
                positions,
                ticks,
                tickBitmap,
                PositionLogic.BurnPositionParams({
                    owner: state.from,
                    positionTick: positionTick,
                    tickSpacing: 10,
                    shares: sharesBurned
                })
            );

        uint96 totalEarned = uint96(-liquidityActive - liquidityInactive);

        state.amountToSwap -= liquidityActive;

        if (totalEarned > p.claimFee) {
            TransferHelper.safeTransferETH(
                state.from,
                totalEarned - p.claimFee
            );
            state.botFees += p.claimFee;
        } else {
            state.botFees += totalEarned;
        }

        emit ClaimedBurn(state.from, positionTick, p.round, state.from);

        return state;
    }

    /// @notice Aggregate all the claim (mint and burn) in one call

    struct ClaimState {
        uint64 lastRound;
        uint96 oracleFees;
        uint96 swapFees;
        uint96 botFees;
        int96 amountToSwap;
        int96 lpPnL;
        int128 sharesDiff;
    }

    struct EnterParams {
        uint64 round;
        address from;
        address recipient;
        uint96 amountSent;
        uint96 totalLiquidities;
        uint128 totalShares;
        uint96 poolDebt;
        uint24 fee;
        uint24 oracleFee;
    }

    /// @notice this function is to be used in a loop containing many claims,
    /// it performs a claim on an enter, take the claim fees and mint the shares
    /// check the allowance and keep a state that will be shared between all the claims
    /// @param entries the entries mapping
    /// @param shares the shares mapping
    /// @param averageSharesValue the averageSharesValue mapping
    /// @param state The current state of the claim (claimAll)
    /// @param p the different function parameters
    /// @param claimFee the fee to be taken from the claim amount
    function enter(
        mapping(uint64 => mapping(address => uint96)) storage entries,
        mapping(address => uint) storage shares,
        mapping(address => uint) storage averageSharesValue,
        ClaimState memory state,
        EnterParams memory p,
        uint96 claimFee
    ) external returns (ClaimState memory) {
        if (p.amountSent <= claimFee) {
            state.botFees += p.amountSent;
            p.amountSent = 0;
            // bail out
            return state;
        } else {
            p.amountSent -= claimFee;
            state.botFees += claimFee;
        }
        // if the current round is higher than the entered round + 1, refund and cancel the entry
        if (state.lastRound != (p.round + 1)) {
            TransferHelper.safeTransferETH(p.from, p.amountSent);
            delete entries[p.round][p.from];
            emit ClaimedEnter(p.from, p.from, p.round);
            return state;
        }
        (
            uint128 sharesMinted,
            int96 amountToSwap,
            uint96 swapFees_,
            uint96 oracleFees_
        ) = compoundEnter(entries, shares, averageSharesValue, p);
        state.amountToSwap += amountToSwap;
        state.swapFees += swapFees_;
        state.oracleFees += oracleFees_;
        state.sharesDiff += int128(sharesMinted);

        emit ClaimedEnter(p.from, p.from, p.round);

        return state;
    }

    function compoundEnter(
        mapping(uint64 => mapping(address => uint96)) storage entries,
        mapping(address => uint) storage shares,
        mapping(address => uint) storage averageSharesValue,
        EnterParams memory p
    )
        public
        returns (
            uint128 sharesMinted,
            int96 amountToSwap,
            uint96 swapFees,
            uint96 oracleFees
        )
    {
        swapFees = FixedPointMathLib.mulDivDown(p.amountSent, p.fee, 1e4).u96();

        oracleFees = FixedPointMathLib
            .mulDivDown(swapFees, p.oracleFee, 1e4)
            .u96();

        p.amountSent -= swapFees;

        // remove the oracleFees from the swapFees, for not having them aggregating in the pool
        swapFees -= oracleFees;
        // amount to swap is the amountSent minus the fees, minus the swapFees that will coumpound in the previous liquidity
        amountToSwap += int96(p.amountSent) - int96(swapFees);

        if (p.totalShares == 0) {
            sharesMinted = p.amountSent;
        } else {
            sharesMinted = FixedPointMathLib
                .mulDivDown(
                    p.amountSent,
                    p.totalShares,
                    p.totalLiquidities + p.poolDebt
                )
                .u128();
        }
        averageSharesValue[p.recipient] = averageSharesValueOnEnter(
            shares,
            averageSharesValue,
            p.from,
            sharesMinted,
            p.amountSent
        );

        shares[p.recipient] += sharesMinted;

        delete entries[p.round][p.from];
    }

    function averageSharesValueOnEnter(
        mapping(address => uint) storage shares,
        mapping(address => uint) storage averageSharesValue,
        address to,
        uint sharesMinted,
        uint amountSent
    ) internal view returns (uint) {
        return
            (shares[to] * averageSharesValue[to] + amountSent * WAD) /
            (shares[to] + sharesMinted);
    }

    struct ExitParams {
        uint64 round;
        uint128 shares;
        address from;
        uint96 sv;
        uint96 asv;
        uint96 totalLiquidities;
        uint96 poolDebt;
        uint24 fee;
        uint24 oracleFee;
    }

    function exit(
        mapping(uint64 => mapping(address => uint128)) storage exits,
        mapping(address => uint) storage shares,
        ClaimState memory state,
        ExitParams memory p,
        uint96 claimFee
    ) external returns (ClaimState memory) {
        if (p.shares == 0) return state;

        state.sharesDiff -= int128(p.shares);

        // if the current round is higher than the entered round + 1, refund and cancel the exit
        if (state.lastRound != (p.round + 1)) {
            // refund the shares
            shares[p.from] += p.shares;
            delete exits[p.round][p.from];
            emit ClaimedExit(p.from, p.from, p.round);
            return state;
        }
        (
            int96 amountToSwap,
            int96 traderPnL,
            uint96 swapFees,
            uint96 oracleFees,
            uint96 totalEarned
        ) = compoundExit(exits, p);

        state.swapFees += swapFees;
        state.oracleFees += oracleFees;
        state.amountToSwap -= amountToSwap;
        state.lpPnL -= traderPnL;

        if (totalEarned > claimFee) {
            TransferHelper.safeTransferETH(p.from, totalEarned - claimFee);
            state.botFees += claimFee;
        } else {
            state.botFees += totalEarned;
        }

        emit ClaimedExit(p.from, p.from, p.round);

        return state;
    }

    /// @notice Compute all the values for the exit claim, delete the claim and return the values
    /// @param exits the exits mapping
    /// @param p the different function parameters
    function compoundExit(
        mapping(uint64 => mapping(address => uint128)) storage exits,
        ExitParams memory p
    )
        public
        returns (
            int96 amountToSwap,
            int96 traderPnL,
            uint96 swapFees,
            uint96 oracleFees,
            uint96 totalEarned
        )
    {
        // apply the pool debt to the trader pnl
        traderPnL = FixedPointMathLib
            .iMulDivDown(
                int96(p.sv) - int96(p.asv),
                p.totalLiquidities,
                p.totalLiquidities + p.poolDebt
            )
            .i96();
        // apply the pool debt to the shares value
        uint96 svWithDebt = FixedPointMathLib
            .mulDivDown(
                p.sv,
                p.totalLiquidities,
                p.totalLiquidities + p.poolDebt
            )
            .u96();

        swapFees = FixedPointMathLib.mulDivDown(svWithDebt, p.fee, 1e4).u96();

        oracleFees = FixedPointMathLib
            .mulDivDown(swapFees, p.oracleFee, 1e4)
            .u96();

        totalEarned = uint96(int96(p.asv) + traderPnL - int96(swapFees));

        console.log('totalEarned', totalEarned, swapFees);
        console.logInt(traderPnL);

        swapFees -= oracleFees;

        // amountToSwap is equal to the shares value (with debt), minus the swapFees (accumulated in the liquidities prior to the swap),
        // minus the traderPnL (also substracted from the liquidities prior to the swap)
        amountToSwap = int96(p.sv) + int96(swapFees) - traderPnL;

        delete exits[p.round][p.from];
    }
}
