pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';
import '../src/periphery/Trader.sol';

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

address constant STIP_USD = 0xF8d425B38d25A5d95b9A0D917A73aD7248d228A5;

address constant ORACLE = 0x05ABC9884D19F7A10F0fa94F9CEd65c30ff05b92;

address constant PERIPHERY = 0x10DFC6EA1f62E4639EEE08Ea2034B927e4915324;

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
    address[] enterees;
    uint64[] exits;
    address[] exitees;

    function setUp() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        // uint mordorFork = vm.createFork(vm.envString('RPC_MORDOR'), 10809901);
        uint mordorFork = vm.createFork(vm.envString('RPC_MORDOR'), 10809998);
        vm.selectFork(mordorFork);
        // stipETH = Pool(STIP_ETH);
        // stipBTC = Pool(STIP_BTC);
        // flipBTC = Pool(FLIP_BTC);
        // stipETH = Pool(STIP_ETH);
        // stipDGS1 = Pool(STIP_DGS1);
        stipUSD = Pool(STIP_USD);

        // ERC1967(payable(STIP_BTC)).upgradeTo(address(new Pool()));
        // ERC1967(payable(FLIP_BTC)).upgradeTo(address(new Pool()));
        // ERC1967(payable(STIP_ETH)).upgradeTo(address(new Pool()));
        // ERC1967(payable(STIP_DGS1)).upgradeTo(address(new Pool()));
        ERC1967(payable(STIP_USD)).upgradeTo(address(new Pool()));
        // vm.stopPrank();
        // mockOracle.setPrice(1 ether);
        // deal(vm.envAddress('DEPLOYER_ADDRESS'), 100 ether);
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
        vm.startPrank(vm.envAddress('ORACLE_ADDRESS'));

        console.log(block.number);

        console.log(
            stipUSD.averageSharesValue(vm.envAddress('ORACLE_ADDRESS'))
        );

        // console.log(vm.envAddress('ORACLE_ADDRESS').balance);

        // uint balance = stipUSD.balanceOf(vm.envAddress('ORACLE_ADDRESS'));

        // uint shares = stipUSD.shares(vm.envAddress('ORACLE_ADDRESS'));

        // console.log('balance before', balance);
        // console.log('shares before', shares);

        // exits.push(3159);
        // stipUSD.claimAll(enters, exits, vm.envAddress('ORACLE_ADDRESS'));

        TraderPeriphery trader = TraderPeriphery(payable(PERIPHERY));
        enterees.push(vm.envAddress('ORACLE_ADDRESS'));
        vm.startPrank(vm.envAddress('BOT_ADDRESS'));
        trader.claimAll(enterees, exitees, 3035, STIP_USD);

        // balance = stipUSD.balanceOf(vm.envAddress('ORACLE_ADDRESS'));
        // shares = stipUSD.shares(vm.envAddress('ORACLE_ADDRESS'));
        console.log(
            'asv',
            stipUSD.averageSharesValue(vm.envAddress('ORACLE_ADDRESS'))
        );
        // console.log('balance after', balance);
        // console.log('shares after', shares);

        vm.stopPrank();
    }
}
