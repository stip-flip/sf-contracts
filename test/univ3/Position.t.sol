// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.0;

import '@uniswap/v3-periphery/contracts/interfaces/INonfungiblePositionManager.sol';
import '@uniswap/v3-periphery/contracts/interfaces/IMulticall.sol';
// import '@uniswap/v3-periphery/contracts/interfaces/INonfungiblePositionManager.sol';
import '@uniswap/v3-core/contracts/interfaces/IUniswapV3Pool.sol';

import '../../src/interfaces/IERC20.sol';
import '../../src/Synth.sol';

import 'forge-std/Test.sol';

address constant WETC9 = 0x1953cab0E5bFa6D4a9BaD6E05fD46C1CC6527a5a;
address constant S_XMR = 0xea70C7fF9eBAf7d9bA97aE966E669314a8710f85;

address constant STIP_USD = 0xD5e5c0B56E39CEe4424af4b22aD24346cfA35e27;

address constant NON_FUNGIBLE_POSITION_MANAGER = 0x91827ad2dAaFffCDD59D8D89a5B1dAAF52ebE4E6;

contract SwapTest is Test {
    INonfungiblePositionManager npm;
    Synth stipUSD;
    function setUp() public {
        uint mordorFork = vm.createFork('http://localhost:8545');
        vm.selectFork(mordorFork);

        stipUSD = Synth(STIP_USD);
        npm = INonfungiblePositionManager(NON_FUNGIBLE_POSITION_MANAGER);

        // ERC1967(payable(STIP_USD)).upgradeTo(address(new Synth()));
        // swapRouter = SwapRouter(payable(SWAP_ROUTER));
    }

    bytes[] data;

    bytes[] inputs;

    function testClean() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

        IUniswapV3Pool pool = IUniswapV3Pool(
            npm.createAndInitializePoolIfNecessary(
                WETC9,
                STIP_USD,
                3000,
                1 * 2 ** 96
            )
        );

        (, int24 tick, , , , , ) = pool.slot0();

        console.log('tick');
        console.logInt(tick);
        console.logInt(tick % 60);
        int24 mod = tick % 60;

        console.logInt(tick - mod);

        // IERC20(WETC9).approve(NON_FUNGIBLE_POSITION_MANAGER, type(uint).max);
        IERC20(STIP_USD).approve(NON_FUNGIBLE_POSITION_MANAGER, type(uint).max);

        // set some WETC9 balance
        // deal(WETC9, vm.envAddress('DEPLOYER_ADDRESS'), 1 ether);

        // uint etcBalance = IERC20(WETC9).balanceOf(
        //     vm.envAddress('DEPLOYER_ADDRESS')
        // );

        uint usdBalance = IERC20(STIP_USD).balanceOf(
            vm.envAddress('DEPLOYER_ADDRESS')
        );

        // console.log(etcBalance);
        console.log(usdBalance);

        // bool ok = IERC20(WETC9).transferFrom(
        //     vm.envAddress('DEPLOYER_ADDRESS'),
        //     address(npm),
        //     0.1 ether
        // );

        // console.log(ok);

        // just call mint to test
        (
            uint256 tokenId,
            uint128 liquidity,
            uint256 amount0,
            uint256 amount1
        ) = npm.mint{value: 0.9 ether}(
                INonfungiblePositionManager.MintParams({
                    token0: WETC9,
                    token1: STIP_USD,
                    fee: 3000,
                    tickLower: tick - mod - 120,
                    tickUpper: tick - mod + 240,
                    amount0Desired: 0.9 ether,
                    amount1Desired: 0.9 ether,
                    amount0Min: 0,
                    amount1Min: 0,
                    recipient: vm.envAddress('DEPLOYER_ADDRESS'),
                    deadline: block.timestamp + 100
                })
            );

        console.log(tokenId, liquidity, amount0, amount1);

        vm.stopPrank();
    }

    function testMulticall() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));

        IERC20(STIP_USD).approve(NON_FUNGIBLE_POSITION_MANAGER, type(uint).max);

        // data.push(abi.encodeWithSelector(stipUSD.permit.selector))

        data.push(
            abi.encodeWithSelector(
                npm.createAndInitializePoolIfNecessary.selector,
                WETC9,
                STIP_USD,
                3000,
                1 * 2 ** 96
            )
        );

        data.push(
            abi.encodeWithSelector(
                npm.mint.selector,
                INonfungiblePositionManager.MintParams({
                    token0: WETC9,
                    token1: STIP_USD,
                    fee: 3000,
                    tickLower: -6000,
                    tickUpper: 6000,
                    amount0Desired: 0.9 ether,
                    amount1Desired: 0.9 ether,
                    amount0Min: 0,
                    amount1Min: 0,
                    recipient: vm.envAddress('DEPLOYER_ADDRESS'),
                    deadline: block.timestamp + 100
                })
            )
        );

        IMulticall(address(npm)).multicall{value: 0.9 ether}(data);

        vm.stopPrank();
    }
}
