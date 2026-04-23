# ⚡ Cross-DEX Arbitrage Engine

<div align="center">

![Solidity](https://img.shields.io/badge/Solidity-0.8.24-363636?logo=solidity&logoColor=white)
![Foundry](https://img.shields.io/badge/Foundry-Framework-FFB000)
![DEX](https://img.shields.io/badge/DEX-Uniswap%20V2%20%7C%20SushiSwap%20V2-1f6feb)
![Network](https://img.shields.io/badge/Network-Ethereum%20Mainnet-3c3c3d?logo=ethereum&logoColor=white)
![Pattern](https://img.shields.io/badge/Pattern-Two--Leg%20Arbitrage-00a86b)
![License](https://img.shields.io/badge/License-MIT-0b5fff)

</div>

A modular, security-focused Foundry project for owner-controlled two-leg arbitrage execution across **Uniswap V2** and **SushiSwap V2** on Ethereum mainnet.

### 🔍 What It Does

The executor performs a strict arbitrage cycle:

1. Buy intermediate token on Router A
2. Sell back on Router B
3. Revert unless the roundtrip is profitable

This repository includes separated contracts, real mainnet constants, deep edge-case tests, fork integration tests, and deployment scripts.

---

## 🎯 Why This Project

Most arbitrage examples are either too toy-like or monolithic. This implementation is built around practical engineering standards:

- **Modular architecture** with clean contract boundaries
- **Explicit safety checks** and custom errors
- **Mainnet-accurate constants** for routers/factories/tokens
- **Fork-based validation** against live deployed contracts
- **High source coverage** and branch-focused unit tests

---

## 🧠 Core Logic

`ArbitrageExecutor` performs a deterministic two-swap route:

- Transfer input token from owner to executor
- Swap #1 on `routerA` using `buyPath` (example: WETH -> USDC)
- Swap #2 on `routerB` using `sellPath` (example: USDC -> WETH)
- Enforce profitability: `amountOut > amountIn`
- Revert on invalid path, router failure, deadline expiry, or non-profit
- Return final output to owner

### 🔐 Path Invariants

The cycle is enforced by validation:

- `buyPath.length >= 2`
- `sellPath.length >= 2`
- `buyPath[0] == sellPath[last]`
- `buyPath[last] == sellPath[0]`

This guarantees a closed loop `Token A -> Token B -> Token A`.

---

## 🧩 Architecture Snapshot

```mermaid
flowchart LR
    O[Owner] -->|approve + execute| E[ArbitrageExecutor]
    E -->|swapExactTokensForTokens| UA[Router A: Uniswap V2]
    UA --> E
    E -->|swapExactTokensForTokens| SB[Router B: SushiSwap V2]
    SB --> E
    E -->|profitful return| O
```

---

## ✨ Features

- Owner-only execution and rescue operations
- Gas-efficient custom errors
- Defensive router response checks
- Safe ERC20 interactions via OpenZeppelin `SafeERC20`
- Dedicated Ethereum mainnet constants contract
- Separate deployment scripts per deployable contract
- Unit tests for success/failure and edge branches
- Fork tests for live Uniswap/Sushi assumptions

---

## 🗺️ Mainnet Constants

`MainnetAddressBook` includes canonical Ethereum addresses for:

- Tokens: `WETH`, `USDC`, `USDT`, `DAI`
- Uniswap V2: `factory`, `router`
- SushiSwap V2: `factory`, `router`
- Helper paths: WETH/USDC, USDC/WETH, WETH/DAI, DAI/WETH

---

## 📁 Project Structure

```text
Arb_1/
├── foundry.toml
├── README.md
├── script/
│   ├── DeployArbitrageExecutor.s.sol
│   └── DeployMainnetAddressBook.s.sol
├── src/
│   ├── ArbitrageExecutor.sol
│   ├── constants/
│   │   └── MainnetAddressBook.sol
│   └── interfaces/
│       ├── IUniswapV2Factory.sol
│       ├── IUniswapV2Pair.sol
│       └── IUniswapV2Router02.sol
└── test/
    ├── ArbitrageExecutor.fork.t.sol
    ├── ArbitrageExecutor.unit.t.sol
    ├── MainnetAddressBook.t.sol
    └── mocks/
        ├── MockERC20.sol
        └── MockRouter.sol
```

---

## 🧱 Contracts Overview

### `src/ArbitrageExecutor.sol`

Primary execution contract.

- `executeArbitrage(...)` for two-leg cycle execution
- `rescueTokens(...)` for owner token recovery
- `_validateCyclePaths(...)` for loop correctness
- `_swap(...)` for isolated router interaction and validation

### `src/constants/MainnetAddressBook.sol`

Single source of truth for token/router/factory addresses and common path helpers.

### `src/interfaces/*.sol`

Minimal reusable protocol interfaces for Router, Factory, and Pair contracts.

---

## 🧪 Testing Strategy

### 1. Unit Tests

`test/ArbitrageExecutor.unit.t.sol` covers:

- constructor guards
- ownership restrictions
- deadline and amount checks
- invalid path handling
- router revert and malformed outputs
- unprofitable cycle revert
- rescue token flows
- transfer failure handling

### 2. Constants Tests

`test/MainnetAddressBook.t.sol` validates hardcoded addresses and helper path outputs.

### 3. Fork Tests

`test/ArbitrageExecutor.fork.t.sol` validates live assumptions:

- configured addresses have deployed bytecode
- routers map to expected factories and WETH
- WETH/USDC pairs exist and have reserves
- routers return non-zero quotes for a common path

---

## ⚙️ Setup

### Prerequisites

- [Foundry](https://book.getfoundry.sh/getting-started/installation)

### Install dependencies (if needed)

```bash
forge install
```

### Build

```bash
forge build
```

### Format

```bash
forge fmt
```

---

## ▶️ Run Tests

### All tests (offline-friendly)

```bash
forge test --offline
```

### Fork tests (requires RPC)

```bash
MAINNET_RPC_URL=<YOUR_ETHEREUM_RPC_URL> \
forge test --match-path test/ArbitrageExecutor.fork.t.sol -vv
```

---

## 📊 Coverage

For **source-contract-only** coverage:

```bash
forge coverage --offline --report summary --exclude-tests --no-match-coverage 'script/'
```

Current source coverage in this repo state is full.

---

## 🚀 Deployment

### Deploy Address Book

```bash
forge script script/DeployMainnetAddressBook.s.sol:DeployMainnetAddressBookScript \
  --rpc-url <RPC_URL> --private-key <PRIVATE_KEY> --broadcast
```

### Deploy Arbitrage Executor

Defaults:

- `ROUTER_A = UniswapV2Router02`
- `ROUTER_B = SushiSwapV2Router`
- `ARBITRAGE_OWNER = broadcaster` (if omitted)

```bash
ARBITRAGE_OWNER=<OWNER_ADDRESS> \
ROUTER_A=<OPTIONAL_ROUTER_A> \
ROUTER_B=<OPTIONAL_ROUTER_B> \
forge script script/DeployArbitrageExecutor.s.sol:DeployArbitrageExecutorScript \
  --rpc-url <RPC_URL> --private-key <PRIVATE_KEY> --broadcast
```

---



## 🛡️ Security Notes

- Arbitrage is highly sensitive to MEV, latency, and slippage
- Configure `minBuyOut` and `minSellOut` conservatively
- Use short deadlines for execution safety
- Executor is intentionally owner-controlled (not permissionless)
- Always dry-run on a fork before broadcasting mainnet transactions

---

## 🧭 Future Enhancements

- Multi-hop and dynamic route selection
- Flash-loan capital path integration
- Off-chain quote simulation + on-chain execution relay
- Configurable minimum profit threshold in bps
- Role-based operator model for controlled automation

---


