// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.20;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

interface IJIPToken {
    function mint(address to, uint256 amount) external;
    function burn(address from, uint256 amount) external;
}

contract Staking is Ownable {
    using SafeERC20 for IERC20;

    IJIPToken public jipToken;
    
    address public constant ETH_ADDRESS = address(0);
    address public immutable USDC_ADDRESS;
    address public immutable USDT_ADDRESS;

    uint256 public rewardRate = 100; 
    uint256 public totalGlobalStakedPower;

    mapping(address => mapping(address => uint256)) public userTokenStakedBalance;
    mapping(address => uint256) public userTotalStakedPower;
    mapping(address => uint256) public lastUpdateTime;
    mapping(address => uint256) public rewards;

    event Staked(address indexed user, address indexed token, uint256 amount);
    event Unstaked(address indexed user, address indexed token, uint256 amount);
    event RewardClaimed(address indexed user, uint256 amount);

    constructor(
        address _initialJipToken, 
        address _usdcAddress, 
        address _usdtAddress
    ) Ownable(msg.sender) {
        jipToken = IJIPToken(_initialJipToken);
        USDC_ADDRESS = _usdcAddress;
        USDT_ADDRESS = _usdtAddress;
    }

    modifier updateReward(address account) {
        rewards[account] = earned(account);
        lastUpdateTime[account] = block.timestamp;
        _;
    }

    // HELPER: Convert 18 decimal (ETH/USDC) values to 9 decimal (JIP) values
    function _convertTo9Decimals(uint256 amount) internal pure returns (uint256) {
        return amount / 1e9;
    }

    function stake(address token, uint256 amount) external payable updateReward(msg.sender) {
        require(
            token == ETH_ADDRESS || token == USDC_ADDRESS || token == USDT_ADDRESS,
            "Error: Token not supported!"
        );

        uint256 actualStakeAmount;

        if (token == ETH_ADDRESS) {
            require(msg.value > 0, "Must send ETH");
            actualStakeAmount = msg.value; 
        } else {
            require(msg.value == 0, "Don't send ETH");
            actualStakeAmount = amount;
            IERC20(token).safeTransferFrom(msg.sender, address(this), actualStakeAmount);
        }

        userTokenStakedBalance[msg.sender][token] += actualStakeAmount;
        userTotalStakedPower[msg.sender] += actualStakeAmount;
        totalGlobalStakedPower += actualStakeAmount;

        // FIX: Mint JIP with 9 decimals instead of 18
        jipToken.mint(msg.sender, _convertTo9Decimals(actualStakeAmount));

        emit Staked(msg.sender, token, actualStakeAmount);
    }

    function unstake(address token, uint256 amount) external updateReward(msg.sender) {
        require(userTokenStakedBalance[msg.sender][token] >= amount, "Insufficient balance");

        userTokenStakedBalance[msg.sender][token] -= amount;
        userTotalStakedPower[msg.sender] -= amount;
        totalGlobalStakedPower -= amount;

        // FIX: Burn JIP with 9 decimals instead of 18
        jipToken.burn(msg.sender, _convertTo9Decimals(amount));

        if (token == ETH_ADDRESS) {
            (bool success, ) = payable(msg.sender).call{value: amount}("");
            require(success, "Transfer failed");
        } else {
            IERC20(token).safeTransfer(msg.sender, amount);
        }

        emit Unstaked(msg.sender, token, amount);
    }

    function claimReward() external updateReward(msg.sender) {
        uint256 reward = rewards[msg.sender];
        require(reward > 0, "No rewards");
        rewards[msg.sender] = 0;
        jipToken.mint(msg.sender, reward);
        emit RewardClaimed(msg.sender, reward);
    }

    function earned(address account) public view returns (uint256) {
        uint256 timeStaked = block.timestamp - lastUpdateTime[account];
        // FIX: Adjusted math for 9 decimal reward token
        uint256 newReward = (userTotalStakedPower[account] * timeStaked * rewardRate) / 1e27; 
        return rewards[account] + newReward;
    }

    receive() external payable {}
}