pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';

import '../src/ERC1967.sol';

import '../src/chainlink/PriceConsumer.sol';

import '../src/test/MockERC20.sol';

import '../src/test/MockOracle.sol';
import '../src/oracles/Oracle.sol';

import 'forge-std/Test.sol';

address constant STIP_BTC = 0xE2009451B6215703c5282c39fc127785f10Ef264;
address constant FLIP_BTC = 0x0177Dd0b3abb9CB3ba24745648D1b5e44f8C8148;
address constant STIP_ETH = 0x33466880D1F00bEAB339F24d8745A0CfcBAba536;
address constant FLIP_ETH = 0xDDE8AC2857d9cfaAC501718E5aE26b4bf16B3dEB;

address constant STIP_DGS1 = 0x0C26f76469Df22Becc6702607A7C0A571012Af0A;

address constant STIP_USD = 0x422D2a567192A21Cd1f6c4fdfbD7CF033d89DeeC;

address constant ORACLE = 0xbEf295c4E22bdA63E996a5ed2C0100ea2e747276;

contract PoolGoerli is Test {
    PoolFactory public factory;
    address mockERC20;
    MockOracle mockOracle = new MockOracle();

    Pool stipETH;
    Pool stipBTC;
    Pool flipBTC;

    Pool stipDGS1;
    Pool stipUSD;

    uint64[] enters;
    uint64[] exits;

    function setUp() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        uint goerliFork = vm.createFork(vm.envString('RPC_GOERLI'), 10546777);
        vm.selectFork(goerliFork);
        // stipETH = Pool(STIP_ETH);
        stipBTC = Pool(STIP_BTC);
        flipBTC = Pool(FLIP_BTC);
        stipETH = Pool(STIP_ETH);
        stipDGS1 = Pool(STIP_DGS1);
        stipUSD = Pool(STIP_USD);

        ERC1967(payable(STIP_BTC)).upgradeTo(address(new Pool()));
        ERC1967(payable(FLIP_BTC)).upgradeTo(address(new Pool()));
        ERC1967(payable(STIP_ETH)).upgradeTo(address(new Pool()));
        ERC1967(payable(STIP_DGS1)).upgradeTo(address(new Pool()));
        ERC1967(payable(STIP_USD)).upgradeTo(address(new Pool()));
        // vm.stopPrank();
        // mockOracle.setPrice(1 ether);
        deal(vm.envAddress('DEPLOYER_ADDRESS'), 100 ether);
        vm.stopPrank();
    }

    function getSlot0(Pool pool) public view returns (IPoolState.Slot0 memory) {
        (uint128 pnl, uint96 totalLiquidities) = pool.slot0();
        return IPoolState.Slot0(pnl, totalLiquidities);
    }

    function getSlot1(Pool pool) public view returns (IPoolState.Slot1 memory) {
        (
            uint128 liquidityPerTickX24,
            int24 tick,
            int24 leftMostInitializedTick,
            int24 rightMostInitializedTick
        ) = pool.slot1();
        return
            IPoolState.Slot1(
                liquidityPerTickX24,
                tick,
                leftMostInitializedTick,
                rightMostInitializedTick
            );
    }

    function getSlot2(Pool pool) public view returns (IPoolState.Slot2 memory) {
        (
            uint128 totalShares,
            uint64 lastUpdate,
            uint64 lastPrice,
            bool unlocked
        ) = pool.slot2();
        return IPoolState.Slot2(totalShares, lastUpdate, lastPrice, unlocked);
    }

    function testClean() public {
        vm.startPrank(vm.envAddress('USER_ADDRESS'));
        // flipBTC.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));
        // uint balance = flipBTC.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'));
        // console.log(stipUSD.balanceOf(vm.envAddress('DEPLOYER_ADDRESS')));
        // console.log(stipUSD.shares(vm.envAddress('DEPLOYER_ADDRESS')));
        // console.log(stipUSD.balanceOf(vm.envAddress('USER_ADDRESS')));
        // console.log(stipUSD.shares(vm.envAddress('USER_ADDRESS')));
        // stipUSD.transfer(vm.envAddress('USER_ADDRESS'), 2 * 1e18);
        // console.log(
        //     'dep balance',
        //     stipUSD.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'))
        // );
        // console.log(
        //     'dep shares',
        //     stipUSD.shares(vm.envAddress('DEPLOYER_ADDRESS'))
        // );
        // console.log(
        //     'user balance',
        //     stipUSD.balanceOf(vm.envAddress('USER_ADDRESS'))
        // );
        // console.log(
        //     'user shares',
        //     stipUSD.shares(vm.envAddress('USER_ADDRESS'))
        // );
        // console.log(getSlot0(stipUSD).totalLiquidities);
        // console.logInt(
        //     stipUSD.positionPnL(500, vm.envAddress('DEPLOYER_ADDRESS'))
        // );
        // vm.stopPrank();
        // vm.prank(vm.envAddress('USER_ADDRESS'));
        // stipUSD.exit(0, vm.envAddress('USER_ADDRESS'));
        // console.log(
        //     'user shares',
        //     stipUSD.shares(vm.envAddress('USER_ADDRESS'))
        // );
        // uint8 decimals = 8;
        // uint128 shares = flipBTC
        //     .position(-1200, vm.envAddress('DEPLOYER_ADDRESS'))
        //     .shares;
        // console.log('shares', shares);
        // console.logInt(type(int80).max);
        // stipETH.enter{value: 2 ether}(
        //     type(int80).max - 1,
        //     vm.envAddress('DEPLOYER_ADDRESS')
        // );
        // enters.push(17);
        // enters.push(128);
        // enters.push(154);
        // enters.push(293);
        // enters.push(294);
        // uint sv = stipUSD.sharesValue(96675654291515011);
        // stipUSD.mint{value: 1 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 500);
        // enters.push(430);
        // Oracle oracle = Oracle(payable(ORACLE));
        // oracle.nextPrice(111, 0);
        // console.log('sv', sv);
        // stipUSD.claimAll(enters, exits, vm.envAddress('DEPLOYER_ADDRESS'));
        // balance = stipUSD.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'));
        // console.log(balance);
        // stipUSD.mint{value: 0.1 ether}(vm.envAddress('DEPLOYER_ADDRESS'), 300);

        // flipBTC.previewExit(0);
        // flipBTC.burn(-1200, shares, vm.envAddress('DEPLOYER_ADDRESS'));

        // flipBTC.exit(0, vm.envAddress('DEPLOYER_ADDRESS'));

        // console.log('bal', address(flipBTC).balance);

        console.logInt(
            stipUSD.positionPnL(500, vm.envAddress('DEPLOYER_ADDRESS'))
        );

        stipUSD.claimEnter(559, vm.envAddress('USER_ADDRESS'));

        console.logInt(
            stipUSD.positionPnL(500, vm.envAddress('DEPLOYER_ADDRESS'))
        );

        vm.stopPrank();
    }
}
