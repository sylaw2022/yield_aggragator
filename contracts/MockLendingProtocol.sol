// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract MockLendingProtocol {
    IERC20 public token;
    string public name;
    uint256 public apy; // Basis points (e.g. 500 = 5%)

    mapping(address => uint256) public balances;
    mapping(address => uint256) public lastUpdate;

    constructor(address _token, string memory _name) {
        token = IERC20(_token);
        name = _name;
        apy = 0;
    }

    function setAPY(uint256 _apy) external {
        apy = _apy;
    }

    // Simulate yield by calculating interest since last update
    function getBalance(address user) public view returns (uint256) {
        uint256 principal = balances[user];
        if (principal == 0) return 0;
        
        uint256 timeElapsed = block.timestamp - lastUpdate[user];
        // Simple interest for simulation: principal + (principal * apy * time / 1 year)
        // apy is in basis points (10000 = 100%)
        uint256 interest = (principal * apy * timeElapsed) / (10000 * 365 days);
        return principal + interest;
    }

    function deposit(uint256 amount) external {
        // First claim any pending interest
        uint256 currentBalance = getBalance(msg.sender);
        
        token.transferFrom(msg.sender, address(this), amount);
        
        // Update balance to be current balance (inc interest) + new deposit
        balances[msg.sender] = currentBalance + amount;
        lastUpdate[msg.sender] = block.timestamp;
    }

    function withdraw(uint256 amount) external {
        uint256 currentBalance = getBalance(msg.sender);
        require(currentBalance >= amount, "Insufficient balance");

        // Update balance first to prevent reentrancy
        balances[msg.sender] = currentBalance - amount;
        lastUpdate[msg.sender] = block.timestamp;

        // In a real protocol, we would mint/burn shares. 
        // Here we just assume the protocol has enough 'yield' (extra tokens) for simulation.
        // For this mock, we might need to mint extra tokens to the protocol if it runs out.
        // BUT for simplicity, we assume the user just gets back what's tracked.
        // *NOTE*: The Protocol needs to hold enough tokens. 
        // For this simple mock, we won't actually transfer the *interest* if the protocol doesn't have it.
        // To fix this, we will just mint more tokens in the main script if needed, or assume infinite liquidity.
        token.transfer(msg.sender, amount);
    }
    
    // Helper to fund the protocol (so it can pay out interest)
    // In a real scenario, borrowers pay this interest.
    function fundProtocol(uint256 amount) external {
        token.transferFrom(msg.sender, address(this), amount);
    }
}
