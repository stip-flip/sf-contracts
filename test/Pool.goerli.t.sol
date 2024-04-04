pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';
import '../src/periphery/Trader.sol';

import '../src/ERC1967.sol';

import '../src/chainlink/PriceConsumer.sol';

import '../src/test/MockERC20.sol';

import '../src/test/MockOracle.sol';
import '../src/oracles/Oracle.sol';

import 'forge-std/Test.sol';

address constant STIP_BTC = 0x4753a0819B727725388166d7BFEdf15Fc357308A;
address constant FLIP_BTC = 0x0177Dd0b3abb9CB3ba24745648D1b5e44f8C8148;
address constant STIP_ETH = 0x33466880D1F00bEAB339F24d8745A0CfcBAba536;
address constant FLIP_ETH = 0xDDE8AC2857d9cfaAC501718E5aE26b4bf16B3dEB;

address constant STIP_DGS1 = 0x0C26f76469Df22Becc6702607A7C0A571012Af0A;

address constant STIP_USD = 0x77C586A371050f191Eb8cCaeAD118665Acf09921;

address constant ORACLE = 0x2f767152AbDd4db790407DddAF33C6355167ea8d;

address constant PERIPHERY = 0xEe9100bdf4822D7D386188dce6996Bb553A45CD0;

contract PoolGoerli is Test {
    PoolFactory public factory;
    address mockERC20;
    MockOracle mockOracle = new MockOracle();

    IOracleView oracle = IOracleView(ORACLE);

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
        // uint mordorFork = vm.createFork(vm.envString('RPC_MORDOR'), 10954385);
        uint mordorFork = vm.createFork(vm.envString('RPC_MORDOR'));
        vm.selectFork(mordorFork);
        // stipETH = Pool(STIP_ETH);
        // stipBTC = Pool(STIP_BTC);
        // flipBTC = Pool(FLIP_BTC);
        // stipETH = Pool(STIP_ETH);
        // stipDGS1 = Pool(STIP_DGS1);
        stipUSD = Pool(STIP_USD);
        stipBTC = Pool(STIP_BTC);

        factory = new PoolFactory();

        // ERC1967(payable(FLIP_BTC)).upgradeTo(address(new Pool()));
        // ERC1967(payable(STIP_ETH)).upgradeTo(address(new Pool()));
        // ERC1967(payable(STIP_DGS1)).upgradeTo(address(new Pool()));
        ERC1967(payable(STIP_USD)).upgradeTo(address(new Pool()));
        ERC1967(payable(STIP_BTC)).upgradeTo(address(new Pool()));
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
            uint128 tickRatio,
            int24 tick,
            int24 leftMostInitializedTick,
            int24 rightMostInitializedTick
        ) = pool.slot1();
        return
            IPoolState.Slot1(
                tickRatio,
                tick,
                leftMostInitializedTick,
                rightMostInitializedTick
            );
    }

    // function getSlot2(Pool pool) public view returns (IPoolState.Slot2 memory) {
    //     (
    //         uint128 totalShares,
    //         uint64 lastUpdate,
    //         uint64 lastPrice,
    //         bool unlocked
    //     ) = pool.slot2();
    //     return IPoolState.Slot2(totalShares, lastUpdate, lastPrice, unlocked);
    // }

    // function testDeployment() public {
    //     address usd = factory.createSynth(
    //         oracle,
    //         0,
    //         'USD',
    //         'Synthetic USD',
    //         30,
    //         true,
    //         IOracleView.Leverage.NONE
    //     );
    // }

    function testClean() public {
        vm.startPrank(vm.envAddress('BOT_ADDRESS'));

        TraderPeriphery periphery = TraderPeriphery(payable(PERIPHERY));

        // stipBTC.exit(
        //     0,
        //     vm.envAddress('DEPLOYER_ADDRESS'),
        //     vm.envAddress('BOT_ADDRESS')
        // );
        Enter.PreviewResult memory prevBTC = stipBTC.previewEnter(0.1 ether);

        console.logInt(prevBTC.swapOut);
        console.logInt(prevBTC.frAfter);
        console.log(prevBTC.feeAmount);
        // enterees.push(vm.envAddress('DEPLOYER_ADDRESS'));
        Enter.PreviewResult memory prevUSD = stipUSD.previewEnter(0.1 ether);

        console.logInt(prevUSD.swapOut);
        console.logInt(prevUSD.frAfter);
        console.log(prevUSD.feeAmount);

        // exitees.push(vm.envAddress('DEPLOYER_ADDRESS'));

        // console.log(block.number);

        // console.log('bef', getSlot1(stipBTC).tickRatio / 1e18);
        // console.logInt(getSlot1(stipBTC).tick);

        // periphery.claimAllSwap(enterees, exitees, 876, STIP_BTC);

        // periphery.claimAllSwap(enterees, exitees, 876, STIP_BTC);
        // console.log('af', getSlot1(stipBTC).tickRatio / 1e18);
        // console.logInt(getSlot1(stipBTC).tick);

        vm.stopPrank();
    }
}
