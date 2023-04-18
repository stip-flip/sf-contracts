pragma solidity >=0.8.6;
import '../interfaces/IOracle.sol';

contract MockOracle is IOracle {
    uint128 internal price;
    uint128 internal timestamp;

    // NOTE" By default let's use ethers decimals
    uint8 public override decimals = 18;
    uint24 public override deviation = 500; // 5%

    function setDecimals(uint8 _decimals) external {
        decimals = _decimals;
    }

    function getDecimals() external view returns (uint8) {
        return decimals;
    }

    function setPrice(uint price_) external {
        price = uint128(price_);
        timestamp = uint128(block.timestamp);
    }

    function getName() public pure override returns (string memory) {
        return 'TST';
    }

    function getPrice() public view override returns (PriceData memory) {
        return PriceData({price: price, timestamp: timestamp});
    }
}
