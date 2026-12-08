const { ethers } = require("hardhat");

async function main() {
  console.log("Deploying MultiSigWallet...");

  const Factory = await ethers.getContractFactory("MultiSigWallet");
  const contract = await Factory.deploy();
  await contract.deployed();

  console.log("MultiSigWallet deployed to:", contract.address);
}

main().then(() => process.exit(0)).catch((error) => { console.error(error); process.exit(1); });
