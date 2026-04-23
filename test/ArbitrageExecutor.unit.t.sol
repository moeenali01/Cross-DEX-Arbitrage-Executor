// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";

import {
    ArbitrageExecutor,
    InvalidAddress,
    InvalidRouterPair,
    InvalidAmount,
    InvalidPath,
    DeadlineExpired,
    PathTokenMismatch,
    RouterSwapFailed,
    UnprofitableTrade
} from "../src/ArbitrageExecutor.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockRouter} from "./mocks/MockRouter.sol";

contract ArbitrageExecutorUnitTest is Test {
    MockERC20 internal tokenIn;
    MockERC20 internal tokenMid;
    MockRouter internal routerA;
    MockRouter internal routerB;
    ArbitrageExecutor internal executor;

    address[] internal buyPath;
    address[] internal sellPath;

    uint256 internal constant STARTING_BALANCE = 1_000 ether;
    uint256 internal constant AMOUNT_IN = 100 ether;

    function _defaultParams() internal view returns (ArbitrageExecutor.ExecutionParams memory params) {
        params = ArbitrageExecutor.ExecutionParams({
            amountIn: AMOUNT_IN, minBuyOut: 1, minSellOut: 1, deadline: block.timestamp + 1
        });
    }

    function setUp() external {
        tokenIn = new MockERC20("TokenIn", "TIN");
        tokenMid = new MockERC20("TokenMid", "TMD");

        routerA = new MockRouter();
        routerB = new MockRouter();

        executor = new ArbitrageExecutor(address(routerA), address(routerB), address(this));

        tokenIn.mint(address(this), STARTING_BALANCE);
        tokenMid.mint(address(routerA), 1_000_000 ether);
        tokenIn.mint(address(routerB), 1_000_000 ether);

        tokenIn.approve(address(executor), type(uint256).max);

        buyPath = new address[](2);
        buyPath[0] = address(tokenIn);
        buyPath[1] = address(tokenMid);

        sellPath = new address[](2);
        sellPath[0] = address(tokenMid);
        sellPath[1] = address(tokenIn);

        routerA.setNextAmountOut(120 ether);
        routerB.setNextAmountOut(110 ether);
    }

    function test_ConstructorRevertsOnZeroAddress() external {
        vm.expectRevert(InvalidAddress.selector);
        new ArbitrageExecutor(address(0), address(routerB), address(this));

        vm.expectRevert(InvalidAddress.selector);
        new ArbitrageExecutor(address(routerA), address(routerB), address(0));
    }

    function test_ConstructorRevertsOnSameRouters() external {
        vm.expectRevert(InvalidRouterPair.selector);
        new ArbitrageExecutor(address(routerA), address(routerA), address(this));
    }

    function test_ExecuteArbitrageSuccess() external {
        uint256 startOwnerBalance = tokenIn.balanceOf(address(this));
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();

        (uint256 amountOut, uint256 profit) = executor.executeArbitrage(buyPath, sellPath, params);

        assertEq(amountOut, 110 ether);
        assertEq(profit, 10 ether);
        assertEq(tokenIn.balanceOf(address(this)), startOwnerBalance + 10 ether);
        assertEq(tokenIn.balanceOf(address(executor)), 0);
    }

    function test_ExecuteArbitrageRevertsForNonOwner() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();

        vm.prank(address(0xBEEF));
        vm.expectRevert();
        executor.executeArbitrage(buyPath, sellPath, params);
    }

    function test_ExecuteArbitrageRevertsOnExpiredDeadline() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();
        params.deadline = block.timestamp - 1;

        vm.expectRevert(DeadlineExpired.selector);
        executor.executeArbitrage(buyPath, sellPath, params);
    }

    function test_ExecuteArbitrageRevertsOnZeroAmount() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();
        params.amountIn = 0;

        vm.expectRevert(InvalidAmount.selector);
        executor.executeArbitrage(buyPath, sellPath, params);
    }

    function test_ExecuteArbitrageRevertsOnInvalidPathLength() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();
        address[] memory oneHop = new address[](1);
        oneHop[0] = address(tokenIn);

        vm.expectRevert(InvalidPath.selector);
        executor.executeArbitrage(oneHop, sellPath, params);
    }

    function test_ExecuteArbitrageRevertsOnPathMismatch() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();
        address[] memory badSellPath = new address[](2);
        badSellPath[0] = address(tokenIn);
        badSellPath[1] = address(tokenMid);

        vm.expectRevert(PathTokenMismatch.selector);
        executor.executeArbitrage(buyPath, badSellPath, params);
    }

    function test_ExecuteArbitrageRevertsWhenFirstSwapFails() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();
        routerA.setMode(MockRouter.Mode.RevertSwap);

        vm.expectRevert(abi.encodeWithSelector(RouterSwapFailed.selector, address(routerA)));
        executor.executeArbitrage(buyPath, sellPath, params);
    }

    function test_ExecuteArbitrageRevertsWhenSecondSwapFails() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();
        routerB.setMode(MockRouter.Mode.RevertSwap);

        vm.expectRevert(abi.encodeWithSelector(RouterSwapFailed.selector, address(routerB)));
        executor.executeArbitrage(buyPath, sellPath, params);
    }

    function test_ExecuteArbitrageRevertsWhenRouterReturnsEmptyAmounts() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();
        routerA.setMode(MockRouter.Mode.EmptyAmounts);

        vm.expectRevert(abi.encodeWithSelector(RouterSwapFailed.selector, address(routerA)));
        executor.executeArbitrage(buyPath, sellPath, params);
    }

    function test_ExecuteArbitrageRevertsWhenUnprofitable() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();
        routerB.setNextAmountOut(100 ether);

        vm.expectRevert(abi.encodeWithSelector(UnprofitableTrade.selector, AMOUNT_IN, 100 ether));
        executor.executeArbitrage(buyPath, sellPath, params);
    }

    function test_ExecuteArbitrageRevertsWhenTokenTransferFromFails() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();
        tokenIn.setFailTransfers(true);

        vm.expectRevert();
        executor.executeArbitrage(buyPath, sellPath, params);
    }

    function test_RescueTokensSuccess() external {
        tokenIn.mint(address(executor), 50 ether);

        executor.rescueTokens(address(tokenIn), address(this), 50 ether);

        assertEq(tokenIn.balanceOf(address(executor)), 0);
        assertEq(tokenIn.balanceOf(address(this)), STARTING_BALANCE + 50 ether);
    }

    function test_RescueTokensRevertsForNonOwner() external {
        vm.prank(address(0xABCD));
        vm.expectRevert();
        executor.rescueTokens(address(tokenIn), address(0xABCD), 1 ether);
    }

    function test_RescueTokensRevertsOnInvalidAddress() external {
        vm.expectRevert(InvalidAddress.selector);
        executor.rescueTokens(address(0), address(this), 1 ether);

        vm.expectRevert(InvalidAddress.selector);
        executor.rescueTokens(address(tokenIn), address(0), 1 ether);
    }

    function test_RescueTokensRevertsWhenTransferFails() external {
        tokenIn.mint(address(executor), 10 ether);
        tokenIn.setFailTransfers(true);

        vm.expectRevert();
        executor.rescueTokens(address(tokenIn), address(this), 1 ether);
    }

    function test_ExecuteArbitrageSingleAmountSecondRouterResponseReverts() external {
        ArbitrageExecutor.ExecutionParams memory params = _defaultParams();
        routerB.setMode(MockRouter.Mode.SingleAmount);

        vm.expectRevert(abi.encodeWithSelector(RouterSwapFailed.selector, address(routerB)));
        executor.executeArbitrage(buyPath, sellPath, params);
    }
}
