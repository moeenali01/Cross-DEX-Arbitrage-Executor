// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {ArbitrageExecutor} from "../src/ArbitrageExecutor.sol";

contract DeployArbitrageExecutorScript is Script {
    // Defaults are Ethereum mainnet routers.
    address internal constant DEFAULT_UNISWAP_V2_ROUTER = 0x7a250d5630B4cF539739dF2C5dAcb4c659F2488D;
    address internal constant DEFAULT_SUSHISWAP_V2_ROUTER = 0xd9e1cE17f2641f24aE83637ab66a2cca9C378B9F;

    function run() external returns (ArbitrageExecutor executor) {
        address owner = vm.envOr("ARBITRAGE_OWNER", msg.sender);
        address routerA = vm.envOr("ROUTER_A", DEFAULT_UNISWAP_V2_ROUTER);
        address routerB = vm.envOr("ROUTER_B", DEFAULT_SUSHISWAP_V2_ROUTER);

        vm.startBroadcast();
        executor = new ArbitrageExecutor(routerA, routerB, owner);
        vm.stopBroadcast();
    }
}
