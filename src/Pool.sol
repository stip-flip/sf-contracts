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
import './interfaces/IImplementor.sol';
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

    uint96 public oracleBounty;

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

    // total supply in shares
    uint private totalSupply_;

    mapping(address => uint) public shares;

    mapping(address => mapping(address => uint)) public override allowance;

    // for each user, we keep track of the average value of their shares
    // this let us compute their PnL easily.
    mapping(address => uint) internal averageSharesValue;

    // the debt for each user
    mapping(address => uint) public debt;

    mapping(address => uint) public nonces;

    /// @inheritdoc IPoolState
    mapping(int24 => Tick.Info) public override ticks;

    /// @inheritdoc IPoolState
    mapping(int16 => uint) public override tickBitmap;

    /// @inheritdoc IPoolState
    mapping(bytes32 => Position.Info) public override positions;

    // Block[] public blocks;

    // uint internal INITIAL_CHAIN_ID;

    // bytes32 internal INITIAL_DOMAIN_SEPARATOR;

    uint24 public constant COLLATERAL_RATIO = 110_00; // in bps (1e4)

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

        slot1.leftMostInitializedTick = TickMath.MAX_TICK - 1;
        slot1.rightMostInitializedTick = TickMath.MIN_TICK + 1;

        fee = fee_;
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
        // use index 0 of the block array as the block implementation
        // blocks.push(new Block());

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

    // /// @notice mine a new block, rebalance the pool
    // function mine() external {
    //     // verify that the oracle round is on par with the block height of the pool
    //     require(oracle.getLastRound() == blocks.length - 1, 'ORM'); // Oracle Round Mismatch
    //     // get the current block not yet mined
    //     Block block_ = blocks[blocks.length - 1];

    //     // rebalance the pool with the aggregated FR and price differential
    //     rebalance();

    //     // get the shares value of all the exitees
    //     uint totalSharesValue = sharesValue(block_.totalExits());

    //     // traderPnL to be reported in the pool
    //     int traderPnL = int(totalSharesValue) -
    //         int(
    //             FixedPointMathLib.mulDivUp(
    //                 block_.totalExits(),
    //                 averageExitRatio,
    //                 WAD
    //             )
    //         );

    //     // get the total swap fees
    //     uint swapFees = FixedPointMathLib.mulDivDown(
    //         block_.totalDeposits() + block_.totalExits(),
    //         fee,
    //         1e4
    //     );

    //     uint oracleFees = FixedPointMathLib.mulDivDown(
    //         swapFees,
    //         oracleFee,
    //         1e4
    //     );

    //     swapFees -= oracleFees;
    // }

    /// @notice get the last updated price submitted to the oracle, (not the last price of the pool)
    function getPrice() public view returns (uint64 price) {
        (price, ) = oracle.lastPrice(oracleSlot);
    }

    /// @inheritdoc IPoolActions
    function mint(
        address recipient,
        int24 tickLower,
        int24 tickUpper
    ) external payable override lock {
        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();

        (, int96 liquidityActive, ) = PositionLogic.mintPosition(
            slot0,
            slot1,
            positions,
            ticks,
            tickBitmap,
            PositionLogic.MintPositionParams({
                owner: recipient,
                tickLower: tickLower,
                tickUpper: tickUpper,
                tickSpacing: tickSpacing,
                liquidityDelta: int96(int(msg.value))
            })
        );

        if (tickLower < slot1.leftMostInitializedTick) {
            slot1.leftMostInitializedTick = tickLower;
        }
        if (tickUpper > slot1.rightMostInitializedTick) {
            slot1.rightMostInitializedTick = tickUpper;
        }

        int96 amountToSwap = int96(poolDebt) - liquidityActive;

        if (amountToSwap > 0) {
            // secure the missing liquidities, swapping left to right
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
            // decrease totalLiquidities as it has been increase in the previous swap
            // @todo check the overflow
            slot0.totalLiquidities -= uint96(amountToSwap);

            if (liquidityMoved != uint96(amountToSwap)) {
                poolDebt = uint96(amountToSwap) - liquidityMoved;
            }
            // there is the case where minting is used to compound the fees, in that case liquidityActive might increase
        } else if (amountToSwap < 0) {
            // increase totalLiquidities as it will be decreased in the following swap
            slot0.totalLiquidities += uint96(-amountToSwap);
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
        console.log(slot0.totalLiquidities);
        console.log(slot1.sharesPerTickX24);
        console.logInt(slot1.tick);
    }

    /// @inheritdoc IPoolActions
    /// @dev noDelegateCall is applied indirectly via _modifyPosition
    function burn(
        int24 tickLower,
        int24 tickUpper,
        uint96 liquidityAndPnL,
        address recipient
    ) public override lock {
        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();

        (, int liquidityActiveX24, ) = PositionLogic.burnPosition(
            slot0,
            slot1,
            positions,
            ticks,
            tickBitmap,
            PositionLogic.BurnPositionParams({
                owner: msg.sender,
                tickLower: tickLower,
                tickUpper: tickUpper,
                tickSpacing: tickSpacing,
                liquidityAndPnLDelta: -int96(liquidityAndPnL)
            })
        );

        int amountToSwapX24 = int96(poolDebt) - liquidityActiveX24;

        // if we are removing "active liquidities", ie liquidities below the current FR, swap them out
        if (amountToSwapX24 > 0) {
            slot0.totalLiquidities -= uint96(amountToSwapX24.fromX24());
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

            // if (liquidityMoved != uint96(-liquidityActive)) {
            //     poolDebt = uint96(-liquidityActive) - liquidityMoved;
            // }
            // there is the case where burning is used to compound the fees, in that case liquidityActive might increase
        } else if (amountToSwapX24 < 0) {
            slot0.totalLiquidities -= uint96(amountToSwap);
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

        TransferHelper.safeTransferETH(recipient, liquidityAndPnL);
    }

    function positionPnL(
        int24 tickLower,
        int24 tickUpper,
        address owner
    ) external view returns (int) {
        Position.Info storage position = positions.get(
            owner,
            tickLower,
            tickUpper
        );

        uint128 newRatio = ticks.getSharesRatioInside(
            tickBitmap,
            Tick.SharesRatioInsideParams({
                pnl: slot0.pnl,
                tick: slot1.tick,
                tickSpacing: tickSpacing,
                tickLower: tickLower,
                tickUpper: tickUpper,
                liquidity: position.liquidity
            })
        );

        return position.pnl(newRatio);
    }

    function positionValue(
        int24 tickLower,
        int24 tickUpper,
        address owner
    ) external view returns (uint) {
        Position.Info storage position = positions.get(
            owner,
            tickLower,
            tickUpper
        );

        uint128 newRatio = ticks.getSharesRatioInside(
            tickBitmap,
            Tick.SharesRatioInsideParams({
                pnl: slot0.pnl,
                tick: slot1.tick,
                tickSpacing: tickSpacing,
                tickLower: tickLower,
                tickUpper: tickUpper,
                liquidity: position.liquidity
            })
        );

        return position.value(newRatio);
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
                    getPrice()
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

        // compute the fr after such a swap

        SwapLogic.PreviewSwapState memory state = SwapLogic.PreviewSwapState({
            amountSpecifiedRemainingX24: 0, // setted up in the preview function
            fr: slot0.fr,
            tick: slot1.tick,
            sharesPerTickX24: slot1.sharesPerTickX24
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
                amountToSwap: int96(liquidities) -
                    int96(feeAmount) +
                    liquidityToMove +
                    accFR,
                frLimit: type(int80).max,
                tickSpacing: tickSpacing
            })
        );

        frAfter = state.fr;
    }

    function enter(
        uint96 amount,
        int80 frLimit,
        address recipient
    )
        external
        payable
        returns (uint96 liquidityMoved, uint feeAmount, uint oracleSwapFees)
    {
        console.log('enter');
        require(amount >= msg.value, 'AM');
        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();

        (liquidityMoved, feeAmount, oracleSwapFees) = Enter.swap(
            slot0,
            slot1,
            ticks,
            tickBitmap,
            Enter.SwapParams({
                amountToSwap: amount,
                frLimit: frLimit,
                tickSpacing: tickSpacing,
                fee: fee,
                oracleFee: oracleFee
            })
        );

        console.log(liquidityMoved, amount, feeAmount);

        // if the pool is drawn from liquidity providers, we revert to not create a poolDebt on trader entry
        require(liquidityMoved == amount, 'LIM');

        slot2.traderLiquidities += liquidityMoved;

        debt[recipient] += (liquidityMoved - msg.value);

        _mintShares(
            recipient,
            liquidityToShares(liquidityMoved - feeAmount - oracleSwapFees)
        );

        if (oracleSwapFees > 0) {
            // send the oracleFees (from the swap fee) to the oracle
            TransferHelper.safeTransferETH(address(oracle), oracleSwapFees);
        }

        console.logInt(slot1.tick);
    }

    /// @notice preview the impact of an exit on the pool for the trader, and how much liquidity/derivative they will burn/receive
    /// @param swapIn the amount of token to swap, if positive we swap the derivative in else we swap the liquidities in
    /// @return swapOut the amount of token swapped in, positive if expressed as derivative, negative if expressed as liquidities
    /// @return feeAmount the amount of fees paid
    /// @return frAfter the FR after the swap
    function previewExit(
        int swapIn
    ) external view returns (int swapOut, uint feeAmount, int80 frAfter) {
        // substract the swap fees from the swap amount and convert to an unsigned integer
        bool derivative = swapIn > 0;

        int liquidities;

        if (derivative) {
            liquidities = int96(
                LiquidityMath.balanceToLiquidity(uint(swapIn), getPrice())
            );
        } else {
            liquidities = -swapIn;
        }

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
            amountSpecifiedRemainingX24: 0, // setted up in the preview function
            fr: slot0.fr,
            tick: slot1.tick,
            sharesPerTickX24: slot1.sharesPerTickX24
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
                amountToSwap: liquidityToMove + accFR - liquidities.i96(),
                frLimit: type(int80).min,
                tickSpacing: tickSpacing
            })
        );

        frAfter = state.fr;
    }

    /// @notice exit the pool, burning the shares and receiving the collateral
    /// @param amount the amount of **derivative** to burn
    /// @param recipient the address to send the collateral to
    function exit(
        uint amount,
        address recipient
    )
        external
        returns (uint96 liquidityMoved, uint swapFees, uint oracleSwapFees)
    {
        // passing amount 0 will fully exit the trader position
        if (amount == 0) amount = balanceOf(msg.sender);

        // translate the amount of derivatives to shares
        uint shares_ = FixedPointMathLib.mulDivDown(
            amount,
            shares[msg.sender],
            balanceOf(msg.sender)
        );

        uint sharesBalance = shares[msg.sender];

        require(shares_ <= sharesBalance, 'NES');

        // mark a checkpoint and update the pool to the last price if not already done
        rebalance();

        uint sv = sharesValue(shares_);

        int traderPnl = int(sv) -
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
                amountToSwap: sv.u96(),
                frLimit: type(int80).min,
                tickSpacing: tickSpacing,
                fee: fee,
                oracleFee: oracleFee,
                pnlSnapshot: traderPnl.i96()
            })
        );
        // update the trader liquidities pro rata to the totalLiquidities moved,
        // in order to preserve the ratio trader/total before the swap
        slot2.traderLiquidities -= uint96(
            FixedPointMathLib.mulDivDown(
                liquidityMoved,
                slot2.traderLiquidities,
                slot0.totalLiquidities + liquidityMoved
            )
        );

        uint totalEarned;

        // reduce the debt pro rata to the amount of shares burned
        if (debt[msg.sender] > 0) {
            uint debtBurnt = FixedPointMathLib.mulDivDown(
                debt[msg.sender],
                shares_,
                sharesBalance
            );

            totalEarned =
                liquidityMoved -
                debtBurnt -
                swapFees -
                oracleSwapFees;

            debt[msg.sender] -= debtBurnt;
            // reduce the debt pro rata to the shares burned
        } else {
            totalEarned = liquidityMoved - swapFees - oracleSwapFees;
        }
        // burn the shares used in this swap
        _burnShares(msg.sender, shares_);

        // transfer the amount earned
        TransferHelper.safeTransferETH(recipient, totalEarned);

        if (oracleSwapFees > 0) {
            // send the oracleFees (from the swap fee) to the oracle
            TransferHelper.safeTransferETH(address(oracle), oracleSwapFees);
        }

        console.logInt(slot1.tick);
        console.log(slot0.totalLiquidities);
    }

    /// @notice public function used to update price and accumulated FR of the pool
    /// on each rebalance, we'll try to repay the debt of the pool, if any
    /// can be called by anyone but only once by block
    function rebalance() public {
        uint64 price = getPrice();
        int96 liquidityToMove = LiquidityMath.rebalance(
            slot0.totalLiquidities,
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
                    ? type(int80).max
                    : type(int80).min,
                tickSpacing: tickSpacing
            })
        );
        if (liquidityToMove > 0) {
            poolDebt = uint96(liquidityToMove) - liquidityMoved;
        } else {
            // if liquidityToMove is negative, the debt was repaid already
            poolDebt = 0;
        }
    }

    function _accumulatedFR() internal view returns (int96 frAccumulated) {
        frAccumulated = slot0.fr > 0
            ? int(
                FixedPointMathLib.mulDivUp(
                    uint80(slot0.fr) * (block.timestamp - slot2.lastUpdate),
                    slot0.totalLiquidities,
                    FR_TIME_BASIS * 1e4 * TickMath.FR_PRECISION
                )
            ).i96()
            : -int(
                FixedPointMathLib.mulDivUp(
                    uint80(-slot0.fr) * (block.timestamp - slot2.lastUpdate),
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

    /// @notice return the current user leverage in the pool
    /// @param user the address of the user
    function leverage(address user) public view returns (uint) {
        if (debt[user] == 0) return 0;
        return
            FixedPointMathLib.mulDivDown(
                sharesValueWithRebalance(shares[user]),
                1e18,
                sharesValueWithRebalance(shares[user]) - debt[user]
            );
    }

    /// @notice return the current user liquidation price
    /// @param user the address of the user
    function liquidationPrice(address user) public view returns (uint) {
        if (debt[user] == 0) return 0;
        return
            FixedPointMathLib.mulDivDown(
                FixedPointMathLib.mulDivDown(debt[user], COLLATERAL_RATIO, 1e4),
                1e18,
                sharesValueWithRebalance(shares[user])
            );
    }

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

    function isLiquidatable(address owner) public view returns (bool) {
        if (debt[owner] == 0) return false;
        return
            sharesValueWithRebalance(shares[owner]) <
            FixedPointMathLib.mulDivDown(debt[owner], COLLATERAL_RATIO, 1e4);
    }

    function balanceOf(address owner) public view override returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                sharesValueWithRebalance(shares[owner]) - debt[owner],
                1e6,
                getPrice()
            );
    }

    function totalSupply() public view returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                sharesValueWithRebalance(totalSupply_),
                1e6,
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
    function sharesValue(uint shares_) public view returns (uint) {
        // traderLiquidities cannot be equal to 0 if totalLiquidities is not null
        if (slot0.totalLiquidities == 0) return 0;
        return
            FixedPointMathLib.mulDivDown(
                shares_,
                slot0.totalLiquidities,
                slot2.traderLiquidities
            );
    }

    /// @notice get the shares value, while applying a virtual rebalancing to the pool before, ie updating the accumulated FR and price change
    function sharesValueWithRebalance(
        uint shares_
    ) internal view returns (uint) {
        if (slot2.traderLiquidities == 0) return 0;
        int96 liquidityToMove = LiquidityMath.rebalance(
            slot0.totalLiquidities,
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
            (accFR > 0 ? uint96(accFR) : uint96(-accFR));

        return
            FixedPointMathLib.mulDivDown(shares_, ttl, slot2.traderLiquidities);
    }

    function sharesToLiquidity(uint shares_) public view returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                shares_,
                slot0.totalLiquidities,
                slot2.traderLiquidities
            );
    }

    function liquidityToShares(uint liquidities) public view returns (uint) {
        return
            FixedPointMathLib.mulDivDown(
                liquidities,
                slot2.traderLiquidities,
                slot0.totalLiquidities
            );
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
        shares[msg.sender] -= amount;
        require(!isLiquidatable(msg.sender), 'UW');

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

        shares[from] -= amount;

        require(!isLiquidatable(msg.sender), 'UW');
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

    function _mintShares(address to, uint amount) internal virtual {
        totalSupply_ += amount;
        averageSharesValue[to] = _recomputeAverageSharesValue(to, amount);
        // Cannot overflow because the sum of all user
        // balances can't exceed the max uint256 value.
        unchecked {
            shares[to] += amount;
        }

        emit Transfer(address(0), to, amount);
    }

    function _burnShares(address from, uint amount) internal virtual {
        shares[from] -= amount;

        // Cannot underflow because a user's balance
        // will never be larger than the total supply.
        unchecked {
            totalSupply_ -= amount;
        }

        emit Transfer(from, address(0), amount);
    }
}
