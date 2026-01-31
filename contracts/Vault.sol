// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./MockLendingProtocol.sol";

contract Vault is ERC20 {
    IERC20 public asset;
    MockLendingProtocol public activeProtocol;

    constructor(address _asset, address _initialProtocol) ERC20("Yield Vault Token", "yvTKN") {
        asset = IERC20(_asset);
        activeProtocol = MockLendingProtocol(_initialProtocol);
    }

    function deposit(uint256 amount) external {
        // 1. Transfer asset from user to Vault
        asset.transferFrom(msg.sender, address(this), amount);

        // 2. Deposit into active protocol
        asset.approve(address(activeProtocol), amount);
        activeProtocol.deposit(amount);

        // 3. Mint Vault shares 1:1 (Simplified - real vault would calculate based on total assets)
        _mint(msg.sender, amount);
    }

    function withdraw(uint256 shares) external {
        // 1. Burn shares
        _burn(msg.sender, shares);

        // 2. Withdraw from protocol
        // In a real vault, we check if we have enough loose funds, if not we withdraw.
        // Here we just withdraw from protocol directly.
        activeProtocol.withdraw(shares); // Simplified 1:1

        // 3. Send to user
        asset.transfer(msg.sender, shares);
    }

    function totalAssets() public view returns (uint256) {
        return activeProtocol.getBalance(address(this));
    }

    // Admin/Bot function to switch to a better protocol
    function rebalance(address bestProtocol) external {
        require(bestProtocol != address(activeProtocol), "Already active");
        
        uint256 totalBalance = activeProtocol.getBalance(address(this));
        
        // 1. Withdraw everything from old protocol
        activeProtocol.withdraw(totalBalance);
        
        // 2. Update active protocol
        activeProtocol = MockLendingProtocol(bestProtocol);
        
        // 3. Deposit everything into new protocol
        asset.approve(address(activeProtocol), totalBalance);
        activeProtocol.deposit(totalBalance);
    }
}
