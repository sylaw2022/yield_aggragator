const hre = require("hardhat");
const fs = require("fs");

async function main() {
    const [deployer] = await hre.ethers.getSigners();
    console.log("Deploying contracts with the account:", deployer.address);

    // 1. Deploy Mock Token
    const MockToken = await hre.ethers.getContractFactory("MockToken");
    const token = await MockToken.deploy();
    await token.waitForDeployment(); // Updated for newer Hardhat/Ethers
    const tokenAddress = await token.getAddress();
    console.log("MockToken deployed to:", tokenAddress);

    // 2. Deploy Protocols
    const MockLendingProtocol = await hre.ethers.getContractFactory("MockLendingProtocol");

    const protocolA = await MockLendingProtocol.deploy(tokenAddress, "Protocol A");
    await protocolA.waitForDeployment();
    const protocolAAddress = await protocolA.getAddress();
    console.log("Protocol A deployed to:", protocolAAddress);
    // Set 5% APY
    await protocolA.setAPY(500);

    const protocolB = await MockLendingProtocol.deploy(tokenAddress, "Protocol B");
    await protocolB.waitForDeployment();
    const protocolBAddress = await protocolB.getAddress();
    console.log("Protocol B deployed to:", protocolBAddress);
    // Set 3% APY (initially lower)
    await protocolB.setAPY(300);

    // 3. Deploy Vault
    const Vault = await hre.ethers.getContractFactory("Vault");
    const vault = await Vault.deploy(tokenAddress, protocolAAddress);
    await vault.waitForDeployment();
    const vaultAddress = await vault.getAddress();
    console.log("Vault deployed to:", vaultAddress);

    // 4. Initial Funding & Setup
    // Mint some tokens to deployer to play with
    // (Deployer already has 1M from constructor)

    // Save addresses to file for bot to read
    const addresses = {
        token: tokenAddress,
        protocolA: protocolAAddress,
        protocolB: protocolBAddress,
        vault: vaultAddress
    };
    fs.writeFileSync("addresses.json", JSON.stringify(addresses, null, 2));
}

main().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});
