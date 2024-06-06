// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity >=0.5.0;

import './erc20/IERC20Events.sol';
import './erc20/IERC20Minimal.sol';

interface IERC20 is IERC20Minimal, IERC20Events {}
