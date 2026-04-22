import * as fs from "fs";
import * as ethers from "ethers";
import { Provider, Wallet, Contract } from "zksync-ethers";
import "dotenv/config";

// USDC mock contract deployed to zkSync
const USDC_ZKSYNC = "0x3265135C147C65c19FD1Cf3033075c905C259445";
const RECIPIENT = "0xE60B9C8a0dD31CD8b9fC74D2F2BcA15b1Ac01A4a";
const AMOUNT = ethers.parseUnits("1000000000000", 18); // 1 USDC, assuming 18 decimals

async function main() {
  const zkProvider = new Provider(process.env.ZKSYNC_SEPOLIA_RPC_URL!);

  // Decrypt encrypted key and connect signer
  const encryptedJson = fs.readFileSync(".encryptedKey.json", "utf8");
  const wallet = await Wallet.fromEncryptedJson(
    encryptedJson,
    process.env.PRIVATE_KEY_PASSWORD!
  );
  const signer = wallet.connect(zkProvider);

  // Load ABI of USDC contract
  const usdcAbi = JSON.parse(
    fs.readFileSync("./zkout/ZkUSDC.sol/ZkUSDC.json", "utf8")
  )["abi"];

  const usdcContract = new Contract(USDC_ZKSYNC, usdcAbi, signer);

  console.log("Sending mint transaction...");
  const tx = await usdcContract.mint(RECIPIENT, AMOUNT);
  await tx.wait(1);
  console.log(
    `Transaction confirmed at https://sepolia.explorer.zksync.io/tx/${tx.hash}`
  );
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
