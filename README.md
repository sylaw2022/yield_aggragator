# Yield Aggregator: Technical Deep Dive

This project demonstrates a **Yield Aggregator**—a smart contract system that automatically moves user funds between different lending protocols (like Aave, Compound) to maximize returns (APY).

## 1. The Core Architecture

The system consists of three main entities acting in a chain:

```mermaid
graph LR
    User[User Wallet] -- 1. Deposit USDC --> Vault[Vault Contract]
    Vault -- 2. Deposit USDC --> Protocol[Active Lending Protocol]
    
    subgraph "On-Chain State"
    Vault -.->|Holds| VaultShares(User's Receipt)
    Protocol -.->|Holds| ProtocolBalance(Vault's Assets)
    end
```

### Entities
1.  **User**: Wants high yield but doesn't want to manually check rates every day.
2.  **Vault (`Vault.sol`)**: The "Middleman". It pools money from many users and acts as a single large investor. It issues `VaultShares` (an ERC20 token) as receipts.
3.  **Lending Protocol (`MockLendingProtocol.sol`)**: The "Bank". It takes deposits and pays interest (simulated by block time).

---

## 2. Technical Flow: Deposit
**Goal**: User deposits 100 USDC and gets 100 VaultShares.

### Step 1: User Approval
Before the Vault can touch the user's money, the user must approve the Vault on the USDC contract.
*(This happens on the USDC contract, not shown in Vault code usually)*.

### Step 2: The Logic (`Vault.sol`)
```solidity
function deposit(uint256 amount) external {
    // 1. Pull User's Funds
    // The Vault asks USDC contract: "Move money from User to Me"
    asset.transferFrom(msg.sender, address(this), amount);

    // 2. Approve Protocol
    // The Vault asks USDC contract: "Allow the Active Protocol to take My money"
    asset.approve(address(activeProtocol), amount);
    
    // 3. Push to Protocol
    // The Vault tells Protocol: "Take the money and invest it"
    activeProtocol.deposit(amount);

    // 4. Issue Receipt
    // The Vault updates its internal ledger: "User owns 100 shares"
    _mint(msg.sender, amount);
}
```

**Key Concept: Double Approval**:
*   User approves Vault.
*   Vault approves Protocol.
Money flows: `User -> Vault -> Protocol`.

---

## 3. Technical Flow: Rebalancing (The "Yield" Part)
**Goal**: Protocol A offers 2% APY. Protocol B offers 10% APY. We move the money.

This is triggered by an **Off-Chain Bot** (Python script) that monitors rates.

### The Code (`Vault.sol`)
```solidity
function rebalance(address bestProtocol) external {
    // 1. Withdraw EVERYTHING from the old (low yield) protocol
    uint256 totalAssets = activeProtocol.getBalance(address(this));
    activeProtocol.withdraw(totalAssets);
    
    // 2. Switch the variable
    activeProtocol = MockLendingProtocol(bestProtocol);
    
    // 3. Deposit EVERYTHING into the new (high yield) protocol
    asset.approve(address(activeProtocol), totalAssets);
    activeProtocol.deposit(totalAssets);
}
```

**Why it works**:
*   The **Users** do nothing. They still hold their `VaultShares`.
*   The **Underlying Asset** (USDC) is physically moved from Bank A to Bank B.
*   From that moment on, the interest accumulates faster.

---

## 4. Technical Flow: Withdrawal
**Goal**: User wants their money back (plus profit).

### The Logic
1.  User owns 100 Shares.
2.  Suppose the Vault generated yield, and now 1 Share = 1.1 USDC (Exchange Rate).
3.  User calls `withdraw(100 shares)`.

```solidity
function withdraw(uint256 shares) external {
    // 1. Burn Receipt
    // User destroys their proof of ownership
    _burn(msg.sender, shares);

    // 2. Withdraw from Protocol
    // Vault takes the actual USDC liquid cash from the lending protocol
    activeProtocol.withdraw(shares); 

    // 3. Send to User
    asset.transfer(msg.sender, shares);
}
```
*(Note: In a real production vault, we calculate the exchange rate `totalAssets / totalShares` to determine exactly how much USDC 1 share is worth. In our simplified mock, we assumed 1:1 for clarity, but the profit mechanism remains the same).*

## 5. Summary of Roles

| Contract | Role / Analogy | Responsibility |
| :--- | :--- | :--- |
| **USDC (ERC20)** | **The Database / Ledger** | Tracks who owns how much liquid cash. Passive. |
| **Vault** | **Fund Manager** | Takes user money, issues receipts (`_mint`), and routes capital to the best strategy. |
| **Protocol** | **Savings Account** | Takes deposits and increases the balance over time (APY). |
| **Bot** | **Analyst** | Watches the market off-chain and tells the Fund Manager (Vault) when to switch strategies. |
