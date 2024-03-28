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

    // function mint(int24 positionTick, uint96 amount) external {
    //     pool.mint{value: 20 ether}(msg.sender, msg.sender, positionTick);
    // }
}

contract PoolInvariant is Test {
    MockERC20 mockERC20 = new MockERC20('TST');
    MockOracle mockOracle = new MockOracle();

    Pool pool;

    constructor() {
        PoolFactory factory = new PoolFactory();

        pool = Pool(
            factory.createSynth(
                mockOracle,
                1,
                'TST',
                'TST',
                50,
                true,
                IOracleView.Leverage.NONE
            )
        );

        mockERC20.approve(address(pool), type(uint256).max);

        // have only the first 10 addresses as senders and mint them some tokens
        for (uint i = 1; i < 11; i++) {
            vm.startPrank(vm.addr(i));
            mockERC20.mintFor(1_000_000 ether);
            targetSender(vm.addr(i));
            vm.stopPrank();
        }
    }
}
