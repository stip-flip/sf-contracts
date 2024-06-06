// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import '../src/SynthFactory.sol';
import '../src/periphery/Trader.sol';

import '../test/mock/MockERC20.sol';

import '../test/mock/MockOracle.sol';
import '../src/oracles/Oracle.sol';
import '@uniswap/v3-periphery/contracts/interfaces/ISwapRouter.sol';

import 'forge-std/Test.sol';

address constant STIP_BTC = 0xe5733d523EdeA60a436690b5504F4Fa4dd336188;
address constant FLIP_BTC = 0xB22116816A1ba29A0eEAB97b0FE9882e526724D1;
address constant STIP_ETH = 0x019F644ED860908362998c9A4497F9c07404c13E;
address constant FLIP_ETH = 0x8435ac813Bedf8db012C53fA6CA7991c90EB6A1b;
address constant STIP_DOGE = 0x7C9a6197794E428bfFA85Af39fD2aE9F59fE2c4f;
address constant STIP_XMR = 0xea70C7fF9eBAf7d9bA97aE966E669314a8710f85;
address constant STIP_SOL = 0x0Fc196BdDE2517b7c7e6E1436D0e7F8a3F8AFd2c;
address constant STIP_BNB = 0xfD0F063b3df0F6A91742F467F6dC9B68038B98dB;
address constant STIP_ADA = 0x77df5538fd71B5D35654a48D20A61753a022ab17;

address constant _WETC9 = 0x1953cab0E5bFa6D4a9BaD6E05fD46C1CC6527a5a;

address constant STIP_DGS1 = 0x0C26f76469Df22Becc6702607A7C0A571012Af0A;

address constant STIP_USD = 0x56bE8622ec81440Fe28Ea6A025a8Ff79B95b7931;

address constant ORACLE = 0xC7Ac65B6441BC5014A18d98129AaaEed3C9F0222;

address constant PERIPHERY = 0x899b94A15089c4E964c67795178f9B4Db9a53175;

contract SynthGoerli is Test {
    SynthFactory public factory;
    address mockERC20;
    MockOracle mockOracle = new MockOracle();

    IOracleView oracle = IOracleView(ORACLE);

    Synth flipBTC;

    Synth stipBTC;
    Synth stipETH;
    Synth stipUSD;
    Synth stipDOGE;
    Synth stipXMR;
    Synth stipSOL;
    Synth stipBNB;
    Synth stipADA;

    uint64[] enters;
    address[] enterees;
    uint64[] exits;
    address[] exitees;
    bytes32[] mintees;
    bytes32[] burnees;

    function setUp() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        uint mordorFork = vm.createFork(vm.envString('RPC_MORDOR'));
        // uint mordorFork = vm.createFork(vm.envString('RPC_MORDOR'));
        vm.selectFork(mordorFork);
        stipBTC = Synth(STIP_BTC);
        flipBTC = Synth(FLIP_BTC);

        stipETH = Synth(STIP_ETH);
        stipUSD = Synth(STIP_USD);
        stipDOGE = Synth(STIP_DOGE);
        stipXMR = Synth(STIP_XMR);
        stipSOL = Synth(STIP_SOL);
        stipBNB = Synth(STIP_BNB);
        stipADA = Synth(STIP_ADA);

        factory = new SynthFactory();

        // ERC1967(payable(STIP_BTC)).upgradeTo(address(new Synth()));
        // ERC1967(payable(FLIP_BTC)).upgradeTo(address(new Synth()));
        // ERC1967(payable(STIP_ETH)).upgradeTo(address(new Synth()));
        // ERC1967(payable(STIP_USD)).upgradeTo(address(new Synth()));
        // ERC1967(payable(STIP_SOL)).upgradeTo(address(new Synth()));
        // ERC1967(payable(STIP_XMR)).upgradeTo(address(new Synth()));
        // vm.stopPrank();
        // mockOracle.setPrice(1 ether);
        // deal(vm.envAddress('DEPLOYER_ADDRESS'), 100 ether);
        vm.stopPrank();
    }

    function getSlot0(
        Synth synth
    ) public view returns (ISynthState.Slot0 memory) {
        (uint128 pnl, uint96 totalLiquidities) = synth.slot0();
        return ISynthState.Slot0(pnl, totalLiquidities);
    }

    function getSlot1(
        Synth synth
    ) public view returns (ISynthState.Slot1 memory) {
        (
            uint128 tickRatio,
            int24 tick,
            int24 leftMostInitializedTick,
            int24 rightMostInitializedTick
        ) = synth.slot1();
        return
            ISynthState.Slot1(
                tickRatio,
                tick,
                leftMostInitializedTick,
                rightMostInitializedTick
            );
    }

    bytes[] data;

    function testClean() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        // vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        uint24 fee = 3000;
        TraderPeriphery periphery = TraderPeriphery(payable(PERIPHERY));
        address ROUTER = 0x9598EAe74B665E4064EFb2a7717B68b8A4318B7E;

        // stipXMR.approve(ROUTER, 1 ether);
        uint allowance = stipXMR.allowance(
            vm.envAddress('DEPLOYER_ADDRESS'),
            ROUTER
        );

        console.log('allowance', allowance);

        bytes memory reversePath = abi.encodePacked(STIP_XMR, fee, _WETC9);

        ISwapRouter router = ISwapRouter(ROUTER);

        // data.push(
        //     abi.encodeWithSelector(
        //         router.exactInput.selector,
        //         ISwapRouter.ExactInputParams({
        //             path: reversePath,
        //             recipient: vm.addr(1),
        //             deadline: block.timestamp + 100,
        //             amountIn: 0.1 ether,
        //             amountOutMinimum: 0
        //         })
        //     )
        // );

        // router.multicall(data);

        router.exactInput(
            ISwapRouter.ExactInputParams({
                path: reversePath,
                recipient: vm.addr(1),
                deadline: block.timestamp + 100,
                amountIn: 0.1 ether,
                amountOutMinimum: 0
            })
        );

        // swapRouter.multicall

        // enterees.push(vm.envAddress('DEPLOYER_ADDRESS'));
        // exitees.push(vm.envAddress('DEPLOYER_ADDRESS'));

        // periphery.claimAllSwap(enterees, exitees, 118, FLIP_BTC);
        // bytes32 mintee1 = stipSOL.pack(400, vm.envAddress('DEPLOYER_ADDRESS'));
        // mintees.push(mintee1);
        // bytes32 mintee2 = stipSOL.pack(500, vm.envAddress('DEPLOYER_ADDRESS'));
        // mintees.push(mintee2);

        // stipSOL.previewEnter(1 ether);
        // console.log(
        //     'balance',
        //     flipBTC.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'))
        // );
        // uint pv = flipBTC.positionValue(500, vm.envAddress('DEPLOYER_ADDRESS'));

        // stipSOL.claimAllPosition(mintees, burnees, 261, 0);

        // periphery.claimAllPosition(mintees, burnees, 261, address(stipSOL));

        // check what happened here!!!!!
        // periphery.claimAllSwap(enterees, exitees, 281, STIP_XMR);

        // console.log(getSlot0(stipXMR).totalLiquidities);
        // console.log('poolDebt', stipXMR.poolDebt());
        // console.log('----------claimAllPosition---------');

        // periphery.claimAllPosition(mintees, burnees, 281, STIP_XMR);

        // console.log(getSlot0(stipXMR).totalLiquidities);
        // console.log('poolDebt', stipXMR.poolDebt());
        // console.log('af', getSlot1(stipBTC).tickRatio / 1e18);
        // console.logInt(getSlot1(stipBTC).tick);

        vm.stopPrank();
    }
}
