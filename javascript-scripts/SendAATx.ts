import * as fs from "fs";
import { utils, Wallet, Provider, EIP712Signer, Contract } from "zksync-ethers";
import * as ethers from "ethers";
import "dotenv/config";

const ZK_MINIMAL_ADDRESS = "0x564064E3d03d717f237e17d0AC2c58EfFa555507";
const SPENDER = "0xC3665f9d44b26B971804482713a9CA599670d311";
const USDC_ZKSYNC = "0x3265135C147C65c19FD1Cf3033075c905C259445";
const AMOUNT = ethers.parseUnits("5000000", "ether");

async function main() {
  console.log("Let's do this!");

  const provider = new Provider(process.env.ZKSYNC_SEPOLIA_RPC_URL!);
  const encryptedJson = fs.readFileSync(".encryptedKey.json", "utf8");
  let wallet = Wallet.fromEncryptedJsonSync(
    encryptedJson,
    process.env.PRIVATE_KEY_PASSWORD!
  );
  wallet = wallet.connect(provider);

  const zkMinimalAccountAbi = JSON.parse(
    fs.readFileSync(
      "./zkout/ZkMinimalAccount.sol/ZkMinimalAccount.json",
      "utf8"
    )
  )["abi"];
  const zkMinimalAccount = new Contract(
    ZK_MINIMAL_ADDRESS,
    zkMinimalAccountAbi,
    wallet
  );

  console.log(`Minimal Account Owner: ${await zkMinimalAccount.owner()}`);

  const usdcAbi = JSON.parse(
    fs.readFileSync("./zkout/ZkUSDC.sol/ZkUSDC.json", "utf8")
  )["abi"];
  const usdcContract = new Contract(USDC_ZKSYNC, usdcAbi, wallet);

  // Prepare approve calldata
  const approveCalldata = usdcContract.interface.encodeFunctionData("mint", [
    SPENDER,
    AMOUNT,
  ]);
  // Estimate gas and get gas price
  const gasLimit = await provider.estimateGas({
    from: wallet.address,
    to: USDC_ZKSYNC,
    data: approveCalldata,
  });
  const gasPrice = (await provider.getFeeData()).gasPrice!;

  // Get nonce
  const nonce = await provider.getTransactionCount(ZK_MINIMAL_ADDRESS);
  const chainId = (await provider.getNetwork()).chainId;
  // Build the Transaction struct as a JS object
  const transaction = {
    txType: 113,
    from: ZK_MINIMAL_ADDRESS,
    to: USDC_ZKSYNC,
    gasLimit: (gasLimit * 150n) / 100n,
    gasPerPubdataByteLimit: utils.DEFAULT_GAS_PER_PUBDATA_LIMIT,
    maxFeePerGas: gasPrice,
    maxPriorityFeePerGas: gasPrice,
    paymaster: ethers.ZeroAddress,
    nonce: nonce,
    value: 0n,
    reserved: [0n, 0n, 0n, 0n],
    data: approveCalldata,
    signature: "0x", // placeholder, will be replaced after signing
    factoryDeps: [],
    paymasterInput: "0x",
    reservedDynamic: "0x",
    chainId: chainId,
  };

  // Sign the transaction struct
  const unSignedTxHash = EIP712Signer.getSignedDigest(transaction);
  const signature = ethers.concat([
    ethers.Signature.from(wallet.signingKey.sign(unSignedTxHash)).serialized,
  ]);
  transaction.signature = signature;

  // Call the contract
  const txHash = ethers.ZeroHash;
  const suggestedSignedHash = txHash;

  console.log(`Minimal Account Nonce Before Tx: ${nonce}`);

  const sentTx = await zkMinimalAccount.executeTransaction(
    txHash,
    suggestedSignedHash,
    transaction
  );
  await sentTx.wait(1);

  console.log(
    `Transaction sent from Minimal Account: https://sepolia.explorer.zksync.io/tx/${sentTx.hash}`
  );
  // Checking that the nonce for the account has increased
  console.log(
    `Minimal Account Nonce After Tx: ${await provider.getTransactionCount(
      ZK_MINIMAL_ADDRESS
    )}`
  );
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error("❌ Error Sending AATx:", error);
    process.exit(1);
  });
