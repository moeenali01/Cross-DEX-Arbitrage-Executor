// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract MainnetAddressBook {
    // Canonical token addresses on Ethereum mainnet.
    address public constant WETH = 0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2;
    address public constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address public constant USDT = 0xdAC17F958D2ee523a2206206994597C13D831ec7;
    address public constant DAI = 0x6B175474E89094C44Da98b954EedeAC495271d0F;

    // Uniswap v2 deployment addresses on Ethereum mainnet.
    address public constant UNISWAP_V2_FACTORY = 0x5C69bEe701ef814a2B6a3EDD4B1652CB9cc5aA6f;
    address public constant UNISWAP_V2_ROUTER = 0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D;

    // SushiSwap v2 deployment addresses on Ethereum mainnet.
    address public constant SUSHISWAP_V2_FACTORY = 0xC0AEe478e3658e2610c5F7A4A2E1777cE9e4f2Ac;
    address public constant SUSHISWAP_V2_ROUTER = 0xd9e1cE17f2641f24aE83637ab66a2cca9C378B9F;

    function wethUsdcPath() external pure returns (address[] memory path) {
        path = new address[](2);
        path[0] = WETH;
        path[1] = USDC;
    }

    function usdcWethPath() external pure returns (address[] memory path) {
        path = new address[](2);
        path[0] = USDC;
        path[1] = WETH;
    }

    function wethDaiPath() external pure returns (address[] memory path) {
        path = new address[](2);
        path[0] = WETH;
        path[1] = DAI;
    }

    function daiWethPath() external pure returns (address[] memory path) {
        path = new address[](2);
        path[0] = DAI;
        path[1] = WETH;
    }
}
