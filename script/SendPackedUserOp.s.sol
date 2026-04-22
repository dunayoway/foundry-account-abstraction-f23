// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script, console} from "forge-std/Script.sol";
// import {PackedUserOperation} from "account-abstraction/interfaces/PackedUserOperation.sol";
import {UserOperation} from "src/ethereum/UserOperation.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
// import {IEntryPoint} from "account-abstraction/interfaces/IEntryPoint.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {IERC20} from "@openzeppelin/contracts/interfaces/IERC20.sol";
import {MinimalAccount} from "src/ethereum/MinimalAccount.sol";

interface IEntryPoint {
    event UserOperationEvent(
        bytes32 indexed userOpHash,
        address indexed sender,
        address indexed paymaster,
        uint256 nonce,
        bool success,
        uint256 actualGasCost,
        uint256 actualGasUsed
    );

    event AccountDeployed(bytes32 indexed userOpHash, address indexed sender, address factory, address paymaster);

    event UserOperationRevertReason(
        bytes32 indexed userOpHash, address indexed sender, uint256 nonce, bytes revertReason
    );

    event PostOpRevertReason(bytes32 indexed userOpHash, address indexed sender, uint256 nonce, bytes revertReason);

    event UserOperationPrefundTooLow(bytes32 indexed userOpHash, address indexed sender, uint256 nonce);

    event BeforeExecution();

    event SignatureAggregatorChanged(address indexed aggregator);

    error FailedOp(uint256 opIndex, string reason);

    error FailedOpWithRevert(uint256 opIndex, string reason, bytes inner);

    error PostOpReverted(bytes returnData);

    error SignatureValidationFailed(address aggregator);

    // Return value of getSenderAddress.
    error SenderAddressResult(address sender);

    // // UserOps handled, per aggregator.
    // struct UserOpsPerAggregator {
    //     UserOperation[] userOps;
    //     // Aggregator address
    //     IAggregator aggregator;
    //     // Aggregated signature
    //     bytes signature;
    // }

    function handleOps(UserOperation[] calldata ops, address payable beneficiary) external;

    // function handleAggregatedOps(
    //     UserOpsPerAggregator[] calldata opsPerAggregator,
    //     address payable beneficiary
    // ) external;

    function getUserOpHash(UserOperation calldata userOp) external view returns (bytes32);

    struct ReturnInfo {
        uint256 preOpGas;
        uint256 prefund;
        uint256 accountValidationData;
        uint256 paymasterValidationData;
        bytes paymasterContext;
    }

    function getSenderAddress(bytes memory initCode) external;

    error DelegateAndRevert(bool success, bytes ret);

    function delegateAndRevert(address target, bytes calldata data) external;

    // function senderCreator() external view returns (ISenderCreator);
}

contract SendPackedUserOp is Script {
    using MessageHashUtils for bytes32;

    address dApp = 0xD32200f7C0F4573b47320ad98573aF2FcD28648D; // erc20 address
    address spender = 0x46f83A7aB7B5f89b4979977548BD0d430cbCCbC7;
    address minimalAccountAddress = 0xc29246d78dE82f6babA8462Da44438989A5EF344;
    uint256 constant AMOUNT = 5 ether;

    function run() public {
        HelperConfig helperConfig = new HelperConfig();
        address dest = dApp;
        uint256 value = 0;
        bytes memory functionData = abi.encodeWithSelector(IERC20.approve.selector, spender, AMOUNT);
        bytes memory executeCallData =
            abi.encodeWithSelector(MinimalAccount.execute.selector, dest, value, functionData);
        UserOperation memory userOp =
            generateSignedUserOperation(executeCallData, helperConfig.getConfig(), minimalAccountAddress);
        UserOperation[] memory ops = new UserOperation[](1);
        ops[0] = userOp;
        vm.startBroadcast();
        IEntryPoint(helperConfig.getConfig().entryPoint).handleOps(ops, payable(helperConfig.getConfig().account));
        vm.stopBroadcast();
    }

    function generateSignedUserOperation(
        bytes memory callData,
        HelperConfig.NetworkConfig memory config,
        address minimalAccount
    ) public view returns (UserOperation memory) {
        // 1. Generate the unsigned data
        uint256 nonce = vm.getNonce(minimalAccount) - 1;
        UserOperation memory userOp = _generateUnsignedUserOperation(callData, minimalAccount, nonce);
        // 2. Get the userOp hash
        bytes32 userOpHash = IEntryPoint(config.entryPoint).getUserOpHash(userOp);
        bytes32 digest = userOpHash.toEthSignedMessageHash();
        // 2. Sign it
        uint8 v;
        bytes32 r;
        bytes32 s;
        uint256 ANVIL_DEFAULT_KEY = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
        if (block.chainid == 31337) {
            (v, r, s) = vm.sign(ANVIL_DEFAULT_KEY, digest);
        } else {
            (v, r, s) = vm.sign(config.account, digest);
        }
        userOp.signature = abi.encodePacked(r, s, v); // Note the order
        return userOp;
    }

    function _generateUnsignedUserOperation(bytes memory callData, address sender, uint256 nonce)
        internal
        pure
        returns (UserOperation memory)
    {
        uint256 verificationGasLimit = 200000;
        uint256 callGasLimit = 200000;
        uint256 preVerificationGas = 50000;
        uint256 maxPriorityFeePerGas = 2 gwei;
        uint256 maxFeePerGas = 4 gwei;
        return UserOperation({
            sender: sender,
            nonce: nonce,
            initCode: hex"",
            callData: callData,
            callGasLimit: callGasLimit,
            verificationGasLimit: verificationGasLimit,
            preVerificationGas: preVerificationGas,
            maxFeePerGas: maxFeePerGas,
            maxPriorityFeePerGas: maxPriorityFeePerGas,
            paymasterAndData: hex"",
            signature: hex""
        });
        // return UserOperation({
        //     sender: sender,
        //     nonce: nonce,
        //     initCode: hex"",
        //     callData: callData,
        //     accountGasLimits: bytes32(uint256(verificationGasLimit) << 128 | callGasLimit),
        //     preVerificationGas: verificationGasLimit,
        //     gasFees: bytes32(uint256(maxPriorityFeePerGas) << 128 | maxFeePerGas),
        //     paymasterAndData: hex"",
        //     signature: hex""
        // });
    }
}
