// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

import './pool/IPoolImmutables.sol';
import './pool/IPoolState.sol';
import './pool/IPoolDerivedState.sol';
import './pool/IPoolActions.sol';
import './pool/IPoolOwnerActions.sol';
import './pool/IPoolEvents.sol';

/// @title The interface for an S&F Pool
/// @dev The pool interface is broken up into many smaller pieces
interface IPool is
    IPoolImmutables,
    IPoolState,
    IPoolDerivedState,
    IPoolActions,
    IPoolEvents
{

}
