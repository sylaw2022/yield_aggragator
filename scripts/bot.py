import json
import time
import random
from web3 import Web3

# Connect to local Hardhat node
w3 = Web3(Web3.HTTPProvider("http://127.0.0.1:8545"))

def load_contract(name, address):
    # Load ABI from Hardhat artifacts
    # Note: Path depends on contract name and structure
    path = f"artifacts/contracts/{name}.sol/{name}.json"
    with open(path) as f:
        artifact = json.load(f)
    return w3.eth.contract(address=address, abi=artifact["abi"])

def main():
    if not w3.is_connected():
        print("Error: Could not connect to Hardhat node")
        return

    print("Connected to Hardhat node")

    # Load addresses
    try:
        with open("addresses.json") as f:
            addresses = json.load(f)
    except FileNotFoundError:
        print("addresses.json not found. Run deploy script first.")
        return

    # Load contracts
    vault = load_contract("Vault", addresses["vault"])
    protocol_a = load_contract("MockLendingProtocol", addresses["protocolA"])
    protocol_b = load_contract("MockLendingProtocol", addresses["protocolB"])
    
    # Account 0 as bot/admin
    bot_account = w3.eth.accounts[0]
    print(f"Bot Account: {bot_account}")

    # Simulation loop
    cycle = 0
    while True:
        cycle += 1
        print(f"\n--- Cycle {cycle} ---")
        
        # 1. Fetch current APYs (In real world, fetch from API or on-chain view)
        # Here we simulate market changes by directly modifying the Mock contracts
        # Randomly fluctuate APYs
        new_apy_a = random.randint(100, 800) # 1% - 8%
        new_apy_b = random.randint(100, 800) # 1% - 8%
        
        print(f"Simulating market update...")
        # Tx to update APY for simulation
        tx_a = protocol_a.functions.setAPY(new_apy_a).transact({'from': bot_account})
        tx_b = protocol_b.functions.setAPY(new_apy_b).transact({'from': bot_account})
        # Wait for txs (optional in local dev as it's instant usually)
        
        print(f"Protocol A APY: {new_apy_a/100}%")
        print(f"Protocol B APY: {new_apy_b/100}%")

        # 2. Check current active protocol
        # We need to know which one is active. The Vault has 'activeProtocol'
        active_protocol_addr = vault.functions.activeProtocol().call()
        
        current_name = "Unknown"
        if active_protocol_addr == addresses["protocolA"]:
            current_name = "Protocol A"
            current_apy = new_apy_a
            other_protocol_addr = addresses["protocolB"]
            other_apy = new_apy_b
        else:
            current_name = "Protocol B"
            current_apy = new_apy_b
            other_protocol_addr = addresses["protocolA"]
            other_apy = new_apy_a

        print(f"Vault is currently in: {current_name} ({current_apy/100}%)")

        # 3. Decision Logic
        # Simple Logic: If other > current + buffer (e.g. 0.5%), rebalance.
        # This prevents thrashing directly on small differences due to gas costs.
        buffer = 50 # 0.5%
        
        if other_apy > current_apy + buffer:
            print(f">>> OPPORTUNITY FOUND! Rebalancing to better protocol...")
            try:
                tx = vault.functions.rebalance(other_protocol_addr).transact({'from': bot_account})
                receipt = w3.eth.wait_for_transaction_receipt(tx)
                print(f"Rebalance successful! Tx Hash: {receipt.transactionHash.hex()}")
                
                # Check new total assets
                total_assets = vault.functions.totalAssets().call()
                print(f"Vault Total Assets Loop: {total_assets}")
            except Exception as e:
                print(f"Rebalance failed: {e}")
        else:
            print("Usage is optimal (or diff too small). No action.")

        # Sleep
        time.sleep(5)

if __name__ == "__main__":
    main()
