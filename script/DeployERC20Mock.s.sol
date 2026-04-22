// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
import {ERC20Mock} from "@openzeppelin/contracts/mocks/token/ERC20Mock.sol";
import {HelperConfig} from "./HelperConfig.s.sol";

contract DeployERC20Mock is Script {
    ERC20Mock usdt;
    HelperConfig helperConfig;
    uint256 constant AMOUNT = 1000 ether;

    function run() external {
        deployUSDT();
    }

    function deployUSDT() public {
        helperConfig = new HelperConfig();
        address account = helperConfig.getConfig().account;
        vm.startBroadcast();
        usdt = new ERC20Mock("USDC", "USDC");
        usdt.mint(account, AMOUNT);
        vm.stopBroadcast();
        console.log("Deployed ERC20Mock at:", address(usdt));
    }
}
