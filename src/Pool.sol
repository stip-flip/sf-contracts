// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.8.6;

import './libraries/SafeCast.sol';
import './libraries/Tick.sol';
import './libraries/TickBitmap.sol';
import './libraries/Position.sol';
import './libraries/TransferHelper.sol';
import './libraries/TickMath.sol';
import './libraries/LiquidityMath.sol';
import './interfaces/IOracle.sol';
import './interfaces/IERC20.sol';
import './logic/Enter.sol';
import './logic/Exit.sol';
import './logic/Swap.sol';
import './logic/Position.sol';

contract Pool is IPool, IERC20 {
    using TickMath for int24;
    using TickMath for int;
    using SafeCast for uint;
    using SafeCast for int;
    using Tick for mapping(int24 => Tick.Info);
    using TickBitmap for mapping(int16 => uint);
    using Position for mapping(bytes32 => Position.Info);
    using Position for Position.Info;
    using PositionLogic for Position.Info;

    /// @inheritdoc IPoolState
    Slot0 public override slot0;

    /// @inheritdoc IPoolState
    Slot1 public override slot1;

    /// @inheritdoc IPoolState
    Slot2 public override slot2;

    // immutable variables (not mark as such because of the upgradeable nature of the pool)

    // the pool debt, ie the amount of liquidities that are not backed by collateral
    uint96 public poolDebt;

    IOracle public oracle;

    uint8 public oracleSlot;

    // @todo oracleFee should be defined by the oracle
    uint24 public oracleFee;

    /// @inheritdoc IPoolImmutables
    uint24 public override fee;

    /// @inheritdoc IPoolImmutables
    int24 public constant override tickSpacing = 10; // tickSpacing is always 0.1% on all markets

    string public name;

    string public symbol;

    uint8 public decimals;

    bool public long;

    // total supply in shares
    uint private totalSupply_;

    /// @notice on entry, keep a track of the shares minted at a given round, so that the claim can make up the difference
    mapping(uint64 => mapping(address => uint128)) public entries;

    /// @notice on exit, keep a track of the shares burned at a given round, so that the claim can make up the difference
    mapping(uint64 => mapping(address => uint96)) public exits;

    mapping(address => uint) public shares;

    mapping(address => mapping(address => uint)) public override allowance;

    // for each user, we keep track of the average value of their shares
    // this let us compute their PnL easily.
    mapping(address => uint) internal averageSharesValue;

    // mapping(address => uint) public nonces;

    /// @inheritdoc IPoolState
    mapping(int24 => Tick.Info) public override ticks;

    /// @inheritdoc IPoolState
    mapping(int16 => uint) public override tickBitmap;

    /// @inheritdoc IPoolState
    mapping(bytes32 => Position.Info) public override positions;

    // uint internal INITIAL_CHAIN_ID;

    // bytes32 internal INITIAL_DOMAIN_SEPARATOR;

    uint public constant FR_TIME_BASIS = 365 days; // a year

    /// @dev Mutually exclusive reentrancy protection into the pool to/from a method. This method also prevents entrance
    /// to a function before the pool is initialized. The reentrancy guard is required throughout the contract because
    /// we use balance checks to determine the payment status of interactions such as mint, swap and flash.
    modifier lock() {
        require(slot2.unlocked, 'LOK');
        slot2.unlocked = false;
        _;
        slot2.unlocked = true;
    }

    function initialize(
        uint24 fee_,
        address oracle_,
        uint8 oracleSlot_,
        string memory name_,
        bool long_
    ) external {
        require(slot2.unlocked == false, 'initialized');

        slot0.pnl = uint128(RAY);

        slot1.rightMostInitializedTick = TickMath.MIN_TICK + 1;
        slot1.leftMostInitializedTick = TickMath.MAX_TICK - 1;

        fee = fee_;
        long = long_;
        oracle = IOracle(oracle_);
        oracleSlot = oracleSlot_;

        //@todo see if we should rather check the block, as timestamp can easily be manipulated
        slot2.lastUpdate = uint64(block.timestamp);
        slot2.lastPrice = getPrice();

        // initialise the pool as an ERC20
        name = long_
            ? string(abi.encodePacked('stip-', name_))
            : string(abi.encodePacked('flip-', name_));

        symbol = long_
            ? string(abi.encodePacked('s-', name_))
            : string(abi.encodePacked('f-', name_));

        decimals = 18;

        // INITIAL_CHAIN_ID = block.chainid;
        // INITIAL_DOMAIN_SEPARATOR = computeDomainSeparator();

        slot2.unlocked = true;
    }

    /**
     * @dev Deploys and returns the address of a clone that mimics the behaviour of `implementation`.
     *
     * This function uses the create opcode, which should never revert.
     */
    // function clone(address implementation) internal returns (address instance) {
    //     /// @solidity memory-safe-assembly
    //     assembly {
    //         // Cleans the upper 96 bits of the `implementation` word, then packs the first 3 bytes
    //         // of the `implementation` address with the bytecode before the address.
    //         mstore(
    //             0x00,
    //             or(
    //                 shr(0xe8, shl(0x60, implementation)),
    //                 0x3d602d80600a3d3981f3363d3d373d3d3d363d73000000
    //             )
    //         )
    //         // Packs the remaining 17 bytes of `implementation` with the bytecode after the address.
    //         mstore(
    //             0x20,
    //             or(shl(0x78, implementation), 0x5af43d82803e903d91602b57fd5bf3)
    //         )
    //         instance := create(0, 0x09, 0x37)
    //     }
    // }

    /// @notice get the last updated price submitted to the oracle, (not the last price of the pool)
    function getPrice() public view returns (uint64 price) {
        price = oracle.lastPrice(oracleSlot);
        if (!long) {
            uint8 decimals_ = oracleDecimals();
            price = FixedPointMathLib
                .mulDivDown(10 ** decimals_, 10 ** decimals_, price)
                .u64();
        }
    }

    function oracleDecimals() public view returns (uint8) {
        return oracle.getDecimals(oracleSlot);
    }

    /// @inheritdoc IPoolActions
    function mint(
        address recipient,
        int24 positionTick
    ) external payable override lock {
        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();
        // if depositing in the active range, liquidityActive will be positive
        (, int96 liquidityActive, ) = PositionLogic.mintPosition(
            slot0,
            slot1,
            positions,
            ticks,
            tickBitmap,
            PositionLogic.MintPositionParams({
                owner: recipient,
                positionTick: positionTick,
                tickSpacing: tickSpacing,
                liquidityDelta: uint96(msg.value)
            })
        );
        if (positionTick > slot1.rightMostInitializedTick) {
            slot1.rightMostInitializedTick = positionTick;
        }
        if (positionTick < slot1.leftMostInitializedTick) {
            slot1.leftMostInitializedTick = positionTick;
        }

        int96 amountToSwap = int96(poolDebt) - liquidityActive;

        if (amountToSwap > 0) {
            // secure the missing liquidities (the debt still being higher than the liquidity deposited),
            // swapping left to right
            uint96 liquidityMoved = SwapLogic.swap(
                slot0,
                slot1,
                ticks,
                tickBitmap,
                SwapLogic.SwapParams({
                    amountToSwap: amountToSwap,
                    frLimit: slot1.rightMostInitializedTick.iToFR(),
                    tickSpacing: tickSpacing
                })
            );

            if (liquidityMoved != uint96(amountToSwap)) {
                uint96 newPoolDebt = uint96(amountToSwap) - liquidityMoved;
                // on a mint, the debt can only decrease
                slot0.totalLiquidities += poolDebt - newPoolDebt;
                poolDebt = newPoolDebt;
            }
        } else if (amountToSwap < 0) {
            //if the mint result in a release of active liquidities, the debt has been resolved
            if (poolDebt != 0) {
                poolDebt = 0;
            }
            // release the added liquidities, swapping right to left
            SwapLogic.swap(
                slot0,
                slot1,
                ticks,
                tickBitmap,
                SwapLogic.SwapParams({
                    amountToSwap: amountToSwap,
                    frLimit: slot1.leftMostInitializedTick.iToFR(),
                    tickSpacing: tickSpacing
                })
            );
        }
    }

    /// @inheritdoc IPoolActions
    /// @dev noDelegateCall is applied indirectly via _modifyPosition
    function burn(
        int24 positionTick,
        uint128 shares_,
        address recipient
    ) public override lock {
        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();

        // if removing some liquidity active, liquidityActive will be negative
        (int96 liquidityActive, int96 liquidityInactive) = PositionLogic
            .burnPosition(
                slot0,
                slot1,
                positions,
                ticks,
                tickBitmap,
                PositionLogic.BurnPositionParams({
                    owner: msg.sender,
                    positionTick: positionTick,
                    tickSpacing: tickSpacing,
                    shares: shares_
                })
            );

        // we can't secure more liquidities than the liquidity active before the burn
        if (uint96(-liquidityActive) > slot0.totalLiquidities) {
            liquidityActive = -int96(slot0.totalLiquidities);
        }

        int96 amountToSwap = int96(poolDebt) - liquidityActive;

        // secure the removed liquidities, swapping left to right
        uint96 liquidityMoved = SwapLogic.swap(
            slot0,
            slot1,
            ticks,
            tickBitmap,
            SwapLogic.SwapParams({
                amountToSwap: amountToSwap,
                frLimit: slot1.rightMostInitializedTick.iToFR(),
                tickSpacing: tickSpacing
            })
        );

        if (liquidityMoved != uint96(amountToSwap)) {
            uint96 newPoolDebt = uint96(amountToSwap) - liquidityMoved;
            // on a burn, the debt can only increase, totalLiquidities decreases on a burn as well
            slot0.totalLiquidities -= (newPoolDebt - poolDebt);
            poolDebt = newPoolDebt;
        }

        TransferHelper.safeTransferETH(
            recipient,
            uint96(-liquidityInactive) + uint96(-liquidityActive)
        );
    }

    // TODO remove, test function only
    // function swap(int96 liquidityToMove) public {
    //     uint96 liquidityMoved = SwapLogic.swap(
    //         slot0,
    //         slot1,
    //         ticks,
    //         tickBitmap,
    //         SwapLogic.SwapParams({
    //             amountToSwap: liquidityToMove,
    //             frLimit: liquidityToMove > 0
    //                 ? TickMath.MAX_TICK.iToFR()
    //                 : TickMath.MIN_TICK.iToFR(),
    //             tickSpacing: tickSpacing
    //         })
    //     );

    //     if (liquidityToMove > 0) {
    //         slot0.totalLiquidities += liquidityMoved;
    //     } else {
    //         // if liquidityToMove is negative, the debt was repaid already
    //         slot0.totalLiquidities -= liquidityMoved;
    //     }
    // }

    /// @notice utility function used to get a given user position
    function position(
        int24 positionTick,
        address owner
    ) external view returns (Position.Info memory) {
        return positions.get(owner, positionTick);
    }

    function positionPnL(
        int24 positionTick,
        address owner
    ) external view returns (int) {
        Position.Info storage position_ = positions.get(owner, positionTick);
        uint128 newRatio = ticks.getSharesRatioInside(
            Tick.SharesRatioInsideParams({
                pnl: slot0.pnl,
                currentTick: slot1.tick,
                positionTick: positionTick
            })
        );

        return position_.pnl(newRatio);
    }

    function positionValue(
        int24 positionTick,
        address owner
    ) external view returns (uint) {
        Position.Info storage position_ = positions.get(owner, positionTick);

        uint128 newRatio = ticks.getSharesRatioInside(
            Tick.SharesRatioInsideParams({
                pnl: slot0.pnl,
                currentTick: slot1.tick,
                positionTick: positionTick
            })
        );
        return position_.value(newRatio);
    }

    /// @notice preview the impact of an enter on the pool for the trader, and how much shares they will receive
    /// @param swapIn the amount of token to swap, if positive we swap liquidities else we swap the derivative
    /// @return swapOut the amount of token swapped out, negative if expressed as derivative, positive if expressed as liquidities
    /// @return feeAmount the amount of fees paid
    /// @return frAfter the FR after the swap
    function previewEnter(
        int swapIn
    ) external view returns (int swapOut, uint96 feeAmount, int80 frAfter) {
        // substract the swap fees from the swap amount and convert to an unsigned integer
        bool derivative = swapIn < 0;

        int liquidities;
        // if swapIn is expressed in underlying token, translate to liquidities at the last price
        if (derivative) {
            liquidities = int96(
                LiquidityMath.balanceToLiquidity(
                    FixedPointMathLib.mulDivDown(uint(-swapIn), 1e4 + fee, 1e4), // apply the swap fees to swap in
                    getPrice(),
                    oracle.getDecimals(oracleSlot)
                )
            );
        } else {
            liquidities = swapIn;
        }

        feeAmount = FixedPointMathLib
            .mulDivDown(uint(liquidities), fee, 1e4)
            .u96();

        if (derivative) {
            // swapOut expressed as liquidities
            swapOut = liquidities;
        } else {
            // swapOut expressed as derivative
            swapOut = -int(
                LiquidityMath.liquidityToBalance(
                    uint(swapIn).u96() - feeAmount,
                    getPrice()
                )
            );
        }

        SwapLogic.PreviewSwapState memory state = SwapLogic.PreviewSwapState({
            amountSpecifiedRemaining: 0, // setted up in the preview function
            tick: slot1.tick,
            tickRatio: slot1.tickRatio
        });

        int96 liquidityToMove = LiquidityMath.rebalance(
            slot0.totalLiquidities,
            slot2.lastPrice,
            getPrice()
        );

        int96 accFR = _accumulatedFR();

        state = SwapLogic.previewSwap(
            ticks,
            tickBitmap,
            state,
            SwapLogic.PreviewSwapParams({
                pnl: slot0.pnl,
                amountToSwap: int96(liquidities) -
                    int96(feeAmount) +
                    liquidityToMove +
                    accFR,
                frLimit: type(int80).max,
                tickSpacing: tickSpacing
            })
        );

        frAfter = state.tick.iToFR();
    }

    function enter(
        int80 frLimit,
        address recipient
    )
        external
        payable
        returns (uint96 liquidityMoved, uint feeAmount, uint oracleSwapFees)
    {
        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();

        (liquidityMoved, feeAmount, oracleSwapFees) = Enter.swap(
            slot0,
            slot1,
            ticks,
            tickBitmap,
            Enter.SwapParams({
                amountToSwap: uint96(msg.value),
                frLimit: frLimit,
                tickSpacing: tickSpacing,
                fee: fee,
                oracleFee: oracleFee
            })
        );

        // if the pool is drawn from liquidity providers, we revert to not create a poolDebt on trader entry
        require(
            (liquidityMoved + feeAmount + oracleSwapFees) >= msg.value,
            'LIM'
        );

        uint128 sharesMinted;
        if (slot2.totalShares == 0) {
            sharesMinted = liquidityMoved;
        } else {
            // update the totalShares of the pool
            sharesMinted = FixedPointMathLib
                .mulDivDown(
                    liquidityMoved,
                    slot2.totalShares,
                    slot0.totalLiquidities - liquidityMoved
                )
                .u128();
        }

        uint64 oracleLastRound = oracle.getLastRound();

        entries[oracleLastRound][recipient] += sharesMinted;

        // add the newly minted shares to the total supply
        slot2.totalShares += sharesMinted;

        if (oracleSwapFees > 0) {
            // send the oracleFees (from the swap fee) to the oracle
            TransferHelper.safeTransferETH(address(oracle), oracleSwapFees);
        }

        emit Entered(msg.sender, recipient, oracleLastRound, sharesMinted);
    }

    function claimEnter(uint64 round, address recipient) external {
        uint128 sharesMinted = entries[round][msg.sender];

        delete entries[round][msg.sender];

        uint64 nextPrice = oracle.nextPrice(round, oracleSlot);
        uint64 entryPrice = oracle.lastPrice(round, oracleSlot);

        // shares to burn/mint
        int128 sharesDiff = FixedPointMathLib
            .iMulDivDown(
                int64(nextPrice) - int64(entryPrice),
                sharesMinted,
                entryPrice
            )
            .i128();
        // temporarily update the total shares of the pool
        slot2.totalShares -= sharesMinted;
        // mint the shares to the recipient, update the average shares value and the total share of the pool
        _mintShares(recipient, uint128(int128(sharesMinted) + sharesDiff));

        int96 liquidityToSwap = FixedPointMathLib
            .iMulDivDown(
                sharesDiff,
                entryPrice,
                10 ** oracle.getDecimals(oracleSlot)
            )
            .i96();

        int96 amountToSwap = int96(poolDebt) + liquidityToSwap;

        _swapWithDebt(amountToSwap);

        emit ClaimedEnter(
            msg.sender,
            recipient,
            round,
            uint128(int128(sharesMinted) + sharesDiff)
        );
    }

    /// @notice preview the impact of an exit on the pool for the trader, and how much liquidity/derivative they will burn/receive
    /// @param swapIn the amount of token to swap, if positive we swap the derivative in else we swap the liquidities in
    /// @return swapOut the amount of token swapped in, positive if expressed as derivative, negative if expressed as liquidities
    /// @return feeAmount the amount of fees paid
    /// @return frAfter the FR after the swap
    function previewExit(
        int swapIn
    ) external view returns (int swapOut, uint feeAmount, int80 frAfter) {
        if (swapIn == 0) swapIn = int(balanceOf(msg.sender));
        // substract the swap fees from the swap amount and convert to an unsigned integer
        bool derivative = swapIn > 0;

        int liquidities;

        uint shares_;

        if (derivative) {
            shares_ = FixedPointMathLib.mulDivDown(
                uint(swapIn),
                shares[msg.sender],
                balanceOf(msg.sender)
            );

            liquidities = int(sharesValue(shares_));
        } else {
            liquidities = -swapIn;
            shares_ = FixedPointMathLib.mulDivDown(
                uint(liquidities),
                slot2.totalShares,
                slot0.totalLiquidities + poolDebt
            );
        }

        int traderPnL_ = liquidities -
            int(
                FixedPointMathLib.mulDivUp(
                    shares_,
                    averageSharesValue[msg.sender],
                    WAD
                )
            );

        feeAmount = FixedPointMathLib.mulDivDown(uint(liquidities), fee, 1e4);

        if (derivative) {
            // swapIn expressed as liquidities
            // @todo remove the fee amount
            swapOut = -liquidities;
        } else {
            // swapIn expressed as derivative
            // @todo remove the fee amount
            swapOut = int(
                LiquidityMath.liquidityToBalance(
                    uint(-swapIn).u96(),
                    getPrice()
                )
            );
        }

        // compute the fr after such a swap
        SwapLogic.PreviewSwapState memory state = SwapLogic.PreviewSwapState({
            amountSpecifiedRemaining: 0, // setted up in the preview function
            tick: slot1.tick,
            tickRatio: slot1.tickRatio
        });

        int96 priceRebalance = LiquidityMath.rebalance(
            slot0.totalLiquidities,
            slot2.lastPrice,
            getPrice()
        );

        int96 accFR = _accumulatedFR();

        state = SwapLogic.previewSwap(
            ticks,
            tickBitmap,
            state,
            SwapLogic.PreviewSwapParams({
                pnl: slot0.pnl,
                amountToSwap: FixedPointMathLib
                    .iMulDivDown(
                        -priceRebalance - accFR - liquidities,
                        slot0.totalLiquidities,
                        slot0.totalLiquidities + poolDebt
                    )
                    .i96(),
                frLimit: type(int80).min,
                tickSpacing: tickSpacing
            })
        );

        frAfter = state.tick.iToFR();
    }

    /// @notice exit the pool, burning the shares and receiving the collateral
    /// @param amount the amount of **derivative** to burn
    /// @param recipient the address to send the collateral to
    function exit(
        uint amount,
        address recipient
    )
        external
        returns (uint96 liquidityMoved, uint96 swapFees, uint96 oracleSwapFees)
    {
        // passing amount 0 will fully exit the trader position
        if (amount == 0) amount = balanceOf(msg.sender);
        // translate the amount of derivatives to shares
        uint128 shares_ = FixedPointMathLib
            .mulDivDown(amount, shares[msg.sender], balanceOf(msg.sender))
            .u128();

        uint sharesBalance = shares[msg.sender];

        require(shares_ <= sharesBalance, 'NES');

        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();

        uint96 sv = sharesValue(shares_).u96();

        int traderPnL_ = int96(sv) -
            int(
                FixedPointMathLib.mulDivUp(
                    shares_,
                    averageSharesValue[msg.sender],
                    WAD
                )
            );

        (liquidityMoved, swapFees, oracleSwapFees) = Exit.swap(
            slot0,
            slot1,
            ticks,
            tickBitmap,
            Exit.SwapParams({
                amountToSwap: FixedPointMathLib
                    .mulDivDown(
                        sv,
                        slot0.totalLiquidities,
                        slot0.totalLiquidities + poolDebt
                    )
                    .u96(),
                frLimit: slot1.leftMostInitializedTick.iToFR(),
                tickSpacing: tickSpacing,
                fee: fee,
                oracleFee: oracleFee,
                traderPnL: FixedPointMathLib
                    .iMulDivDown(
                        traderPnL_,
                        slot0.totalLiquidities,
                        slot0.totalLiquidities + poolDebt
                    )
                    .i96()
            })
        );

        uint96 totalEarned = sv - swapFees - oracleSwapFees;

        if (poolDebt != 0) {
            int96 pnlMissing = FixedPointMathLib
                .iMulDivDown(
                    traderPnL_,
                    poolDebt,
                    slot0.totalLiquidities + liquidityMoved + poolDebt
                )
                .i96();
            totalEarned = pnlMissing > 0
                ? totalEarned - uint96(pnlMissing)
                : totalEarned + uint96(-pnlMissing);
            // adjust the poolDebt as the trader took "the loss"
            poolDebt = uint96(
                FixedPointMathLib.mulDivDown(
                    poolDebt,
                    slot0.totalLiquidities,
                    slot0.totalLiquidities + liquidityMoved
                )
            );
        }

        // burn the shares used in this swap
        _burnShares(msg.sender, shares_);

        uint64 oracleLastRound = oracle.getLastRound();

        exits[oracleLastRound][recipient] += totalEarned;

        if (oracleSwapFees > 0) {
            // send the oracleFees (from the swap fee) to the oracle
            TransferHelper.safeTransferETH(address(oracle), oracleSwapFees);
        }

        emit Exited(msg.sender, recipient, oracleLastRound, totalEarned);
    }

    function claimExit(uint64 round, address recipient) external {
        uint96 earned = exits[round][msg.sender];

        delete exits[round][msg.sender];

        uint64 nextPrice = oracle.nextPrice(round, oracleSlot);
        uint64 exitPrice = oracle.lastPrice(round, oracleSlot);

        // difference in earning between the entry price and the exit price
        int96 earnDiff = FixedPointMathLib
            .iMulDivDown(int64(nextPrice) - int64(exitPrice), earned, exitPrice)
            .i96();

        // accumulate the trader PnL resulting from the price change
        Exit.accumulatePnL(slot0, slot1, ticks, -earnDiff);

        // if earnDiff is positive, we need to secure more liquidities, if negative we release some liquidities
        int96 amountToSwap = int96(poolDebt) + earnDiff;
        _swapWithDebt(amountToSwap);

        // adjust the actual earning for the exitee
        earned = uint96(int96(earned) + earnDiff);

        // transfer the amount earned
        TransferHelper.safeTransferETH(recipient, earned);

        emit ClaimedExit(msg.sender, recipient, round, earned);
    }

    /// @notice public function used to update price and accumulated FR of the pool
    /// on each rebalance, we'll try to repay the debt of the pool, if any
    /// can be called by anyone but only once by block
    function rebalance() public {
        uint64 price = getPrice();
        // just return if no price has been set ever, meaning the pool is still not activated yet
        // liquidities can already start to be deposited though
        if (price == 0) return;

        int96 liquidityToMove = LiquidityMath.rebalance(
            slot0.totalLiquidities + poolDebt,
            slot2.lastPrice,
            price
        );
        // if no time has passed and price did not change, do nothing
        if (block.timestamp - slot2.lastUpdate == 0 && liquidityToMove == 0) {
            // do nothing as no time has passed and price did not change
            return;
        }

        slot2.lastPrice = price;

        // mark a checkpoint before moving the liquidities around
        if (slot0.totalLiquidities == 0) {
            // always update lastUpdate, even if liquidityToMove and totalLiquidities is zero
            // because it will serve as a reference for the next rebalance, where totalLiquidities might now be positive
            slot2.lastUpdate = uint64(block.timestamp);
            return;
        }
        int96 accFR = _accumulatedFR();

        slot2.lastUpdate = uint64(block.timestamp);

        // pnl += (accFR * PRECISION) / int(totalLiquidities);
        // if the accumulated FR is positive, it is a gain for the pool, so we remove active liquidities (totalLiquidities)
        liquidityToMove -= accFR;

        if (poolDebt != 0) {
            // try to secure the pool debt if any
            liquidityToMove += int96(poolDebt);
        }
        // we do have to swap on each update to avoid inconsistencies with the value of the shares
        uint96 liquidityMoved = SwapLogic.swap(
            slot0,
            slot1,
            ticks,
            tickBitmap,
            SwapLogic.SwapParams({
                amountToSwap: liquidityToMove,
                frLimit: liquidityToMove > 0
                    ? slot1.rightMostInitializedTick.iToFR()
                    : slot1.leftMostInitializedTick.iToFR(),
                tickSpacing: tickSpacing
            })
        );
        if (liquidityToMove > 0) {
            poolDebt = uint96(liquidityToMove) - liquidityMoved;
            slot0.totalLiquidities += liquidityMoved;
        } else {
            // if liquidityToMove is negative, the debt was repaid already
            poolDebt = 0;
            slot0.totalLiquidities -= liquidityMoved;
        }
    }

    /// @notice internal utility function that will preform a swap and keep accounting of the pool debt as well
    function _swapWithDebt(int96 amountToSwap) internal {
        if (amountToSwap > 0) {
            // swapping left to right
            uint96 liquidityMoved = SwapLogic.swap(
                slot0,
                slot1,
                ticks,
                tickBitmap,
                SwapLogic.SwapParams({
                    amountToSwap: amountToSwap,
                    frLimit: slot1.rightMostInitializedTick.iToFR(),
                    tickSpacing: tickSpacing
                })
            );

            if (liquidityMoved != uint96(amountToSwap)) {
                uint96 newPoolDebt = uint96(amountToSwap) - liquidityMoved;

                slot0.totalLiquidities += poolDebt - newPoolDebt;
                poolDebt = newPoolDebt;
            }
        } else if (amountToSwap < 0) {
            //if the swap result in a release of active liquidities, the debt has been resolved
            if (poolDebt != 0) {
                poolDebt = 0;
            }
            // release the added liquidities, swapping right to left
            uint96 liquidityMoved = SwapLogic.swap(
                slot0,
                slot1,
                ticks,
                tickBitmap,
                SwapLogic.SwapParams({
                    amountToSwap: amountToSwap,
                    frLimit: slot1.leftMostInitializedTick.iToFR(),
                    tickSpacing: tickSpacing
                })
            );

            slot0.totalLiquidities -= liquidityMoved;
        }
    }

    function _accumulatedFR() internal view returns (int96 frAccumulated) {
        // compute the fr from the tick
        int80 fr = slot1.tick.iToFR();
        frAccumulated = fr > 0
            ? int(
                FixedPointMathLib.mulDivDown(
                    uint80(fr) * (block.timestamp - slot2.lastUpdate),
                    slot0.totalLiquidities,
                    FR_TIME_BASIS * 1e4 * TickMath.FR_PRECISION
                )
            ).i96()
            : -int(
                FixedPointMathLib.mulDivDown(
                    uint80(-fr) * (block.timestamp - slot2.lastUpdate),
                    slot0.totalLiquidities,
                    FR_TIME_BASIS * 1e4 * TickMath.FR_PRECISION
                )
            ).i96();
    }

    // function DOMAIN_SEPARATOR() public view virtual returns (bytes32) {
    //     return
    //         block.chainid == INITIAL_CHAIN_ID
    //             ? INITIAL_DOMAIN_SEPARATOR
    //             : computeDomainSeparator();
    // }

    // function computeDomainSeparator() internal view virtual returns (bytes32) {
    //     return
    //         keccak256(
    //             abi.encode(
    //                 keccak256(
    //                     'EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)'
    //                 ),
    //                 keccak256(bytes(name)),
    //                 keccak256('1'),
    //                 block.chainid,
    //                 address(this)
    //             )
    //         );
    // }

    /// @notice return the current user PnL
    /// @param user the address of the user
    function traderPnL(address user) public view returns (int) {
        return
            int(sharesValueWithRebalance(shares[user])) -
            int(
                FixedPointMathLib.mulDivDown(
                    averageSharesValue[user],
                    shares[user],
                    1e18
                )
            );
    }

    /// @notice return the balance of a trader, expressed in derivatives
    /// @param owner the address of the user balance
    function balanceOf(address owner) public view override returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                sharesValueWithRebalance(shares[owner]),
                10 ** oracle.getDecimals(oracleSlot),
                getPrice()
            );
    }

    function totalSupply() public view returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                sharesValueWithRebalance(slot2.totalShares),
                10 ** oracle.getDecimals(oracleSlot),
                getPrice()
            );
    }

    function approve(
        address spender,
        uint amount
    ) public override returns (bool) {
        allowance[msg.sender][spender] = amount;

        emit Approval(msg.sender, spender, amount);

        return true;
    }

    // @deprecated to be removed
    function sharesValue(uint shares_) internal view returns (uint) {
        if (slot2.totalShares == 0) return 0;
        return
            FixedPointMathLib.mulDivDown(
                shares_,
                slot0.totalLiquidities + poolDebt,
                slot2.totalShares
            );
    }

    /// @notice get the shares value, while applying a virtual rebalancing to the pool before, ie updating the accumulated FR and price change
    function sharesValueWithRebalance(uint shares_) public view returns (uint) {
        if (slot2.totalShares == 0) return 0;
        int96 liquidityToMove = LiquidityMath.rebalance(
            slot0.totalLiquidities + poolDebt,
            slot2.lastPrice,
            getPrice()
        );
        int96 accFR = _accumulatedFR();

        uint96 ttl = slot0.totalLiquidities +
            (
                liquidityToMove > 0
                    ? uint96(liquidityToMove)
                    : uint96(-liquidityToMove)
            ) +
            (accFR > 0 ? uint96(accFR) : uint96(-accFR)) +
            poolDebt;

        return FixedPointMathLib.mulDivDown(shares_, ttl, slot2.totalShares);
    }

    function transfer(address to, uint amount) public override returns (bool) {
        // translate the amount passed in to shares or scaled tokens
        uint scaled = FixedPointMathLib.mulDivDown(
            amount,
            shares[msg.sender],
            balanceOf(msg.sender)
        );

        return _transferShares(to, scaled);
    }

    function _transferShares(address to, uint amount) public returns (bool) {
        // just let it underflow if amount is too high
        shares[msg.sender] -= amount;

        averageSharesValue[to] = _recomputeAverageSharesValue(to, amount);
        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            shares[to] += amount;
        }

        emit Transfer(msg.sender, to, amount);

        return true;
    }

    function transferFrom(
        address sender,
        address recipient,
        uint amount
    ) public override returns (bool) {
        // translate the amount passed in to shares or scaled tokens
        uint scaled = FixedPointMathLib.mulDivDown(
            amount,
            shares[msg.sender],
            balanceOf(msg.sender)
        );

        return _transferSharesFrom(sender, recipient, scaled);
    }

    function _transferSharesFrom(
        address from,
        address to,
        uint amount
    ) public returns (bool) {
        uint allowed = allowance[from][msg.sender]; // Saves gas for limited approvals.

        if (allowed != type(uint).max)
            allowance[from][msg.sender] = allowed - amount;

        // just let it underflow if amount is higher than balance
        shares[from] -= amount;

        averageSharesValue[to] = _recomputeAverageSharesValue(to, amount);
        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            shares[to] += amount;
        }

        emit Transfer(from, to, amount);

        return true;
    }

    // function permit(
    //     address owner,
    //     address spender,
    //     uint value,
    //     uint deadline,
    //     uint8 v,
    //     bytes32 r,
    //     bytes32 s
    // ) public virtual {
    //     require(deadline >= block.timestamp, 'PERMIT_DEADLINE_EXPIRED');

    //     // Unchecked because the only math done is incrementing
    //     // the owner's nonce which cannot realistically overflow.
    //     unchecked {
    //         address recoveredAddress = ecrecover(
    //             keccak256(
    //                 abi.encodePacked(
    //                     '\x19\x01',
    //                     DOMAIN_SEPARATOR(),
    //                     keccak256(
    //                         abi.encode(
    //                             keccak256(
    //                                 'Permit(address owner,address spender,uint256 value,uint256 nonce,uint256 deadline)'
    //                             ),
    //                             owner,
    //                             spender,
    //                             value,
    //                             nonces[owner]++,
    //                             deadline
    //                         )
    //                     )
    //                 )
    //             ),
    //             v,
    //             r,
    //             s
    //         );

    //         require(
    //             recoveredAddress != address(0) && recoveredAddress == owner,
    //             'INVALID_SIGNER'
    //         );

    //         allowance[recoveredAddress][spender] = value;
    //     }

    //     emit Approval(owner, spender, value);
    // }

    function _recomputeAverageSharesValue(
        address to,
        uint amount
    ) internal view returns (uint) {
        unchecked {
            return
                FixedPointMathLib.mulDivDown(
                    FixedPointMathLib.mulDivDown(
                        shares[to],
                        averageSharesValue[to],
                        WAD
                    ) + sharesValue(amount),
                    WAD,
                    shares[to] + amount
                );
        }
    }

    function _mintShares(address to, uint128 amount) internal virtual {
        slot2.totalShares += amount;
        averageSharesValue[to] = _recomputeAverageSharesValue(to, amount);
        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            shares[to] += amount;
        }

        emit Transfer(address(0), to, amount);
    }

    function _burnShares(address from, uint128 amount) internal virtual {
        shares[from] -= amount;

        // Cannot underflow because a user's balance
        // will never be larger than the total supply.
        unchecked {
            slot2.totalShares -= amount;
        }
        // if all shares have been burnt, take it as an opportunity to erase all dust leftovers in the pool
        if (slot2.totalShares == 0) {
            slot1.tickRatio = 0;
            slot0.totalLiquidities = 0;
        }

        emit Transfer(from, address(0), amount);
    }
}
