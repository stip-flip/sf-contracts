pragma solidity >=0.8.6;

import '@chainlink/interfaces/AggregatorV3Interface.sol';

import 'src/interfaces/IOracle.sol';
import 'src/libraries/SafeCast.sol';

contract PriceConsumer is IOracle {
    using SafeCast for uint;
    AggregatorV3Interface internal priceFeed;

    uint24 public override deviation;

    uint8 public override decimals;

    constructor(address aggregator, uint24 deviation_, uint8 decimals_) {
        priceFeed = AggregatorV3Interface(aggregator);
        deviation = deviation_; // the max deviation for this oracle in bps
        decimals = decimals_;
    }

    function _toConstantDecimals(uint256 price) internal view returns (uint64) {
        return ((price * 10 ** 6) / (10 ** decimals)).u64();
    }

    function getName() external view override returns (string memory) {
        return priceFeed.description();
    }

    /**
     * Returns the latest price
     */
    function getPrice() external view override returns (PriceData memory) {
        (
            uint80 roundID,
            int price,
            uint startedAt,
            uint timeStamp,
            uint80 answeredInRound
        ) = priceFeed.latestRoundData();
        return PriceData(_toConstantDecimals(uint(price)), timeStamp.u64());
    }
}
