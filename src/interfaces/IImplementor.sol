pragma solidity ^0.8.0;

/// @title IImplementation
/// @notice Interface used by the factory for the implementation contracts
interface IImplementor {
    function poolImplementation() external view returns (address);
}
