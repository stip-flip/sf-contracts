pragma solidity >=0.8.6;

import '../libraries/SafeCast.sol';
import '../libraries/FixedPointMathLib.sol';
import '../libraries/Constants.sol';
import '../libraries/TransferHelper.sol';

import 'forge-std/console.sol';

library ClaimLogic {
    using SafeCast for uint;
    using SafeCast for int;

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
        uint96 amountSent;
        uint96 claimFee;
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
    /// @param state The current state of the claim (claimAll)
    /// @param p the different function parameters
    function enter(
        mapping(uint64 => mapping(address => uint96)) storage entries,
        mapping(address => uint) storage shares,
        mapping(address => uint) storage averageSharesValue,
        ClaimState memory state,
        EnterParams memory p
    ) external returns (ClaimState memory) {
        // check for overflow
        if (p.amountSent < p.claimFee) {
            state.botFees += p.amountSent;
            p.amountSent = 0;
            // bail out
            return state;
        } else {
            p.amountSent -= p.claimFee;
            state.botFees += p.claimFee;
        }
        // if the current round is higher than the entered round + 1, refund and cancel the entry
        if (state.lastRound != (p.round + 1)) {
            TransferHelper.safeTransferETH(p.from, p.amountSent);
            delete entries[p.round][p.from];
            emit ClaimedEnter(p.from, p.from, p.round);
            return state;
        }

        uint96 swapFees_ = FixedPointMathLib
            .mulDivDown(p.amountSent, p.fee, 1e4)
            .u96();

        uint96 oracleFees_ = FixedPointMathLib
            .mulDivDown(swapFees_, p.oracleFee, 1e4)
            .u96();

        p.amountSent -= swapFees_;

        // remove the oracleFees from the swapFees, for not having them aggregating in the pool
        swapFees_ -= oracleFees_;
        // amount to swap is the amountSent minus the fees, minus the swapFees that will coumpound in the previous liquidity
        state.amountToSwap += int96(p.amountSent) - int96(swapFees_);

        state.swapFees += swapFees_;
        state.oracleFees += oracleFees_;

        uint128 sharesMinted;

        if (p.totalLiquidities == 0) {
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
        averageSharesValue[p.from] = averageSharesValueOnEnter(
            shares,
            averageSharesValue,
            p.from,
            sharesMinted,
            p.amountSent
        );
        shares[p.from] += sharesMinted;

        state.sharesDiff += int128(sharesMinted);

        delete entries[p.round][p.from];

        emit ClaimedEnter(p.from, p.from, p.round);

        return state;
    }

    function averageSharesValueOnEnter(
        mapping(address => uint) storage shares,
        mapping(address => uint) storage averageSharesValue,
        address to,
        uint sharesMinted,
        uint amountSent
    ) internal view returns (uint) {
        return
            ((shares[to] * averageSharesValue[to] + amountSent) * WAD) /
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
        uint96 claimFee;
        uint24 fee;
        uint24 oracleFee;
    }

    function exit(
        mapping(uint64 => mapping(address => uint128)) storage exits,
        mapping(address => uint) storage shares,
        ClaimState memory state,
        ExitParams memory p
    ) external returns (ClaimState memory) {
        state.sharesDiff -= int128(p.shares);

        // if the current round is higher than the entered round + 1, refund and cancel the exit
        if (state.lastRound != (p.round + 1)) {
            // refund the shares
            shares[p.from] += p.shares;
            delete exits[p.round][p.from];
            emit ClaimedExit(p.from, p.from, p.round);
            return state;
        }
        // apply the pool debt to the trader pnl
        int96 traderPnL_ = FixedPointMathLib
            .iMulDivDown(
                int96(p.sv) - int96(p.asv),
                p.totalLiquidities,
                p.totalLiquidities + p.poolDebt
            )
            .i96();

        // apply the debt to the shares value
        uint96 amountToSwap_ = FixedPointMathLib
            .mulDivDown(
                p.sv,
                p.totalLiquidities,
                p.totalLiquidities + p.poolDebt
            )
            .u96();

        uint96 swapFees_ = FixedPointMathLib
            .mulDivDown(amountToSwap_, p.fee, 1e4)
            .u96();

        uint96 oracleFees_ = FixedPointMathLib
            .mulDivDown(swapFees_, p.oracleFee, 1e4)
            .u96();

        uint96 totalEarned = uint96(
            int96(p.asv) + traderPnL_ - int96(swapFees_)
        );

        swapFees_ -= oracleFees_;

        state.swapFees += swapFees_;

        state.oracleFees += oracleFees_;
        state.amountToSwap -= (int96(amountToSwap_) +
            int96(swapFees_) -
            traderPnL_);

        state.lpPnL -= traderPnL_;

        if (totalEarned > p.claimFee) {
            TransferHelper.safeTransferETH(p.from, totalEarned - p.claimFee);
            state.botFees += p.claimFee;
        } else {
            state.botFees += totalEarned;
        }

        delete exits[p.round][p.from];

        emit ClaimedExit(p.from, p.from, p.round);

        return state;
    }
}
