// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {IERC20} from "openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";
import {IUniswapV2Router02} from "../../src/interfaces/IUniswapV2Router02.sol";

contract MockRouter is IUniswapV2Router02 {
    enum Mode {
        Success,
        RevertSwap,
        EmptyAmounts,
        SingleAmount
    }

    Mode public mode = Mode.Success;
    uint256 public nextAmountOut;

    function setMode(Mode _mode) external {
        mode = _mode;
    }

    function setNextAmountOut(uint256 amountOut) external {
        nextAmountOut = amountOut;
    }

    function factory() external pure returns (address) {
        return address(0);
    }

    function WETH() external pure returns (address) {
        return address(0);
    }

    function getAmountsOut(uint256 amountIn, address[] calldata path) external view returns (uint256[] memory amounts) {
        amounts = new uint256[](path.length);
        amounts[0] = amountIn;
        amounts[path.length - 1] = nextAmountOut;
    }

    function swapExactTokensForTokens(uint256 amountIn, uint256, address[] calldata path, address to, uint256)
        external
        returns (uint256[] memory amounts)
    {
        if (mode == Mode.RevertSwap) {
            revert("MOCK_SWAP_REVERTED");
        }

        IERC20(path[0]).transferFrom(msg.sender, address(this), amountIn);

        if (mode == Mode.EmptyAmounts) {
            amounts = new uint256[](0);
            return amounts;
        }

        if (mode == Mode.SingleAmount) {
            amounts = new uint256[](1);
            amounts[0] = amountIn;
            return amounts;
        }

        amounts = new uint256[](path.length);
        amounts[0] = amountIn;
        amounts[path.length - 1] = nextAmountOut;

        IERC20(path[path.length - 1]).transfer(to, nextAmountOut);
    }
}
