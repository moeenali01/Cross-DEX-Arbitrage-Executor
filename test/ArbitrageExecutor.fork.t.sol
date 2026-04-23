// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";

import {ArbitrageExecutor, InvalidPath} from "../src/ArbitrageExecutor.sol";
import {MainnetAddressBook} from "../src/constants/MainnetAddressBook.sol";
import {IUniswapV2Router02} from "../src/interfaces/IUniswapV2Router02.sol";
import {IUniswapV2Factory} from "../src/interfaces/IUniswapV2Factory.sol";
import {IUniswapV2Pair} from "../src/interfaces/IUniswapV2Pair.sol";

contract ArbitrageExecutorForkTest is Test {
    MainnetAddressBook internal addressBook;
    ArbitrageExecutor internal executor;

    bool internal forkAvailable;

    modifier onlyFork() {
        if (!forkAvailable) {
            return;
        }
        _;
    }

    function setUp() external {
        string memory rpc = vm.envOr("MAINNET_RPC_URL", string(""));
        if (bytes(rpc).length == 0) {
            forkAvailable = false;
            return;
        }

        vm.createSelectFork(rpc);
        forkAvailable = true;

        addressBook = new MainnetAddressBook();
        executor =
            new ArbitrageExecutor(addressBook.UNISWAP_V2_ROUTER(), addressBook.SUSHISWAP_V2_ROUTER(), address(this));
    }

    function testFork_MainnetAddressesHaveCode() external view onlyFork {
        assertGt(address(addressBook.UNISWAP_V2_ROUTER()).code.length, 0);
        assertGt(address(addressBook.SUSHISWAP_V2_ROUTER()).code.length, 0);
        assertGt(address(addressBook.UNISWAP_V2_FACTORY()).code.length, 0);
        assertGt(address(addressBook.SUSHISWAP_V2_FACTORY()).code.length, 0);
        assertGt(address(addressBook.WETH()).code.length, 0);
        assertGt(address(addressBook.USDC()).code.length, 0);
    }

    function testFork_RouterFactoryAndWethConsistency() external view onlyFork {
        IUniswapV2Router02 uni = IUniswapV2Router02(addressBook.UNISWAP_V2_ROUTER());
        IUniswapV2Router02 sushi = IUniswapV2Router02(addressBook.SUSHISWAP_V2_ROUTER());

        assertEq(uni.factory(), addressBook.UNISWAP_V2_FACTORY());
        assertEq(sushi.factory(), addressBook.SUSHISWAP_V2_FACTORY());
        assertEq(uni.WETH(), addressBook.WETH());
        assertEq(sushi.WETH(), addressBook.WETH());
    }

    function testFork_WethUsdcPairsExistAndHaveLiquidity() external view onlyFork {
        address uniPair =
            IUniswapV2Factory(addressBook.UNISWAP_V2_FACTORY()).getPair(addressBook.WETH(), addressBook.USDC());
        address sushiPair =
            IUniswapV2Factory(addressBook.SUSHISWAP_V2_FACTORY()).getPair(addressBook.WETH(), addressBook.USDC());

        assertTrue(uniPair != address(0));
        assertTrue(sushiPair != address(0));

        (uint112 uniReserve0, uint112 uniReserve1,) = IUniswapV2Pair(uniPair).getReserves();
        (uint112 sushiReserve0, uint112 sushiReserve1,) = IUniswapV2Pair(sushiPair).getReserves();

        assertGt(uint256(uniReserve0), 0);
        assertGt(uint256(uniReserve1), 0);
        assertGt(uint256(sushiReserve0), 0);
        assertGt(uint256(sushiReserve1), 0);
    }

    function testFork_RoutersReturnQuotesForWethUsdc() external view onlyFork {
        address[] memory path = new address[](2);
        path[0] = addressBook.WETH();
        path[1] = addressBook.USDC();

        uint256[] memory uniOut = IUniswapV2Router02(addressBook.UNISWAP_V2_ROUTER()).getAmountsOut(1 ether, path);
        uint256[] memory sushiOut = IUniswapV2Router02(addressBook.SUSHISWAP_V2_ROUTER()).getAmountsOut(1 ether, path);

        assertEq(uniOut.length, 2);
        assertEq(sushiOut.length, 2);
        assertGt(uniOut[1], 0);
        assertGt(sushiOut[1], 0);
    }

    function testFork_ExecutorDeploymentState() external view onlyFork {
        assertEq(executor.routerA(), addressBook.UNISWAP_V2_ROUTER());
        assertEq(executor.routerB(), addressBook.SUSHISWAP_V2_ROUTER());
        assertEq(executor.owner(), address(this));
    }

    function testFork_ExecuteArbitrageRevertsOnInvalidPath() external onlyFork {
        address[] memory badPath = new address[](1);
        badPath[0] = addressBook.WETH();
        ArbitrageExecutor.ExecutionParams memory params = ArbitrageExecutor.ExecutionParams({
            amountIn: 1 ether, minBuyOut: 0, minSellOut: 0, deadline: block.timestamp + 1
        });

        vm.expectRevert(InvalidPath.selector);
        executor.executeArbitrage(badPath, badPath, params);
    }
}
