pragma solidity >=0.8.6;

import '@chainlink/interfaces/AggregatorV3Interface.sol';

import 'src/interfaces/IOracle.sol';
import 'src/libraries/SafeCast.sol';

contract PriceConsumer is IOracle {
    using SafeCast for uint;
    AggregatorV3Interface internal priceFeed;

    uint24 public override frequency;

    uint24 public override roundDuration;

    uint64 public override initialized;

    uint8[8] private _decimals;

    uint256 public override minStake;

    string public description;

    constructor(
        address aggregator,
        uint24 deviation_,
        uint8[8] memory decimals_
    ) {
        priceFeed = AggregatorV3Interface(aggregator);
        _decimals = decimals_;
    }

    function getName() external view returns (string memory) {
        return priceFeed.description();
    }

    function setPrices(uint256 prices, uint64 block_) external override {
        // do nothing
    }

    function getDecimals(uint8 slot) external view override returns (uint8) {
        return _decimals[slot];
    }

    function getLastRound() external view override returns (uint64) {
        return 1;
    }

    /**
     * Returns the latest price
     */
    function lastPrice(uint8 slot) external view override returns (uint64) {
        (
            uint80 roundID,
            int price,
            uint startedAt,
            uint timeStamp,
            uint80 answeredInRound
        ) = priceFeed.latestRoundData();
        return uint64(int64(price));
    }

    function lastPrice(
        uint64 round,
        uint8 slot
    ) external view override returns (uint64) {
        (
            uint80 roundID,
            int price,
            uint startedAt,
            uint timeStamp,
            uint80 answeredInRound
        ) = priceFeed.latestRoundData();
        return uint64(int64(price));
    }

    function lastPrice(
        uint8 slot,
        bool long,
        Leverage leverage
    ) external view returns (uint64 p) {
        (
            uint80 roundID,
            int price,
            uint startedAt,
            uint timeStamp,
            uint80 answeredInRound
        ) = priceFeed.latestRoundData();
        return uint64(int64(price));
    }

    function nextPrice(
        uint64 round,
        uint8 slot
    ) external view override returns (uint64) {
        (
            uint80 roundID,
            int price,
            uint startedAt,
            uint timeStamp,
            uint80 answeredInRound
        ) = priceFeed.latestRoundData();
        return uint64(int64(price));
    }

    function deposit() external payable override {
        // do nothing
    }

    function withdraw(uint amount, address recipient) external override {}

    function claim(
        address recipient
    ) external override returns (uint accumulatedBounty) {}

    // too send the actual swap fees
    receive() external payable {}
}
