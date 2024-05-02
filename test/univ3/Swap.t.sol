pragma solidity ^0.8.0;

import '@uniswap/v3-periphery/contracts/SwapRouter.sol';
import '@uniswap/v3-periphery/contracts/lens/QuoterV2.sol';
import '@uniswap/v3-core/contracts/interfaces/IUniswapV3Factory.sol';

import 'forge-std/Test.sol';

address constant _WETC9 = 0x1953cab0E5bFa6D4a9BaD6E05fD46C1CC6527a5a;
address constant FACTORY = 0x2624E907BcC04f93C8f29d7C7149a8700Ceb8cDC;
address constant S_XMR = 0xea70C7fF9eBAf7d9bA97aE966E669314a8710f85;

address constant USD = 0x9121cce589dd296201c22E9D054D7304FA807b6a;

address constant UNIVERSAL_ROUTER = 0x9b676E761040D60C6939dcf5f582c2A4B51025F1;

contract SwapTest is Test {
    SwapRouter swapRouter;
    SwapRouter selfRouter;

    QuoterV2 quoter;

    IUniswapV3Factory factory = IUniswapV3Factory(FACTORY);

    event PoolCreated(
        address indexed token0,
        address indexed token1,
        uint24 indexed fee,
        int24 tickSpacing,
        address pool
    );
    function setUp() public {
        uint mordorFork = vm.createFork(vm.envString('RPC_MORDOR'));
        vm.selectFork(mordorFork);

        selfRouter = new SwapRouter(FACTORY, _WETC9);

        quoter = new QuoterV2(FACTORY, _WETC9);

        // swapRouter = SwapRouter(payable(SWAP_ROUTER));
    }

    bytes[] data;

    bytes[] inputs;

    function testClean() public {
        vm.startPrank(vm.envAddress('DEPLOYER_ADDRESS'));
        address p = factory.getPool(_WETC9, S_XMR, 3000);
        console.log(address(p));
        uint24 fee = 3000;
        // IUniswapV3Pool p = swapRouter.getPool(_WETC9, S_XMR, 300);
        vm.expectEmit(true, true, true, true);

        emit PoolCreated(
            _WETC9,
            USD,
            fee,
            60,
            0x0cC52f09D6d6cb2d4694a80698c1a11978331876
        );
        address usd = factory.createPool(_WETC9, USD, 3000);
        console.log('usd', usd);

        bytes memory path = abi.encodePacked(_WETC9, fee, S_XMR);

        bytes memory reversePath = abi.encodePacked(S_XMR, fee, _WETC9);

        // give the router permission to swap the tokens
        // IERC20(_WETC9).approve(SWAP_ROUTER, 2 ** 256 - 1);
        IERC20(S_XMR).approve(address(selfRouter), 0.1 ether);

        console.log(address(selfRouter));

        // (uint amountOut, , , ) = quoter.quoteExactInput(reversePath, 0.1 ether);

        // quoter.quoteExactOutput(reversePath, 0.1 ether);

        // console.log('amountOut', amountOut);

        // give some tokens to the sender
        // vm.deal(vm.envAddress('DEPLOYER_ADDRESS'), _WETC9, 100 ether);

        uint allowance = IERC20(S_XMR).allowance(
            vm.envAddress('DEPLOYER_ADDRESS'),
            address(selfRouter)
        );

        console.log('allowance', allowance);

        data.push(
            abi.encodeWithSelector(
                selfRouter.exactInput.selector,
                ISwapRouter.ExactInputParams({
                    path: reversePath,
                    recipient: vm.addr(1),
                    deadline: block.timestamp + 100,
                    amountIn: 0.1 ether,
                    amountOutMinimum: 0
                })
            )
        );

        selfRouter.multicall(data);

        vm.stopPrank();
    }
}
