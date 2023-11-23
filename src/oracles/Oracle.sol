pragma solidity >=0.8.6;

import '@solmate/utils/FixedPointMathLib.sol';

import '../interfaces/pool/IPoolActions.sol';
import '../interfaces/pool/IPoolState.sol';

import '../interfaces/IOracle.sol';

import '../libraries/TransferHelper.sol';
import '../constants/Constants.sol';

/// @notice Oracle contract, price are submitted on every block, by anyone
contract Oracle is IOracle {
    uint256 internal constant SLOT_0_MASK = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF00000000; // prettier-ignore
    uint256 internal constant SLOT_1_MASK = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF00000000FFFFFFFF; // prettier-ignore
    uint256 internal constant SLOT_2_MASK = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF00000000FFFFFFFFFFFFFFFF; // prettier-ignore
    uint256 internal constant SLOT_3_MASK = 0xFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF00000000FFFFFFFFFFFFFFFFFFFFFFFF; // prettier-ignore
    uint256 internal constant SLOT_4_MASK = 0xFFFFFFFFFFFFFFFFFFFFFFFF00000000FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF; // prettier-ignore
    uint256 internal constant SLOT_5_MASK = 0xFFFFFFFFFFFFFFFF00000000FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF; // prettier-ignore
    uint256 internal constant SLOT_6_MASK = 0xFFFFFFFF00000000FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF; // prettier-ignore
    uint256 internal constant SLOT_7_MASK = 0x00000000FFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFFF; // prettier-ignore

    uint24 public immutable override maxMedianDeviation;
    uint8[8] public decimals;

    /// the minimum stake required to submit a price
    uint public immutable override minStake;
    string public description;
    // /// @notice for each block, the average price that was submitted
    mapping(uint64 => uint256) public prices;
    /// @notice for each block, the weight of the average price that was submitted, each price submitter add on this weight
    mapping(uint64 => uint256) public weights;
    /// @notice for each oracle submitter, keep an history of their price submission, used only for slashing
    mapping(address => mapping(uint64 => uint256)) public userPrices;
    /// mana is acquired for each successful price update, and is used to compute the weight of each price submission
    mapping(address => uint256) public mana;
    /// each user has a stake corresponding to the amount of ETC deposited, that is used to compute the weight of each price submission
    mapping(address => uint256) public stakes;

    mapping(address => uint256) public debt;

    uint public totalStakesSupply;
    uint public totalManaSupply;

    uint internal accBountyPerShare;

    constructor(
        uint8[8] memory decimals_,
        uint24 maxMedianDeviation_,
        uint minStake_,
        string memory description_
    ) {
        maxMedianDeviation = maxMedianDeviation_;
        minStake = minStake_;
        decimals = decimals_;
        description = description_;
    }

    function getSlots(
        uint256 data
    ) internal pure returns (uint256[8] memory slots) {
        slots[0] = data & SLOT_0_MASK;
        slots[1] = (data & SLOT_1_MASK) >> 32;
        slots[2] = (data & SLOT_2_MASK) >> 64;
        slots[3] = (data & SLOT_3_MASK) >> 96;
        slots[4] = (data & SLOT_4_MASK) >> 128;
        slots[5] = (data & SLOT_5_MASK) >> 160;
        slots[6] = (data & SLOT_6_MASK) >> 192;
        slots[7] = (data & SLOT_7_MASK) >> 224;
    }

    function setSlots(
        uint256[8] memory slots
    ) internal pure returns (uint256 data) {
        data = slots[0];
        data |= slots[1] << 32;
        data |= slots[2] << 64;
        data |= slots[3] << 96;
        data |= slots[4] << 128;
        data |= slots[5] << 160;
        data |= slots[6] << 192;
        data |= slots[7] << 224;
    }

    function setPrices(uint256 prices_, uint64 block_) public override {
        // make sure the transaction was not late, revert otherwise
        require(block_ == uint64(block.number), 'OB');
        // the price provider must have some weight in the oracle, revert otherwise
        uint userWeight = getUserWeight(msg.sender);
        require(stakes[msg.sender] > minStake, 'Z');
        userPrices[msg.sender][block_] = prices_;
        uint256[8] memory averagePrices;
        if (prices[block_] != 0) {
            averagePrices = getSlots(prices[block_]);
            uint256[8] memory submittedPriced = getSlots(prices_);
            (prices[block_], weights[block_]) = averagePrice(
                averagePrices,
                weights[block_],
                submittedPriced,
                userWeight
            );
        } else {
            prices[block_] = prices_;
            weights[block_] = userWeight;
        }

        // for every successful price update, the oracle provider mint an amount of mana equal to the tx gas price
        mana[msg.sender] += tx.gasprice;
        totalManaSupply += tx.gasprice;

        // update the debt of the sender, so that we don't steal from the previous stackers
        debt[msg.sender] += FixedPointMathLib.mulDivDown(
            stakes[msg.sender] * tx.gasprice,
            accBountyPerShare,
            WAD
        );
    }

    /// @notice returns the last price submitted and the number of blocks since the last price update
    /// useful for pools to adjust their oracle bounty
    /// @param slot the slot to get the price from
    /// @return price_ the last price submitted, with 18 decimals, always
    /// @return blocksSinceLastUpdate the number of blocks since the last price update
    function lastPrice(
        uint8 slot
    )
        public
        view
        override
        returns (uint64 price_, uint64 blocksSinceLastUpdate)
    {
        uint64 i = 0;
        uint allPrices;
        while (allPrices == 0) {
            allPrices = prices[uint64(block.number) - i];
            i++;
        }
        return (
            uint64(
                FixedPointMathLib.mulDivDown(
                    uint32(getSlots(allPrices)[slot]),
                    1e6,
                    decimals[slot]
                )
            ),
            i
        );
    }

    function averagePrice(
        uint256[8] memory prices0,
        uint256 weight0,
        uint256[8] memory prices1,
        uint256 weight1
    ) internal pure returns (uint256 prices_, uint256 weight) {
        uint256[8] memory averagePrices;
        for (uint256 i = 0; i < 8; i++) {
            averagePrices[i] =
                (prices0[i] * weight0 + prices1[i] * weight1) /
                (weight0 + weight1);
        }
        prices_ = setSlots(averagePrices);
        weight = weight0 + weight1;
    }

    function getUserWeight(address user) public view returns (uint256) {
        // user weight is zero for the first price submission, this is normal
        return stakes[user] * mana[user];
    }

    /// @notice increase the user stake, will also claim the bounty attached if any
    function deposit(uint256 amount) public override {
        debt[msg.sender] += FixedPointMathLib.mulDivDown(
            amount * mana[msg.sender],
            accBountyPerShare,
            WAD
        );
        stakes[msg.sender] += amount;
        totalStakesSupply += amount;
    }

    /// @notice decrease the user stake, will also claim the bounty attached
    /// @param amount the amount of stake to withdraw
    function withdraw(uint256 amount) public override {
        debt[msg.sender] -= FixedPointMathLib.mulDivDown(
            amount * mana[msg.sender],
            accBountyPerShare,
            WAD
        );
        // just let it underflow if amount is more than the user stake
        stakes[msg.sender] -= amount;
        totalStakesSupply -= amount;
    }

    /// @notice claim the bounties in the pools, claiming the bounty will set your mana back to 0
    /// @param recipient the address that will receive the bounty
    /// @return accumulatedBounty the amount of bounty accumulated by the user
    function claim(
        address recipient
    ) public override returns (uint accumulatedBounty) {
        accumulatedBounty = FixedPointMathLib.mulDivDown(
            stakes[msg.sender] * mana[msg.sender],
            accBountyPerShare,
            WAD
        );
        totalManaSupply -= mana[msg.sender];
        mana[msg.sender] = 0;
        // debt is now 0 because setting mana to 0 effectively erase all its stakes
        // debt will be subsequently increase in the setPrice function
        debt[msg.sender] = 0;

        TransferHelper.safeTransferETH(recipient, accumulatedBounty);
    }

    /// @notice slashing happen anytime a user submit a price that is too far from the median price
    /// however, being slashed does not mean loosing all your stake, you will get slashed pro-rata to your divergeance on the medium price.
    /// your mana will be back to 0
    /// the amount slashed will go to the liquidator, the bounty unclaimed will be distributed to the other data provider
    function slash(address user, uint64 block_, uint8 slot) public override {
        // verify that the given user at the given block and at the given slot was indeed slashable
        // get the median price at this block and for this slot
        uint medianPrice = getSlots(prices[block_])[slot];
        // get the price actually submitted by
        uint priceSubmitted = getSlots(userPrices[user][block_])[slot];

        // make sure a price has been submitted
        require(priceSubmitted != 0, 'Z');

        uint divergeance = FixedPointMathLib.mulDivDown(
            priceSubmitted > medianPrice
                ? priceSubmitted - medianPrice
                : medianPrice - priceSubmitted,
            1e4,
            medianPrice
        );
        // if the price was close enough, don't slash
        require(divergeance > maxMedianDeviation, 'DIV');

        uint accumulatedBounty = FixedPointMathLib.mulDivDown(
            stakes[msg.sender] * mana[msg.sender],
            accBountyPerShare,
            WAD
        );

        uint amountSlashed = FixedPointMathLib.mulDivDown(
            stakes[user],
            divergeance,
            1e4
        );

        // set the mana back to 0
        totalManaSupply -= mana[user];
        mana[user] = 0;
        debt[user] = 0;

        if (totalStakesSupply * totalManaSupply > 0) {
            // send the bounty back to all the stackers
            accBountyPerShare += FixedPointMathLib.mulDivDown(
                accumulatedBounty,
                WAD,
                totalStakesSupply * totalManaSupply
            );
        }

        // send the slashed amount to the liquidator
        TransferHelper.safeTransferETH(msg.sender, amountSlashed);
    }

    // the oracle fee depends on the frequency of the oracle update, the more frequent the update, the lower the fee
    function getOracleFee() external view override returns (uint24) {
        uint24 i = 1;
        uint allPrices;
        while (allPrices == 0 && i < 50) {
            allPrices = prices[uint64(block.number) - i];
            i++;
        }
        // for each block without a price, we increase oracle fee by a percent
        return i * 100;
    }

    receive() external payable {
        if (totalStakesSupply * totalManaSupply > 0) {
            // increase the total bounty tracking of the oracle
            accBountyPerShare += FixedPointMathLib.mulDivDown(
                msg.value,
                WAD,
                totalStakesSupply * totalManaSupply
            );
        }
    }
}
