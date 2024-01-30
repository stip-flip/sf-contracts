pragma solidity >=0.8.6;

import 'forge-std/Test.sol';

import '../src/logic/Claim.sol';

contract ClaimTest is Test {
    mapping(uint64 => mapping(address => uint)) public entries;
    mapping(uint64 => mapping(address => uint)) public exits;

    // function setUp() public {
    //     vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
    //     uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'));
    //     vm.selectFork(goerliFork);
    //     vm.stopPrank();
    // }

    function testClaimEnter() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

        entries[1][vm.envAddress('DEPLOYER_ADDRESS')] = 1000;

        ClaimLogic.enter(
            entries,
            ClaimLogic.EnterParams({
                recipient: vm.envAddress('DEPLOYER_ADDRESS'),
                round: 1,
                nextPrice: 133 * 1e6,
                entryPrice: 100 * 1e6,
                oracleDecimals: 6
            })
        );
        vm.stopPrank();
    }

    function testClaimExit() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

        entries[1][vm.envAddress('DEPLOYER_ADDRESS')] = 1000;

        ClaimLogic.exit(
            entries,
            ClaimLogic.ExitParams({
                recipient: vm.envAddress('DEPLOYER_ADDRESS'),
                round: 1,
                nextPrice: 133 * 1e6,
                exitPrice: 100 * 1e6,
                oracleDecimals: 6
            })
        );
        vm.stopPrank();
    }
}
