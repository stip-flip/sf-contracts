pragma solidity >=0.8.6;

interface IOracleView {
    function getLastRound() external view returns (uint64 lastRound);
}
