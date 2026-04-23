// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Ownable} from "openzeppelin-contracts/contracts/access/Ownable.sol";
import {IERC20} from "openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "openzeppelin-contracts/contracts/token/ERC20/utils/SafeERC20.sol";

import {IUniswapV2Router02} from "./interfaces/IUniswapV2Router02.sol";

error InvalidAddress();
error InvalidRouterPair();
error InvalidAmount();
error InvalidPath();
error DeadlineExpired();
error PathTokenMismatch();
error RouterSwapFailed(address router);
error UnprofitableTrade(uint256 amountIn, uint256 amountOut);

contract ArbitrageExecutor is Ownable {
    using SafeERC20 for IERC20;

    struct ExecutionParams {
        uint256 amountIn;
        uint256 minBuyOut;
        uint256 minSellOut;
        uint256 deadline;
    }

    address public immutable routerA;
    address public immutable routerB;

    event ArbitrageExecuted(
        address indexed tokenIn,
        address indexed tokenMid,
        uint256 amountIn,
        uint256 amountOut,
        uint256 profit,
        uint256 timestamp
    );

    event TokensRescued(address indexed token, address indexed to, uint256 amount);

    constructor(address _routerA, address _routerB, address _owner) Ownable(msg.sender) {
        if (_routerA == address(0) || _routerB == address(0) || _owner == address(0)) {
            revert InvalidAddress();
        }
        if (_routerA == _routerB) {
            revert InvalidRouterPair();
        }

        routerA = _routerA;
        routerB = _routerB;
        _transferOwnership(_owner);
    }

    function executeArbitrage(address[] calldata buyPath, address[] calldata sellPath, ExecutionParams calldata params)
        external
        onlyOwner
        returns (uint256 amountOut, uint256 profit)
    {
        if (block.timestamp > params.deadline) {
            revert DeadlineExpired();
        }
        if (params.amountIn == 0) {
            revert InvalidAmount();
        }

        _validateCyclePaths(buyPath, sellPath);

        address tokenIn = buyPath[0];
        address tokenMid = buyPath[buyPath.length - 1];

        IERC20(tokenIn).safeTransferFrom(msg.sender, address(this), params.amountIn);

        uint256 boughtAmount = _swap(routerA, params.amountIn, params.minBuyOut, buyPath, params.deadline);
        amountOut = _swap(routerB, boughtAmount, params.minSellOut, sellPath, params.deadline);

        if (amountOut <= params.amountIn) {
            revert UnprofitableTrade(params.amountIn, amountOut);
        }

        profit = amountOut - params.amountIn;

        IERC20(tokenIn).safeTransfer(owner(), amountOut);

        emit ArbitrageExecuted(tokenIn, tokenMid, params.amountIn, amountOut, profit, block.timestamp);
    }

    function rescueTokens(address token, address to, uint256 amount) external onlyOwner {
        if (token == address(0) || to == address(0)) {
            revert InvalidAddress();
        }

        IERC20(token).safeTransfer(to, amount);
        emit TokensRescued(token, to, amount);
    }

    function _validateCyclePaths(address[] calldata buyPath, address[] calldata sellPath) internal pure {
        if (buyPath.length < 2 || sellPath.length < 2) {
            revert InvalidPath();
        }

        address buyIn = buyPath[0];
        address buyOut = buyPath[buyPath.length - 1];
        address sellIn = sellPath[0];
        address sellOut = sellPath[sellPath.length - 1];

        if (buyIn != sellOut || buyOut != sellIn) {
            revert PathTokenMismatch();
        }
    }

    function _swap(address router, uint256 amountIn, uint256 amountOutMin, address[] calldata path, uint256 deadline)
        internal
        returns (uint256 amountOut)
    {
        IERC20(path[0]).forceApprove(router, 0);
        IERC20(path[0]).forceApprove(router, amountIn);

        try IUniswapV2Router02(router)
            .swapExactTokensForTokens(amountIn, amountOutMin, path, address(this), deadline) returns (
            uint256[] memory amounts
        ) {
            if (amounts.length != path.length) {
                revert RouterSwapFailed(router);
            }

            amountOut = amounts[amounts.length - 1];
        } catch {
            revert RouterSwapFailed(router);
        }
    }
}
