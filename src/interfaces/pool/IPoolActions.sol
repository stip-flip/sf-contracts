// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

/// @title Permissionless pool actions
/// @notice Contains pool methods that can be called by anyone
interface IPoolActions {
    /// @notice Adds liquidity for the given recipient/tickLower/tickUpper position, create or update the position
    /// @param recipient The address for which the liquidity will be created
    /// @param positionTick The tick of the position in which to add liquidity
    function mint(address recipient, int24 positionTick) external payable;

    /// @notice Burn liquidity from the sender and account tokens owed for the liquidity to the position
    /// @dev Can be used to trigger a recalculation of fees owed to a position by calling with an amount of 0
    /// @dev Fees must be collected separately via a call to #collect
    /// @param positionTick The tick of the position for which to burn liquidity
    /// @param shares_ How much shares to burn
    /// @param recipient The address which will receive the tokens owed for the liquidity
    function burn(
        int24 positionTick,
        uint128 shares_,
        address recipient
    ) external;

    function enter(address recipient, address claimer) external payable;

    function claimAll(
        address[] calldata enterees,
        address[] calldata exitees,
        uint64 round,
        uint96 claimFee
    ) external;

    function claimEnter(uint64 round, address recipient) external;

    function claimEnterFrom(uint64 round, address from) external;

    function exit(uint amount, address recipient, address claimer) external;

    function claimExit(uint64 round, address recipient) external;

    /// @notice Collects the bounty for a data provider (oracle)
    // function claimOracleBounty(uint shares, address recipient) external;

    /// @notice Swap token0 for token1, or token1 for token0
    /// @dev The caller of this method receives a callback in the form of IUniswapV3SwapCallback#uniswapV3SwapCallback
    /// @param amountSpecified The amount of the swap, which implicitly configures the swap as exact input (positive), or exact output (negative)
    /// @param frLimit The Q64.96 sqrt price limit. If zero for one, the price cannot be less than this
    /// value after the swap. If one for zero, the price cannot be greater than this value after the swap
    /// @param fees Any data to be passed through to the callback
    /// @return liquidityMoved The delta of the balance of token0 of the pool, exact when negative, minimum when positive
    // function _swap(
    //     int256 amountSpecified,
    //     int160 frLimit,
    //     bool fees
    // ) internal returns (uint256 liquidityMoved, uint256 feeAmount);

    /// @notice Receive token0 and/or token1 and pay it back, plus a fee, in the callback
    /// @dev The caller of this method receives a callback in the form of IUniswapV3FlashCallback#uniswapV3FlashCallback
    /// @dev Can be used to donate underlying tokens pro-rata to currently in-range liquidity providers by calling
    /// with 0 amount{0,1} and sending the donation amount(s) from the callback
    /// @param recipient The address which will receive the token0 and token1 amounts
    /// @param amount0 The amount of token0 to send
    /// @param amount1 The amount of token1 to send
    /// @param data Any data to be passed through to the callback
    // function flash(
    //     address recipient,
    //     uint256 amount0,
    //     uint256 amount1,
    //     bytes calldata data
    // ) external;

    // /// @notice Increase the maximum number of price and liquidity observations that this pool will store
    // /// @dev This method is no-op if the pool already has an observationCardinalityNext greater than or equal to
    // /// the input observationCardinalityNext.
    // /// @param observationCardinalityNext The desired minimum number of observations for the pool to store
    // function increaseObservationCardinalityNext(
    //     uint16 observationCardinalityNext
    // ) external;
}
