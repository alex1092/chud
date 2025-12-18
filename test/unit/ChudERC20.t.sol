// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {ChudERC20} from "../../src/core/ChudERC20.sol";

contract ChudERC20Harness is ChudERC20 {
    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function burn(address from, uint256 amount) external {
        _burn(from, amount);
    }
}

contract ChudERC20Test is Test {
    ChudERC20Harness token;

    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    function setUp() public {
        // Runs before each test
        token = new ChudERC20Harness();
    }

    function test_InitialState() public view {
        assertEq(token.name(), "Chud LP Token");
        assertEq(token.symbol(), "CHUD-LP");
        assertEq(token.decimals(), 18);
        assertEq(token.totalSupply(), 0);
    }

    function test_Mint() public {
        uint256 amount = 1000e18;

        token.mint(alice, amount);

        assertEq(token.balanceOf(alice), amount);
        assertEq(token.totalSupply(), amount);
    }

    function test_Burn() public {
        uint256 mintAmount = 1000e18;
        uint256 burnAmount = 400e18;

        token.mint(alice, mintAmount);
        token.burn(alice, burnAmount);

        assertEq(token.balanceOf(alice), mintAmount - burnAmount);
        assertEq(token.totalSupply(), mintAmount - burnAmount);
    }

    function test_Transfer() public {
        uint256 amount = 1000e18;
        uint256 transferAmount = 1000e18;

        token.mint(alice, amount);

        vm.prank(alice);
        token.transfer(bob, transferAmount);

        assertEq(token.balanceOf(alice), amount - transferAmount);
        assertEq(token.balanceOf(bob), transferAmount);
        assertEq(token.totalSupply(), amount);
    }

    function test_TransferFrom() public {
        uint256 amount = 1000e18;
        uint256 approveAmount = 500e18;
        uint256 transferAmount = 300e18;

        token.mint(alice, amount);

        // Step 1: Alice approves bob
        vm.prank(alice);
        token.approve(bob, approveAmount);

        // Step 2: Bob transfers from alice to himself
        vm.prank(bob);

        token.transferFrom(alice, bob, transferAmount);

        assertEq(token.balanceOf(alice), amount - transferAmount);
        assertEq(token.balanceOf(bob), transferAmount);
        assertEq(token.allowance(alice, bob), approveAmount - transferAmount);
    }

    function test_TransferInsufficientBalance() public {
        token.mint(alice, 100e18);

        vm.prank(alice);
        vm.expectRevert(); // Next call should revert
        token.transfer(bob, 200e18); // Trying to send more than balance
    }

    function test_TransferFromInsufficientAllowance() public {
        token.mint(alice, 1000e18);

        vm.prank(alice);
        token.approve(bob, 100e18);

        vm.prank(bob);
        vm.expectRevert();
        token.transferFrom(alice, bob, 200e18); // Trying to spend more than allowed
    }
}
