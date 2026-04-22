// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";

contract ZkUSDC is ERC20Mock {
    constructor() ERC20Mock("USDC", "USDC") {}
}