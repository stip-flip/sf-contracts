pragma solidity >=0.8.6;
import '../interfaces/IOracle.sol';

import '../libraries/SafeCast.sol';

import 'forge-std/console.sol';

contract MockOracle is IOracle {
    using SafeCast for uint;
    uint128 internal price;
    uint128 internal timestamp;

    uint8[8] private _decimals = [18, 0, 0, 0, 0, 0, 0, 0];
    uint24 public override frequency = 1;
    uint24 public override roundDuration = 1;
    uint64 public override initialized = 0;
    uint public override minStake = 0;
    string public description = 'MockOracle';

    function setDecimals(uint8[8] memory decimals_) external {
        _decimals = decimals_;
    }

    function getDecimals(uint8 slot) external view override returns (uint8) {
        return _decimals[0];
    }

    function _toConstantDecimals(
        uint256 price_
    ) internal view returns (uint64) {
        return ((price_ * 10 ** 6) / (10 ** _decimals[0])).u64();
    }

    function setPrices(uint256 prices, uint64 block_) external override {}

    function setPrice(uint price_) external {
        price = uint128(price_);
        timestamp = uint128(block.timestamp);
    }

    function getName() public pure returns (string memory) {
        return 'TST';
    }

    function lastPrice(
        uint8 slot
    ) external view override returns (uint64 price_) {
        return _toConstantDecimals(price);
    }

    function lastPrice(
        uint64 round,
        uint8 slot
    ) external view override returns (uint64 price_) {
        return _toConstantDecimals(price);
    }

    function nextPrice(
        uint64 round,
        uint8 slot
    ) external view override returns (uint64 price_) {
        return _toConstantDecimals(price);
    }

    function getLastRound() external view override returns (uint64) {
        return 1;
    }

    function deposit() external payable override {}

    function withdraw(uint amount, address recipient) external override {}

    function claim(
        address recipient
    ) external override returns (uint accumulatedBounty) {}
}
