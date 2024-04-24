pragma solidity ^0.8.6;

import '../src/interfaces/ISynth.sol';
import '../src/SynthFactory.sol';

import '../src/test/MockOracle.sol';
import '../src/test/MockERC20.sol';

import 'forge-std/Test.sol';
import 'forge-std/StdInvariant.sol';

contract PoolHandler {
    ISynth public synth;

    constructor(ISynth _pool) {
        synth = _pool;
    }

    // function mint(int24 positionTick, uint96 amount) external {
    //     synth.mint{value: 20 ether}(msg.sender, msg.sender, positionTick);
    // }
}

contract PoolInvariant is Test {
    MockERC20 mockERC20 = new MockERC20('TST');
    MockOracle mockOracle = new MockOracle();

    Synth synth;

    constructor() {
        SynthFactory factory = new SynthFactory();

        synth = Synth(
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

        mockERC20.approve(address(synth), type(uint256).max);

        // have only the first 10 addresses as senders and mint them some tokens
        for (uint i = 1; i < 11; i++) {
            vm.startPrank(vm.addr(i));
            mockERC20.mintFor(1_000_000 ether);
            targetSender(vm.addr(i));
            vm.stopPrank();
        }
    }
}
