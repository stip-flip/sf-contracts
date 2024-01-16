pragma solidity >=0.8.6;

interface IOracle {
    function maxMedianDeviation() external view returns (uint24);

    function frequency() external view returns (uint24);

    function roundDuration() external view returns (uint24);

    /// initialisation timestamp
    function initialized() external view returns (uint64);

    function getDecimals(uint8 slot) external view returns (uint8);

    function minStake() external view returns (uint256);

    // function description() external view returns (string memory);

    function setPrices(uint256 prices, uint64 round) external;

    function lastPrice(
        uint8 slot
    ) external view returns (uint64 price, uint64 blocksSinceLastUpdate);

    function deposit() external payable;

    function withdraw(uint amount, address recipient) external;

    function claim(address recipient) external returns (uint accumulatedBounty);

    function slash(address user, uint64 block, uint8 slot) external;

    function getOracleFee() external view returns (uint24);
}
