pragma solidity ^0.8.6;

import '../src/interfaces/IPool.sol';
import '../src/PoolFactory.sol';

import '../src/test/MockOracle.sol';
import '../src/test/MockERC20.sol';

import 'forge-std/Test.sol';
import 'forge-std/StdInvariant.sol';

contract PoolHandler {
    IPool public pool;

    constructor(IPool _pool) {
        pool = _pool;
    }

    function mint(int24 tickLower, int24 tickUpper, uint128 amount) external {
        pool.mint(tickLower, tickUpper, amount);
    }
}

contract PoolInvariant is Test, StdInvariant {
    MockERC20 mockERC20 = new MockERC20('TST');
    MockOracle mockOracle = new MockOracle();

    Pool long;

    constructor() {
        PoolFactory factory = new PoolFactory();

        (address short_, address long_) = factory.createMarket(
            address(mockERC20),
            mockOracle,
            'TST'
        );

        long = Pool(long_);

        mockERC20.approve(long_, type(uint256).max);

        // have only the first 10 addresses as senders and mint them some tokens
        for (uint i = 1; i < 11; i++) {
            vm.startPrank(vm.addr(i));
            mockERC20.mintFor(1_000_000 ether);
            vm.targetSender(vm.addr(i));
            vm.stopPrank();
        }
    }
}
