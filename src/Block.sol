pragma solidity >=0.8.6;

import '@solmate/utils/FixedPointMathLib.sol';

import './libraries/Constants.sol';
import './interfaces/IOracleView.sol';
import './libraries/TransferHelper.sol';

/// @notice a block is a blob of transactions to be submitted at the next price to the pool
contract Block {
    // the amount of ETH being deposited to enter the pool
    mapping(address => uint) public deposits;
    // the amount of shares to be exited
    mapping(address => uint) public exits;

    uint public totalDeposits;
    uint public totalExits;

    /// @notice the average shares ratio for all exiters, used to compute the total pnl at rebalance
    uint averageExitRatio;

    /// @notice the ratio of the pool after the block was mined
    uint ratio;

    function claim(address recipient) external returns (uint claimed) {
        /// price not set
        require(ratio != 0, 'RNS');

        claimed = FixedPointMathLib.mulDivDown(exits[msg.sender], ratio, RAY);
        exits[msg.sender] = 0;
        TransferHelper.safeTransferETH(recipient, claimed);
    }
}
