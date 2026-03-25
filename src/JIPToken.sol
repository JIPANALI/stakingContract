// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract JIPToken is ERC20, Ownable {
    
    constructor() ERC20("JIP", "JIP") Ownable(msg.sender) {}

    /**
     * @dev Overrides the default 18 decimals to use 9 decimals instead.
     */
    function decimals() public view virtual override returns (uint8) {
        return 9;
    }

    /**
     * @dev Mints new tokens. Only the owner (Staking contract) can call this.
     */
    function mint(address to, uint256 amount) external onlyOwner {
        _mint(to, amount);
    }

    /**
     * @dev Burns tokens. Only the owner (Staking contract) can call this.
     */
    function burn(address from, uint256 amount) external onlyOwner {
        _burn(from, amount);
    }
}