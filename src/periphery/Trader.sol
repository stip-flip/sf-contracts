pragma solidity ^0.8.6;

import '../interfaces/pool/IPoolActions.sol';
import '../libraries/TransferHelper.sol';

import '@openzeppelin/contracts/access/Ownable.sol';

///@notice Periphery contract used to automate trader claims
contract TraderPeriphery is Ownable {
    constructor() Ownable(msg.sender) {}

    /// @notice Aggregate all the swap claim (exit and entry) in one call
    /// these claims previously gave this contract allowance to claim on their behalf
    /// a fee is taken relative to the gasPrice and the gasLimit of the transaction
    /// @param enterees the addresses for which to claim enter trades
    /// @param exitees the addresses for which to claim exit trades
    /// @param round the round for which to claim
    /// @param pool the address of the pool
    function claimAllSwap(
        address[] calldata enterees,
        address[] calldata exitees,
        uint64 round,
        address pool
    ) public onlyOwner {
        // compute the claim fee per user depending on the gasPrice and the gasLimit
        uint96 claimFee = uint96(
            (tx.gasprice * gasleft()) / (enterees.length + exitees.length)
        );

        IPoolActions(pool).claimAllSwap(enterees, exitees, round, claimFee);
    }

    /// @notice Aggregate all the position claim (exit and entry) in one call
    /// these claims previously gave this contract allowance to claim on their behalf
    /// a fee is taken relative to the gasPrice and the gasLimit of the transaction
    /// @param enterees the addresses for which to claim the position minted
    /// @param exitees the addresses for which to claim the position burned
    /// @param round the round for which to claim
    /// @param pool the address of the pool
    function claimAllPosition(
        address[] calldata enterees,
        address[] calldata exitees,
        uint64 round,
        address pool
    ) public onlyOwner {
        // compute the claim fee per user depending on the gasPrice and the gasLimit
        uint96 claimFee = uint96(
            (tx.gasprice * gasleft()) / (enterees.length + exitees.length)
        );

        IPoolActions(pool).claimAllPosition(enterees, exitees, round, claimFee);
    }

    function harvest(address recipient) public onlyOwner {
        TransferHelper.safeTransferETH(recipient, address(this).balance);
    }

    receive() external payable {}
}
