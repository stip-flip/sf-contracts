pragma solidity >=0.8.6;

interface IOracle {
    function maxMedianDeviation() external view returns (uint24);

    // function decimals() external view returns (uint8[8] memory);

    function minStake() external view returns (uint256);

    // function description() external view returns (string memory);

    function setPrices(uint256 prices, uint64 block_) external;

    function lastPrice(
        uint8 slot
    ) external view returns (uint64 price, uint64 blocksSinceLastUpdate);

    function deposit(uint amount) external;

    function withdraw(uint amount) external;

    function claim(address recipient) external returns (uint accumulatedBounty);

    function slash(address user, uint64 block, uint8 slot) external;

    function getOracleFee() external view returns (uint24);
}
