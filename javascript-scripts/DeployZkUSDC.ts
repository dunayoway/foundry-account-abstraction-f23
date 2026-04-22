import * as fs from "fs";
import { Wallet, Provider, Contract, ContractFactory } from "zksync-ethers";
import "dotenv/config";

async function main() {
  let provider = new Provider(process.env.ZKSYNC_SEPOLIA_RPC_URL!);
  const encryptedJson = fs.readFileSync(".encryptedKey.json", "utf8");
  let wallet = Wallet.fromEncryptedJsonSync(
    encryptedJson,
    process.env.PRIVATE_KEY_PASSWORD!
  );
  wallet = wallet.connect(provider);
  const artifact = JSON.parse(
    fs.readFileSync("./zkout/ZkUSDC.sol/ZkUSDC.json", "utf8")
  );
  const abi = artifact.abi;
  const bytecode = artifact.bytecode.object;
  const usdcFactory = new ContractFactory(abi, bytecode, wallet);

  console.log(`Deploying USDC...`);
  const usdc = await usdcFactory.deploy();

  console.log(
    `USDC deployed to: ${await usdc.getAddress()} at https://sepolia.explorer.zksync.io/tx/${
      usdc.deploymentTransaction()!.hash
    }`
  );
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
