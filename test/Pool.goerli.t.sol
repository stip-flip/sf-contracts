pragma solidity ^0.8.0;

import '../src/PoolFactory.sol';
import '../src/periphery/Trader.sol';

import '../src/ERC1967.sol';

import '../src/test/MockERC20.sol';

import '../src/test/MockOracle.sol';
import '../src/oracles/Oracle.sol';

import 'forge-std/Test.sol';

address constant STIP_BTC = 0xe5733d523EdeA60a436690b5504F4Fa4dd336188;
address constant FLIP_BTC = 0xB22116816A1ba29A0eEAB97b0FE9882e526724D1;
address constant STIP_ETH = 0x019F644ED860908362998c9A4497F9c07404c13E;
address constant FLIP_ETH = 0x8435ac813Bedf8db012C53fA6CA7991c90EB6A1b;
address constant STIP_DOGE = 0x7C9a6197794E428bfFA85Af39fD2aE9F59fE2c4f;
address constant STIP_XMR = 0x8eDFD48A5a9dD14251e917157fceac932E2F36D8;
address constant STIP_SOL = 0x782c72750c59050668c4decFD8b5F4875857E3dA;
address constant STIP_BNB = 0xfD0F063b3df0F6A91742F467F6dC9B68038B98dB;
address constant STIP_ADA = 0x77df5538fd71B5D35654a48D20A61753a022ab17;

address constant STIP_DGS1 = 0x0C26f76469Df22Becc6702607A7C0A571012Af0A;

address constant STIP_USD = 0x56bE8622ec81440Fe28Ea6A025a8Ff79B95b7931;

address constant ORACLE = 0xC7Ac65B6441BC5014A18d98129AaaEed3C9F0222;

address constant PERIPHERY = 0xEe9100bdf4822D7D386188dce6996Bb553A45CD0;

contract PoolGoerli is Test {
    PoolFactory public factory;
    address mockERC20;
    MockOracle mockOracle = new MockOracle();

    IOracleView oracle = IOracleView(ORACLE);

    Pool flipBTC;

    Pool stipBTC;
    Pool stipETH;
    Pool stipUSD;
    Pool stipDOGE;
    Pool stipXMR;
    Pool stipSOL;
    Pool stipBNB;
    Pool stipADA;

    uint64[] enters;
    address[] enterees;
    uint64[] exits;
    address[] exitees;

    function setUp() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        uint mordorFork = vm.createFork(vm.envString('RPC_MORDOR'));
        // uint mordorFork = vm.createFork(vm.envString('RPC_MORDOR'));
        vm.selectFork(mordorFork);
        stipBTC = Pool(STIP_BTC);
        flipBTC = Pool(FLIP_BTC);

        stipETH = Pool(STIP_ETH);
        stipUSD = Pool(STIP_USD);
        stipDOGE = Pool(STIP_DOGE);
        stipXMR = Pool(STIP_XMR);
        stipSOL = Pool(STIP_SOL);
        stipBNB = Pool(STIP_BNB);
        stipADA = Pool(STIP_ADA);

        factory = new PoolFactory();

        ERC1967(payable(STIP_BTC)).upgradeTo(address(new Pool()));
        ERC1967(payable(FLIP_BTC)).upgradeTo(address(new Pool()));
        ERC1967(payable(STIP_ETH)).upgradeTo(address(new Pool()));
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
        // vm.startPrank(vm.envAddress('BOT_ADDRESS'));
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

        TraderPeriphery periphery = TraderPeriphery(payable(PERIPHERY));

        console.log('sbtc', stipBTC.getPrice());
        console.log('fbtc', flipBTC.getPrice());

        // enterees.push(vm.envAddress('DEPLOYER_ADDRESS'));
        // exitees.push(vm.envAddress('DEPLOYER_ADDRESS'));

        // periphery.claimAllSwap(enterees, exitees, 118, FLIP_BTC);

        // console.log(
        //     'balance',
        //     flipBTC.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'))
        // );
        // uint pv = flipBTC.positionValue(500, vm.envAddress('DEPLOYER_ADDRESS'));
        uint b = flipBTC.balanceOf(vm.envAddress('DEPLOYER_ADDRESS'));
        console.log(b);

        // flipBTC.exit(b * 2, vm.envAddress('DEPLOYER_ADDRESS'), PERIPHERY);
        Position.Info memory p = flipBTC.position(
            500,
            vm.envAddress('DEPLOYER_ADDRESS')
        );
        flipBTC.burn(500, p.shares - 1, PERIPHERY);
        // periphery.claimAllSwap(enterees, exitees, 876, STIP_BTC);
        // console.log('af', getSlot1(stipBTC).tickRatio / 1e18);
        // console.logInt(getSlot1(stipBTC).tick);

        vm.stopPrank();
    }
}
