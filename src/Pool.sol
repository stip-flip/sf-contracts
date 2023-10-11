// SPDX-License-Identifier: BUSL-1.1
pragma solidity >=0.8.6;

import './libraries/SafeCast.sol';
import './libraries/Tick.sol';
import './libraries/TickBitmap.sol';
import './libraries/Position.sol';
import './libraries/FinMath.sol';
import './libraries/TransferHelper.sol';
import './libraries/TickMath.sol';
import './libraries/LiquidityMath.sol';
import './libraries/SwapMath.sol';
import './interfaces/IOracle.sol';
import './interfaces/IPool.sol';
import './interfaces/IImplementor.sol';
import './tokens/PoolERC20.sol';

contract Pool is PoolERC20, IPool {
    using TickMath for int24;
    using TickMath for int;
    using SafeCast for uint;
    using SafeCast for int;
    using Tick for mapping(int24 => Tick.Info);
    using TickBitmap for mapping(int16 => uint);
    using Position for mapping(bytes32 => Position.Info);
    using Position for Position.Info;

    address public collateral;

    IOracle public oracle;

    // is the pool long or short exposure
    bool public long;

    /// @inheritdoc IPoolImmutables
    uint24 public override fee;

    /// @inheritdoc IPoolImmutables
    int24 public constant override tickSpacing = 10; // tickSpacing is always 0.1% on all markets

    int24 public leftMostInitializedTick;

    int24 public rightMostInitializedTick;

    uint128 public maxLiquidityPerTick;

    struct Slot0 {
        // the current FR
        int160 fr;
        // the current tick
        int24 tick;
        uint8 feeProtocol;
        // whether the pool is locked
        bool unlocked;
    }

    /// @inheritdoc IPoolState
    Slot0 public override slot0;

    // the pnl for all LPs, accumulated since pool creation, per unit of liquidity
    int public override pnl;

    uint public constant FR_TIME_BASIS = 1 days;

    // timestamp of the last fee update
    // @todo should be called last FR update
    uint public lastUpdate;

    // the last price of the pool
    uint public lastPrice;

    /// @inheritdoc IPoolState
    uint public override liquidityPerTickX24;

    /// @inheritdoc IPoolState
    mapping(int24 => Tick.Info) public override ticks;
    /// @inheritdoc IPoolState
    mapping(int16 => uint) public override tickBitmap;

    /// @inheritdoc IPoolState
    mapping(bytes32 => Position.Info) public override positions;

    /// @dev Mutually exclusive reentrancy protection into the pool to/from a method. This method also prevents entrance
    /// to a function before the pool is initialized. The reentrancy guard is required throughout the contract because
    /// we use balance checks to determine the payment status of interactions such as mint, swap and flash.
    modifier lock() {
        require(slot0.unlocked, 'LOK');
        slot0.unlocked = false;
        _;
        slot0.unlocked = true;
    }

    function initialize(
        uint24 fee_,
        address collateral_,
        address oracle_,
        string memory name_,
        bool long_
    ) external {
        require(slot0.unlocked == false, 'initialized');

        leftMostInitializedTick = TickMath.MAX_TICK - 1;
        rightMostInitializedTick = TickMath.MIN_TICK + 1;

        fee = fee_;
        collateral = collateral_;
        oracle = IOracle(oracle_);
        // initialize the ERC20 attached to that pool
        initialize(
            long_
                ? string(abi.encodePacked('stup-', name_))
                : string(abi.encodePacked('flip-', name_)),
            long_
                ? string(abi.encodePacked('s-', name_))
                : string(abi.encodePacked('f-', name_)),
            18
        );
        // @todo this should also be a constant
        maxLiquidityPerTick = Tick.tickSpacingToMaxLiquidityPerTick(
            tickSpacing
        );
        long = long_;

        //@todo see if we should rather check the block, as timestamp can easily be manipulated
        lastUpdate = block.timestamp;
        lastPrice = oracle.getPrice().price;

        slot0.unlocked = true;
    }

    /// @dev Common checks for valid tick inputs.
    function checkTicks(int24 tickLower, int24 tickUpper) private pure {
        require(tickLower < tickUpper, 'TLU');
        require(tickLower >= TickMath.MIN_TICK, 'TLM');
        require(tickUpper <= TickMath.MAX_TICK, 'TUM');
    }

    /// @dev Returns the block timestamp truncated to 32 bits, i.e. mod 2**32. This method is overridden in tests.
    function _blockTimestamp() internal view virtual returns (uint32) {
        return uint32(block.timestamp); // truncation is desired
    }

    struct ModifyPositionParams {
        // the address that owns the position
        address owner;
        // the lower and upper tick of the position
        int24 tickLower;
        int24 tickUpper;
        // any change in liquidityPerTick
        int128 liquidityDelta;
    }

    /// @notice get the last updated price submitted to the oracle, (not the last price of the pool)
    function getPrice() external view returns (PriceData memory) {
        return oracle.getPrice();
    }

    /// @inheritdoc IPoolActions
    function mint(
        address recipient,
        int24 tickLower,
        int24 tickUpper,
        uint128 amount
    ) external override lock {
        require(amount > 0);
        TransferHelper.safeTransferFrom(
            collateral,
            msg.sender,
            address(this),
            amount
        );

        // mark a checkpoint and update the pool to the last price if not already done
        updatePrice();

        (, int amount0Int, ) = _modifyPosition(
            ModifyPositionParams({
                owner: recipient,
                tickLower: tickLower,
                tickUpper: tickUpper,
                liquidityDelta: int128(amount)
            })
        );
        if (tickLower < leftMostInitializedTick) {
            leftMostInitializedTick = tickLower;
        }
        if (tickUpper > rightMostInitializedTick) {
            rightMostInitializedTick = tickUpper;
        }

        // increase totalLiquidities by the amount deposited to the left of the tick (which will be wiped out in the next swap)
        totalLiquidities += uint(amount0Int);

        if (amount0Int > 0) {
            _swap(-amount0Int, 0, leftMostInitializedTick.iToFR(), false);
        }

        // update the position's feeGrowthInsideLast
        positions
            .get(recipient, tickLower, tickUpper)
            .feeGrowthInsideLast = ticks.getFeeGrowthInside(
            tickBitmap,
            Tick.FeeGrowthInsideParams({
                pnl: pnl,
                tick: slot0.tick,
                tickSpacing: tickSpacing,
                tickLower: tickLower,
                tickUpper: tickUpper,
                liquidity: amount
            })
        );

        emit Mint(msg.sender, recipient, tickLower, tickUpper, amount);
    }

    /// @inheritdoc IPoolActions
    function collect(
        address recipient,
        int24 tickLower,
        int24 tickUpper,
        uint128 amountRequested
    ) public override lock returns (uint128 amount) {
        // we don't need to checkTicks here, because invalid positions will never have non-zero tokensOwed{0,1}
        Position.Info storage position = positions.get(
            msg.sender,
            tickLower,
            tickUpper
        );

        amount = int128(amountRequested) > position.tokensOwed
            ? position.tokensOwed > 0 ? uint128(position.tokensOwed) : 0
            : amountRequested;

        if (amount > 0) {
            TransferHelper.safeTransfer(collateral, recipient, uint(amount));
            position.tokensOwed -= int128(amount);
        }

        emit Collect(msg.sender, recipient, tickLower, tickUpper, amount);
    }

    /// @inheritdoc IPoolActions
    /// @dev noDelegateCall is applied indirectly via _modifyPosition
    function burn(
        int24 tickLower,
        int24 tickUpper,
        uint128 amount
    ) public override lock returns (int128) {
        // mark a checkpoint and update the pool to the last price if not already done
        updatePrice();
        (Position.Info storage position, int amount0Int, ) = _modifyPosition(
            ModifyPositionParams({
                owner: msg.sender,
                tickLower: tickLower,
                tickUpper: tickUpper,
                liquidityDelta: -int128(amount)
            })
        );

        // if we are removing "active liquidities", ie liquidities below the current FR, swap them out
        if (amount0Int < 0) {
            totalLiquidities -= uint(-amount0Int);
            _swap(-amount0Int, 0, leftMostInitializedTick.iToFR(), false);
        }

        position.tokensOwed = position.tokensOwed + int128(amount);

        emit Burn(msg.sender, tickLower, tickUpper, amount);

        return position.tokensOwed;
    }

    /// @inheritdoc IPoolActions
    function burnAndCollect(
        address recipient,
        int24 tickLower,
        int24 tickUpper,
        uint128 amount
    ) external override returns (uint128) {
        int128 tokensOwed = burn(tickLower, tickUpper, amount);
        return collect(recipient, tickLower, tickUpper, uint128(tokensOwed));
    }

    function positionPnL(
        int24 tickLower,
        int24 tickUpper,
        address owner
    ) external view returns (int) {
        Position.Info memory position = positions.get(
            owner,
            tickLower,
            tickUpper
        );

        // SwapMath.SwapState memory state = _previewUpdate();

        int fgi = ticks.getFeeGrowthInside(
            tickBitmap,
            Tick.FeeGrowthInsideParams({
                pnl: pnl,
                tick: slot0.tick,
                tickSpacing: tickSpacing,
                tickLower: tickLower,
                tickUpper: tickUpper,
                liquidity: position.liquidity
            })
        );
        return fgi - position.feeGrowthInsideLast;
    }

    function previewEnter(
        uint collateralAmount,
        uint amount,
        int160 frLimit
    )
        external
        view
        returns (
            uint liquidityMoved,
            uint feeAmount,
            uint shares,
            int160 frAfter
        )
    {
        require(amount >= collateralAmount, 'AM');
        // virtually update price and accumulated FR
        SwapMath.SwapState memory state = _previewUpdate();

        state.amountSpecifiedRemaining = amount;
        (liquidityMoved, feeAmount) = _previewSwap(
            state,
            int(amount),
            frLimit,
            true
        );
        uint tdl = traderLiquidities + totalLiquidities > 0
            ? ((liquidityMoved - feeAmount) * traderLiquidities) /
                totalLiquidities
            : (liquidityMoved - feeAmount);
        shares = state.totalLiquidities > 0
            ? ((liquidityMoved - feeAmount) * tdl) / state.totalLiquidities
            : (liquidityMoved - feeAmount);
        frAfter = state.fr;
    }

    function enter(
        uint collateralAmount,
        uint amount,
        int160 frLimit,
        address recipient
    ) external returns (uint liquidityMoved, uint feeAmount) {
        require(amount >= collateralAmount, 'AM');
        TransferHelper.safeTransferFrom(
            collateral,
            msg.sender,
            address(this),
            collateralAmount
        );

        // mark a checkpoint and update the pool to the last price if not already done
        updatePrice();

        (liquidityMoved, feeAmount) = _swap(int(amount), 0, frLimit, true);

        debt[recipient] += liquidityMoved - collateralAmount;
        _mint(recipient, sharesValue(liquidityMoved - feeAmount));
    }

    function previewExit(
        uint shares
    )
        external
        view
        returns (uint liquidityMoved, uint feeAmount, int160 frAfter, int pnl_)
    {
        SwapMath.SwapState memory state = _previewUpdate();
        // translate the shares to a liquidity amount
        uint sv = FixedPointMathLib.mulDivDown(
            shares,
            state.totalLiquidities,
            traderLiquidities
        );

        state.amountSpecifiedRemaining = sv;

        (liquidityMoved, feeAmount) = _previewSwap(
            state,
            -int(sv),
            type(int160).min,
            true
        );

        // the pnl is the difference between the amount of liquidities moved (minus the fees)
        // and the average shares value of the trader
        pnl_ =
            int(liquidityMoved - feeAmount) -
            int(
                FixedPointMathLib.mulDivUp(
                    shares,
                    averageSharesValue[msg.sender],
                    PRECISION
                )
            );

        frAfter = state.fr;
    }

    function exit(uint shares, address recipient) external {
        uint debt_ = debt[msg.sender];

        uint sharesBalance = balanceOf[msg.sender];

        require(shares <= sharesBalance, 'NES');

        // mark a checkpoint and update the pool to the last price if not already done
        updatePrice();

        uint sv = sharesValue(shares);
        int traderPnl = int(sv) -
            int(
                FixedPointMathLib.mulDivUp(
                    shares,
                    averageSharesValue[msg.sender],
                    PRECISION
                )
            );

        // increase the total pnl of the pool with the trader pnl
        pnl -= traderPnl > 0
            ? int(
                FixedPointMathLib.mulDivUp(
                    uint(traderPnl),
                    PRECISION,
                    totalLiquidities
                )
            )
            : -int(
                FixedPointMathLib.mulDivUp(
                    uint(-traderPnl),
                    PRECISION,
                    totalLiquidities
                )
            );

        (uint liquidityMoved, uint feeAmount) = _swap(
            -int(sv),
            -traderPnl,
            leftMostInitializedTick.iToFR(),
            true
        );

        uint totalEarned = liquidityMoved - feeAmount;

        // effects
        if (totalEarned > debt_) {
            // if totalEarned is more than the debt, we pocket some profit
            TransferHelper.safeTransfer(
                collateral,
                recipient,
                totalEarned - debt_
            );
            // if the debt is fully reimbursed, we delete it
            delete debt[msg.sender];
        } else {
            unchecked {
                debt[msg.sender] -= totalEarned;
            }
        }

        _burn(msg.sender, shares);
    }

    function updatePrice() public returns (int liquidityToMove) {
        PriceData memory p = oracle.getPrice();
        if (long) {
            liquidityToMove = p.price > lastPrice
                ? int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        p.price - lastPrice,
                        lastPrice
                    )
                )
                : -int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        lastPrice - p.price,
                        lastPrice
                    )
                );
        } else {
            liquidityToMove = p.price > lastPrice
                ? -int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        p.price - lastPrice,
                        lastPrice
                    )
                )
                : int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        lastPrice - p.price,
                        lastPrice
                    )
                );
        }
        if (liquidityToMove != 0) {
            lastPrice = p.price;
        }
        // mark a checkpoint before moving the liquidities around
        _update(liquidityToMove);
    }

    /// @dev Effect some changes to a position
    /// @param params the position details and the change to the position's liquidityPerTick to effect
    /// @return position a storage pointer referencing the position with the given owner and tick range
    /// @return amount0 the amount of token0 owed to the pool, negative if the pool should pay the recipient
    /// @return amount1 the amount of token1 owed to the pool, negative if the pool should pay the recipient
    function _modifyPosition(
        ModifyPositionParams memory params
    )
        private
        returns (Position.Info storage position, int amount0, int amount1)
    {
        checkTicks(params.tickLower, params.tickUpper);

        uint24 tickDelta = uint24(params.tickUpper - params.tickLower);

        int _pnl = pnl; // SLOAD for gas optimization
        Slot0 memory _slot0 = slot0; // SLOAD for gas optimization

        position = positions.get(
            params.owner,
            params.tickLower,
            params.tickUpper
        );
        if (params.liquidityDelta != 0) {
            bool flipped = ticks.update(
                tickBitmap,
                Tick.UpdateParams({
                    tick: params.tickLower,
                    currentTick: _slot0.tick,
                    tickSpacing: tickSpacing,
                    liquidityDelta: params.liquidityDelta,
                    tickDelta: tickDelta,
                    upper: false,
                    maxLiquidity: maxLiquidityPerTick,
                    pnl: _pnl
                })
            );
            if (flipped) {
                tickBitmap.flipTick(params.tickLower, tickSpacing);
            }
            flipped = ticks.update(
                tickBitmap,
                Tick.UpdateParams({
                    tick: params.tickUpper,
                    currentTick: _slot0.tick,
                    tickSpacing: tickSpacing,
                    liquidityDelta: params.liquidityDelta,
                    tickDelta: tickDelta,
                    upper: true,
                    maxLiquidity: maxLiquidityPerTick,
                    pnl: _pnl
                })
            );
            if (flipped) {
                tickBitmap.flipTick(params.tickUpper, tickSpacing);
            }
        }
        int feeGrowthInside = ticks.getFeeGrowthInside(
            tickBitmap,
            Tick.FeeGrowthInsideParams({
                pnl: _pnl,
                tick: _slot0.tick,
                tickSpacing: tickSpacing,
                tickLower: params.tickLower,
                tickUpper: params.tickUpper,
                liquidity: position.liquidity
            })
        );

        int liquidityDeltaPerTickX24;

        (amount0, amount1, liquidityDeltaPerTickX24) = TickMath.getAmounts(
            params.tickLower,
            params.tickUpper,
            params.liquidityDelta,
            _slot0.fr
        );

        if (params.liquidityDelta != 0) {
            if (
                _slot0.tick > params.tickLower && _slot0.tick < params.tickUpper
            ) {
                // current tick is inside the passed range
                uint liquidityBeforeX24 = liquidityPerTickX24; // SLOAD for gas optimization
                liquidityPerTickX24 = LiquidityMath.addDelta(
                    liquidityBeforeX24,
                    liquidityDeltaPerTickX24
                );
            }
        }

        position.update(params.liquidityDelta, feeGrowthInside);
    }

    /// @dev used by all preview function in order to rebalance the pool without impacting any storage variable
    function _previewUpdate()
        internal
        view
        returns (SwapMath.SwapState memory state)
    {
        // virtually update the pool to the latest price
        PriceData memory p = oracle.getPrice();
        int liquidityToMove;
        // if the pool is long, an increase in price means we need to secure more totalLiquidities for the traders,
        // so liquidityToMove is positive
        if (long) {
            liquidityToMove = p.price > lastPrice
                ? int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        p.price - lastPrice,
                        lastPrice
                    )
                )
                : -int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        lastPrice - p.price,
                        lastPrice
                    )
                );
        } else {
            liquidityToMove = p.price > lastPrice
                ? -int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        p.price - lastPrice,
                        lastPrice
                    )
                )
                : int(
                    FixedPointMathLib.mulDivUp(
                        totalLiquidities,
                        lastPrice - p.price,
                        lastPrice
                    )
                );
        }
        // add the accumulated FR to the liquidity to move
        liquidityToMove -= _accumulatedFR();
        bool zeroForOne = liquidityToMove < 0;
        state = SwapMath.SwapState({
            amountSpecifiedRemaining: uint(
                zeroForOne ? -liquidityToMove : liquidityToMove
            ),
            fr: slot0.fr,
            tick: slot0.tick,
            totalLiquidities: totalLiquidities,
            pnl: pnl,
            protocolFee: 0,
            liquidityPerTickX24: liquidityPerTickX24,
            feeAmount: 0
        });
        // cache the totalLiquidities after the rebalancing
        _previewSwap(
            state,
            liquidityToMove,
            zeroForOne ? type(int160).min : type(int160).max,
            false
        );
    }

    function _accumulatedFR() internal view returns (int frAccumulated) {
        // int accFR = (slot0.fr * int(timeElapsed) * int(totalLiquidities))
        //     .iFromFR() / (int(FR_TIME_BASIS) * FinMath.iBPS);

        frAccumulated = slot0.fr > 0
            ? int(
                FixedPointMathLib.mulDivUp(
                    uint160(slot0.fr) * (block.timestamp - lastUpdate),
                    totalLiquidities,
                    FR_TIME_BASIS * FinMath.uBPS * TickMath.FR_PRECISION
                )
            )
            : -int(
                FixedPointMathLib.mulDivUp(
                    uint160(-slot0.fr) * (block.timestamp - lastUpdate),
                    totalLiquidities,
                    FR_TIME_BASIS * FinMath.uBPS * TickMath.FR_PRECISION
                )
            );
    }

    /// @notice update the global fee accounting for this pool
    function _update(int liquidityToMove) internal {
        // if no time has passed and price did not change, do nothing
        if (block.timestamp - lastUpdate == 0 && liquidityToMove == 0) {
            // do nothing as no time has passed
            return;
        }
        if (totalLiquidities == 0) {
            // always update lastUpdate, even if liquidityToMove and totalLiquidities is zero
            lastUpdate = block.timestamp;
            return;
        }
        int accFR = _accumulatedFR();

        lastUpdate = block.timestamp;

        // pnl += (accFR * PRECISION) / int(totalLiquidities);
        // if the accumulated FR is positive, it is a gain for the pool, so we remove active liquidities (totalLiquidities)
        liquidityToMove -= accFR;

        // we do have to swap on each update to avoid inconsistencies with the value of the shares
        _swap(
            liquidityToMove,
            0,
            liquidityToMove > 0 ? type(int160).max : type(int160).min,
            false
        );
    }

    function _previewSwap(
        SwapMath.SwapState memory state,
        int amount,
        int160 frLimit,
        bool fees
    ) internal view returns (uint liquidityMoved, uint feeAmount) {
        Slot0 memory slot0Start = slot0;
        bool zeroForOne = amount < 0 ? true : false;

        SwapMath.SwapCache memory cache = SwapMath.SwapCache({
            amountSpecified: uint(zeroForOne ? -amount : amount),
            liquidityStartX24: liquidityPerTickX24,
            feeProtocol: 0 // @todo enable it eventually
        });

        if (zeroForOne) {
            frLimit = (frLimit < leftMostInitializedTick.iToFR() ||
                frLimit > slot0Start.fr)
                ? leftMostInitializedTick.iToFR()
                : frLimit;
        } else {
            frLimit = (frLimit > rightMostInitializedTick.iToFR() ||
                frLimit < slot0Start.fr)
                ? rightMostInitializedTick.iToFR()
                : frLimit;
        }

        SwapMath.previewSwap(
            state,
            SwapMath.SwapParams({
                frLimit: frLimit,
                tickSpacing: tickSpacing,
                fee: fees ? fee : 0,
                pnlSnapshot: 0,
                zeroForOne: zeroForOne
            }),
            ticks,
            tickBitmap
        );

        liquidityMoved = cache.amountSpecified - state.amountSpecifiedRemaining;
        feeAmount = state.feeAmount;
    }

    /// @notice move lquidity accross the fr range
    /// @param amount the amount of liquidity to move, zeroForOne if negative
    /// @param frLimit the max fr to move to
    /// @param fees whether or not to pay fees
    /// @return liquidityMoved the amount of liquidity moved
    /// @return feeAmount the amount of fees paid
    function _swap(
        int amount,
        int pnlSnapshot,
        int160 frLimit,
        bool fees
    ) internal returns (uint liquidityMoved, uint feeAmount) {
        Slot0 memory slot0Start = slot0;
        bool zeroForOne = amount < 0;

        SwapMath.SwapCache memory cache = SwapMath.SwapCache({
            amountSpecified: uint(zeroForOne ? -amount : amount),
            liquidityStartX24: liquidityPerTickX24,
            feeProtocol: 0 // @todo enable it eventually
        });

        SwapMath.SwapState memory state = SwapMath.SwapState({
            amountSpecifiedRemaining: uint(zeroForOne ? -amount : amount),
            fr: slot0Start.fr,
            tick: slot0Start.tick,
            totalLiquidities: totalLiquidities,
            pnl: pnl,
            protocolFee: 0,
            liquidityPerTickX24: liquidityPerTickX24,
            feeAmount: 0
        });

        if (zeroForOne) {
            frLimit = (frLimit < leftMostInitializedTick.iToFR() ||
                frLimit > slot0Start.fr)
                ? leftMostInitializedTick.iToFR()
                : frLimit;
        } else {
            frLimit = (frLimit > rightMostInitializedTick.iToFR() ||
                frLimit < slot0Start.fr)
                ? rightMostInitializedTick.iToFR()
                : frLimit;
        }

        SwapMath.swap(
            state,
            SwapMath.SwapParams({
                frLimit: frLimit,
                tickSpacing: tickSpacing,
                fee: fees ? fee : 0,
                pnlSnapshot: pnlSnapshot,
                zeroForOne: zeroForOne
            }),
            ticks,
            tickBitmap
        );

        // update tick and write an oracle entry if the tick change
        if (state.tick != slot0Start.tick) {
            (slot0.fr, slot0.tick) = (state.fr, state.tick);
        } else {
            // otherwise just update the price
            slot0.fr = state.fr;
        }

        // update liquidityPerTick if it changed
        if (cache.liquidityStartX24 != state.liquidityPerTickX24)
            liquidityPerTickX24 = state.liquidityPerTickX24;

        liquidityMoved = cache.amountSpecified - state.amountSpecifiedRemaining;

        if (fees) {
            if (zeroForOne) {
                // @todo this translate to shares minted
                traderLiquidities -= FixedPointMathLib.mulDivUp(
                    liquidityMoved,
                    traderLiquidities,
                    totalLiquidities
                );
            } else {
                traderLiquidities += totalLiquidities > 0
                    ? FixedPointMathLib.mulDivUp(
                        (liquidityMoved - state.feeAmount),
                        traderLiquidities,
                        totalLiquidities
                    )
                    : (liquidityMoved - state.feeAmount);
            }
        }

        totalLiquidities = state.totalLiquidities;

        feeAmount = state.feeAmount;
        pnl = state.pnl;

        emit Swap(
            liquidityMoved,
            state.fr,
            state.liquidityPerTickX24,
            state.tick
        );
        slot0.unlocked = true;
    }
}
