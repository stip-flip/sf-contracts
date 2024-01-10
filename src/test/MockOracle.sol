pragma solidity >=0.8.6;
import '../interfaces/IOracle.sol';

import '../libraries/SafeCast.sol';

import 'forge-std/console.sol';

contract MockOracle is IOracle {
    using SafeCast for uint;
    uint128 internal price;
    uint128 internal timestamp;

    // NOTE" By default let's use ethers decimals
    uint8 public decimals = 18;
    uint24 public override maxMedianDeviation = 5_00; // 5%
    uint24 public override frequency = 1;
    uint24 public override roundDuration = 1;
    uint64 public override initialized = 0;
    uint public override minStake = 0;
    string public description = 'MockOracle';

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
    )
        external
        view
        override
        returns (uint64 price_, uint64 blocksSinceLastUpdate)
    {
        return (_toConstantDecimals(price), 1);
    }

    function deposit() external payable override {}

    function withdraw(uint amount, address recipient) external override {}

    function claim(
        address recipient
    ) external override returns (uint accumulatedBounty) {}

    function slash(address user, uint64 block, uint8 slot) external override {}

    function getOracleFee() external view override returns (uint24) {}
}
