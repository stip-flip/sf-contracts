pragma solidity >=0.8.6;
import '../interfaces/IOracle.sol';

import '../libraries/SafeCast.sol';

contract MockOracle is IOracle {
    using SafeCast for uint;
    uint128 internal price;
    uint128 internal timestamp;

    // NOTE" By default let's use ethers decimals
    uint8 public override decimals = 18;
    uint24 public override deviation = 5_00; // 5%

    function setDecimals(uint8 _decimals) external {
        decimals = _decimals;
    }

    function getDecimals() external view returns (uint8) {
        return decimals;
    }

    function _toConstantDecimals(
        uint256 price_
    ) internal view returns (uint64) {
        return ((price_ * 10 ** 6) / (10 ** decimals)).u64();
    }

    function setPrice(uint price_) external {
        price = uint128(price_);
        timestamp = uint128(block.timestamp);
    }

    function getName() public pure override returns (string memory) {
        return 'TST';
    }

    function getPrice() public view override returns (PriceData memory) {
        return
            PriceData({
                price: _toConstantDecimals(price),
                timestamp: uint(timestamp).u64()
            });
    }
}
