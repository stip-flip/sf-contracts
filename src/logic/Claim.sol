pragma solidity >=0.8.6;

import '../libraries/FixedPointMathLib.sol';
import '../libraries/Constants.sol';

import 'forge-std/console.sol';

library ClaimLogic {
    struct EnterParams {
        address recipient;
        uint64 round;
        uint32 nextPrice;
        uint32 entryPrice;
        uint8 oracleDecimals;
    }

    /// @notice claiming on enter means that the user will make up the difference in shares from the price he entered and the price he gets activated to
    /// as a result we burn/mint shares to the user and update the total shares
    /// and we swap the differnece in shares value between the entry price and the activation price
    /// @param entries all the unclaimed pool entries
    /// @param params the enter params
    function enter(
        mapping(uint64 => mapping(address => uint)) storage entries,
        EnterParams memory params
    ) external {
        // find the shares minted at entry for this user
        uint shares = entries[params.round][params.recipient];

        console.log(shares);
        require(shares != 0, 'NEF');

        // shares to burn/mint
        int sharesDiff = FixedPointMathLib.iMulDivDown(
            int32(params.nextPrice) - int32(params.entryPrice),
            shares,
            params.entryPrice
        );

        console.logInt(sharesDiff);

        int liquidityToSwap = FixedPointMathLib.iMulDivDown(
            sharesDiff,
            params.entryPrice,
            10 ** params.oracleDecimals
        );

        console.logInt(liquidityToSwap);
    }

    struct ExitParams {
        address recipient;
        uint64 round;
        uint32 nextPrice;
        uint32 exitPrice;
        uint8 oracleDecimals;
    }

    function exit(
        mapping(uint64 => mapping(address => uint)) storage exits,
        ExitParams memory params
    ) external {
        // find the shares minted at entry for this user
        uint earned = exits[params.round][params.recipient];

        console.log(earned);
        require(earned != 0, 'NEF');

        // shares to burn/mint
        int earnDiff = FixedPointMathLib.iMulDivDown(
            int32(params.nextPrice) - int32(params.exitPrice),
            earned,
            params.exitPrice
        );

        console.logInt(earnDiff);
    }
}
