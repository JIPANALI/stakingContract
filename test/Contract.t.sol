// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {JIPToken} from "../src/JIPToken.sol";
import {Staking} from "../src/Staking.sol";

// --- MOCK TOKENS FOR TESTING ---
contract MockStablecoin is ERC20 {
    constructor(string memory name, string memory symbol) ERC20(name, symbol) {}
    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}

contract StakingTest is Test {
    MockStablecoin public mockUSDC;
    MockStablecoin public mockUSDT;
    MockStablecoin public scamToken; // An unauthorized token to test security
    
    JIPToken public jipToken;
    Staking public stakingContract;

    address public alice;
    address public constant ETH_ADDRESS = address(0);

    function setUp() public {
        alice = address(1);

        // Deploy Mock Tokens
        mockUSDC = new MockStablecoin("Mock USDC", "USDC");
        mockUSDT = new MockStablecoin("Mock USDT", "USDT");
        scamToken = new MockStablecoin("Scam Token", "SCAM"); // The hacker's fake token

        jipToken = new JIPToken();
        
        // Deploy Staking Contract and pass the allowed token addresses!
        stakingContract = new Staking(address(jipToken), address(mockUSDC), address(mockUSDT));

        // The Handshake
        jipToken.transferOwnership(address(stakingContract));

        // Fund Alice's Wallet
        mockUSDC.mint(alice, 1000 * 10**18);
        mockUSDT.mint(alice, 1000 * 10**18);
        scamToken.mint(alice, 1000 * 10**18);
        vm.deal(alice, 100 ether); // Give Alice Native ETH
    }

    function test_StakeUSDC() public {
        uint256 tokenToStake = 50 * 10**18;

        vm.startPrank(alice);
        mockUSDC.approve(address(stakingContract), tokenToStake);
        stakingContract.stake(address(mockUSDC), tokenToStake);
        vm.stopPrank();

        assertEq(mockUSDC.balanceOf(address(stakingContract)), tokenToStake, "Contract should hold USDC");
        assertEq(stakingContract.userTokenStakedBalance(alice, address(mockUSDC)), tokenToStake, "USDC balance tracked");
        assertEq(jipToken.balanceOf(alice), tokenToStake, "Alice should get JIP receipt");
    }

    function test_StakeUSDT() public {
        uint256 tokenToStake = 25 * 10**18;

        vm.startPrank(alice);
        mockUSDT.approve(address(stakingContract), tokenToStake);
        stakingContract.stake(address(mockUSDT), tokenToStake);
        vm.stopPrank();

        assertEq(mockUSDT.balanceOf(address(stakingContract)), tokenToStake, "Contract should hold USDT");
        assertEq(stakingContract.userTotalStakedPower(alice), tokenToStake, "Power should increase");
    }

    function test_StakeETH() public {
        uint256 ethToStake = 10 ether;

        vm.startPrank(alice);
        stakingContract.stake{value: ethToStake}(ETH_ADDRESS, 0);
        vm.stopPrank();

        assertEq(address(stakingContract).balance, ethToStake, "Contract should hold the ETH");
        assertEq(stakingContract.userTotalStakedPower(alice), ethToStake, "Alice power should increase");
    }

    // --- SECURITY TEST ---
    function test_RevertIf_StakingUnauthorizedToken() public {
        uint256 tokenToStake = 100 * 10**18;

        vm.startPrank(alice);
        scamToken.approve(address(stakingContract), tokenToStake);
        
        // We tell Foundry to expect the next transaction to FAIL with our specific error message
        vm.expectRevert("Error: Token not supported! Only ETH, USDC, or USDT allowed.");
        
        // Alice tries to stake the unauthorized SCAM token (This will fail and pass the test!)
        stakingContract.stake(address(scamToken), tokenToStake);
        vm.stopPrank();
    }
}