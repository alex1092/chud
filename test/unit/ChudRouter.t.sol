// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {ChudFactory} from "../../src/core/ChudFactory.sol";
import {ChudPair} from "../../src/core/ChudPair.sol";
import {ChudRouter} from "../../src/periphery/ChudRouter.sol";
import {ChudLibrary} from "../../src/periphery/ChudLibrary.sol";
import {WETH9} from "../../src/periphery/WETH9.sol";
import {MockERC20} from "../mocks/MockERC20.sol";

contract ChudRouterTest is Test {
    ChudFactory factory;
    ChudRouter router;
    WETH9 weth;

    MockERC20 tokenA;
    MockERC20 tokenB;
    MockERC20 tokenC;

    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    uint256 constant INITIAL_BALANCE = 100_000e18;

    function setUp() public {
        // Deploy core contracts
        factory = new ChudFactory();
        weth = new WETH9();
        router = new ChudRouter(address(factory), address(weth));

        // Deploy test tokens
        tokenA = new MockERC20("Token A", "TKNA");
        tokenB = new MockERC20("Token B", "TKNB");
        tokenC = new MockERC20("Token C", "TKNC");

        // Fund alice
        tokenA.mint(alice, INITIAL_BALANCE);
        tokenB.mint(alice, INITIAL_BALANCE);
        tokenC.mint(alice, INITIAL_BALANCE);
        vm.deal(alice, 100 ether);

        // Fund bob
        tokenA.mint(bob, INITIAL_BALANCE);
        tokenB.mint(bob, INITIAL_BALANCE);
        vm.deal(bob, 100 ether);

        // Approve router for alice
        vm.startPrank(alice);
        tokenA.approve(address(router), type(uint256).max);
        tokenB.approve(address(router), type(uint256).max);
        tokenC.approve(address(router), type(uint256).max);
        vm.stopPrank();

        // Approve router for bob
        vm.startPrank(bob);
        tokenA.approve(address(router), type(uint256).max);
        tokenB.approve(address(router), type(uint256).max);
        vm.stopPrank();
    }

    // ============ ADD LIQUIDITY TESTS ============

    function test_AddLiquidity() public {
        uint256 amountA = 10_000e18;
        uint256 amountB = 10_000e18;

        vm.prank(alice);
        (uint256 actualA, uint256 actualB, uint256 liquidity) = router.addLiquidity(
            address(tokenA),
            address(tokenB),
            amountA,
            amountB,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        assertEq(actualA, amountA);
        assertEq(actualB, amountB);
        assertGt(liquidity, 0);

        // Verify pair was created
        address pair = factory.getPair(address(tokenA), address(tokenB));
        assertFalse(pair == address(0));

        // Verify LP tokens received
        assertEq(ChudPair(pair).balanceOf(alice), liquidity);
    }

    function test_AddLiquidityCreatesNewPair() public {
        // Pair shouldn't exist yet
        assertEq(factory.getPair(address(tokenA), address(tokenB)), address(0));

        vm.prank(alice);
        router.addLiquidity(
            address(tokenA),
            address(tokenB),
            1000e18,
            1000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        // Pair should now exist
        assertFalse(factory.getPair(address(tokenA), address(tokenB)) == address(0));
    }

    function test_AddLiquiditySubsequent() public {
        // First add
        vm.prank(alice);
        router.addLiquidity(
            address(tokenA),
            address(tokenB),
            10_000e18,
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        // Second add - should maintain ratio
        vm.prank(bob);
        (uint256 actualA, uint256 actualB, ) = router.addLiquidity(
            address(tokenA),
            address(tokenB),
            5_000e18,
            5_000e18,
            0,
            0,
            bob,
            block.timestamp + 1
        );

        // Should use exact amounts since ratio is 1:1
        assertEq(actualA, 5_000e18);
        assertEq(actualB, 5_000e18);
    }

    function test_AddLiquidityETH() public {
        uint256 tokenAmount = 10_000e18;
        uint256 ethAmount = 10 ether;

        vm.prank(alice);
        (uint256 actualToken, uint256 actualETH, uint256 liquidity) = router.addLiquidityETH{
            value: ethAmount
        }(
            address(tokenA),
            tokenAmount,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        assertEq(actualToken, tokenAmount);
        assertEq(actualETH, ethAmount);
        assertGt(liquidity, 0);

        // Verify WETH pair was created
        address pair = factory.getPair(address(tokenA), address(weth));
        assertFalse(pair == address(0));
    }

    function test_AddLiquidityETHRefundsExcess() public {
        // First add to establish ratio
        vm.prank(alice);
        router.addLiquidityETH{value: 10 ether}(
            address(tokenA),
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        // Second add with excess ETH
        uint256 bobEthBefore = bob.balance;

        vm.prank(bob);
        router.addLiquidityETH{value: 10 ether}(
            address(tokenA),
            5_000e18, // Only half the tokens
            0,
            0,
            bob,
            block.timestamp + 1
        );

        // Bob should get roughly 5 ETH refunded
        assertGt(bob.balance, bobEthBefore - 6 ether);
    }

    // ============ REMOVE LIQUIDITY TESTS ============

    function test_RemoveLiquidity() public {
        // Add liquidity first
        vm.startPrank(alice);
        (, , uint256 liquidity) = router.addLiquidity(
            address(tokenA),
            address(tokenB),
            10_000e18,
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        address pair = factory.getPair(address(tokenA), address(tokenB));
        ChudPair(pair).approve(address(router), liquidity);

        uint256 balanceABefore = tokenA.balanceOf(alice);
        uint256 balanceBBefore = tokenB.balanceOf(alice);

        (uint256 amountA, uint256 amountB) = router.removeLiquidity(
            address(tokenA),
            address(tokenB),
            liquidity,
            0,
            0,
            alice,
            block.timestamp + 1
        );
        vm.stopPrank();

        assertGt(amountA, 0);
        assertGt(amountB, 0);
        assertEq(tokenA.balanceOf(alice), balanceABefore + amountA);
        assertEq(tokenB.balanceOf(alice), balanceBBefore + amountB);
    }

    function test_RemoveLiquidityETH() public {
        // Add liquidity first
        vm.startPrank(alice);
        (, , uint256 liquidity) = router.addLiquidityETH{value: 10 ether}(
            address(tokenA),
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        address pair = factory.getPair(address(tokenA), address(weth));
        ChudPair(pair).approve(address(router), liquidity);

        uint256 ethBefore = alice.balance;
        uint256 tokenBefore = tokenA.balanceOf(alice);

        (uint256 amountToken, uint256 amountETH) = router.removeLiquidityETH(
            address(tokenA),
            liquidity,
            0,
            0,
            alice,
            block.timestamp + 1
        );
        vm.stopPrank();

        assertGt(amountToken, 0);
        assertGt(amountETH, 0);
        assertEq(alice.balance, ethBefore + amountETH);
        assertEq(tokenA.balanceOf(alice), tokenBefore + amountToken);
    }

    // ============ SWAP TESTS (EXACT INPUT) ============

    function test_SwapExactTokensForTokens() public {
        // Setup: add liquidity
        vm.prank(alice);
        router.addLiquidity(
            address(tokenA),
            address(tokenB),
            10_000e18,
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        // Swap
        uint256 amountIn = 1_000e18;
        address[] memory path = new address[](2);
        path[0] = address(tokenA);
        path[1] = address(tokenB);

        uint256[] memory expectedAmounts = router.getAmountsOut(amountIn, path);
        uint256 bobTokenBBefore = tokenB.balanceOf(bob);

        vm.prank(bob);
        uint256[] memory amounts = router.swapExactTokensForTokens(
            amountIn,
            0,
            path,
            bob,
            block.timestamp + 1
        );

        assertEq(amounts[0], amountIn);
        assertEq(amounts[1], expectedAmounts[1]);
        assertEq(tokenB.balanceOf(bob), bobTokenBBefore + amounts[1]);
    }

    function test_SwapExactTokensForTokensMultiHop() public {
        // Setup: create A-B and B-C pools
        vm.startPrank(alice);
        router.addLiquidity(
            address(tokenA),
            address(tokenB),
            10_000e18,
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );
        router.addLiquidity(
            address(tokenB),
            address(tokenC),
            10_000e18,
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );
        vm.stopPrank();

        // Multi-hop swap: A -> B -> C
        uint256 amountIn = 1_000e18;
        address[] memory path = new address[](3);
        path[0] = address(tokenA);
        path[1] = address(tokenB);
        path[2] = address(tokenC);

        uint256 bobTokenCBefore = tokenC.balanceOf(bob);

        vm.prank(bob);
        uint256[] memory amounts = router.swapExactTokensForTokens(
            amountIn,
            0,
            path,
            bob,
            block.timestamp + 1
        );

        assertEq(amounts.length, 3);
        assertEq(amounts[0], amountIn);
        assertGt(amounts[2], 0);
        assertEq(tokenC.balanceOf(bob), bobTokenCBefore + amounts[2]);
    }

    function test_SwapExactETHForTokens() public {
        // Setup: add liquidity
        vm.prank(alice);
        router.addLiquidityETH{value: 10 ether}(
            address(tokenA),
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        // Swap ETH for tokens
        address[] memory path = new address[](2);
        path[0] = address(weth);
        path[1] = address(tokenA);

        uint256 bobTokenABefore = tokenA.balanceOf(bob);

        vm.prank(bob);
        uint256[] memory amounts = router.swapExactETHForTokens{value: 1 ether}(
            0,
            path,
            bob,
            block.timestamp + 1
        );

        assertEq(amounts[0], 1 ether);
        assertGt(amounts[1], 0);
        assertEq(tokenA.balanceOf(bob), bobTokenABefore + amounts[1]);
    }

    function test_SwapExactTokensForETH() public {
        // Setup: add liquidity
        vm.prank(alice);
        router.addLiquidityETH{value: 10 ether}(
            address(tokenA),
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        // Swap tokens for ETH
        address[] memory path = new address[](2);
        path[0] = address(tokenA);
        path[1] = address(weth);

        uint256 bobEthBefore = bob.balance;

        vm.prank(bob);
        uint256[] memory amounts = router.swapExactTokensForETH(
            1_000e18,
            0,
            path,
            bob,
            block.timestamp + 1
        );

        assertEq(amounts[0], 1_000e18);
        assertGt(amounts[1], 0);
        assertEq(bob.balance, bobEthBefore + amounts[1]);
    }

    // ============ SWAP TESTS (EXACT OUTPUT) ============

    function test_SwapTokensForExactTokens() public {
        // Setup: add liquidity
        vm.prank(alice);
        router.addLiquidity(
            address(tokenA),
            address(tokenB),
            10_000e18,
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        // Swap for exact output
        uint256 amountOut = 500e18;
        address[] memory path = new address[](2);
        path[0] = address(tokenA);
        path[1] = address(tokenB);

        uint256 bobTokenBBefore = tokenB.balanceOf(bob);
        uint256 bobTokenABefore = tokenA.balanceOf(bob);

        vm.prank(bob);
        uint256[] memory amounts = router.swapTokensForExactTokens(
            amountOut,
            type(uint256).max,
            path,
            bob,
            block.timestamp + 1
        );

        assertEq(amounts[amounts.length - 1], amountOut);
        assertEq(tokenB.balanceOf(bob), bobTokenBBefore + amountOut);
        assertEq(tokenA.balanceOf(bob), bobTokenABefore - amounts[0]);
    }

    function test_SwapETHForExactTokens() public {
        // Setup: add liquidity
        vm.prank(alice);
        router.addLiquidityETH{value: 10 ether}(
            address(tokenA),
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        address[] memory path = new address[](2);
        path[0] = address(weth);
        path[1] = address(tokenA);

        uint256 amountOut = 500e18;
        uint256 bobEthBefore = bob.balance;
        uint256 bobTokenABefore = tokenA.balanceOf(bob);

        vm.prank(bob);
        uint256[] memory amounts = router.swapETHForExactTokens{value: 5 ether}(
            amountOut,
            path,
            bob,
            block.timestamp + 1
        );

        assertEq(amounts[amounts.length - 1], amountOut);
        assertEq(tokenA.balanceOf(bob), bobTokenABefore + amountOut);
        // Should have refunded excess ETH
        assertGt(bob.balance, bobEthBefore - 5 ether);
    }

    function test_SwapTokensForExactETH() public {
        // Setup: add liquidity
        vm.prank(alice);
        router.addLiquidityETH{value: 10 ether}(
            address(tokenA),
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        address[] memory path = new address[](2);
        path[0] = address(tokenA);
        path[1] = address(weth);

        uint256 amountOut = 0.5 ether;
        uint256 bobEthBefore = bob.balance;

        vm.prank(bob);
        uint256[] memory amounts = router.swapTokensForExactETH(
            amountOut,
            type(uint256).max,
            path,
            bob,
            block.timestamp + 1
        );

        assertEq(amounts[amounts.length - 1], amountOut);
        assertEq(bob.balance, bobEthBefore + amountOut);
    }

    // ============ REVERT TESTS ============

    function test_RevertSwapExpired() public {
        // Setup
        vm.prank(alice);
        router.addLiquidity(
            address(tokenA),
            address(tokenB),
            10_000e18,
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        address[] memory path = new address[](2);
        path[0] = address(tokenA);
        path[1] = address(tokenB);

        // Warp past deadline
        vm.warp(block.timestamp + 100);

        vm.prank(bob);
        vm.expectRevert("ChudRouter: EXPIRED");
        router.swapExactTokensForTokens(
            1_000e18,
            0,
            path,
            bob,
            block.timestamp - 1 // Expired deadline
        );
    }

    function test_RevertSwapInsufficientOutput() public {
        // Setup
        vm.prank(alice);
        router.addLiquidity(
            address(tokenA),
            address(tokenB),
            10_000e18,
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        address[] memory path = new address[](2);
        path[0] = address(tokenA);
        path[1] = address(tokenB);

        // Request more output than possible
        vm.prank(bob);
        vm.expectRevert("ChudRouter: INSUFFICIENT_OUTPUT_AMOUNT");
        router.swapExactTokensForTokens(
            100e18,
            1_000e18, // Requesting more than swap will produce
            path,
            bob,
            block.timestamp + 1
        );
    }

    function test_RevertSwapExcessiveInput() public {
        // Setup
        vm.prank(alice);
        router.addLiquidity(
            address(tokenA),
            address(tokenB),
            10_000e18,
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        address[] memory path = new address[](2);
        path[0] = address(tokenA);
        path[1] = address(tokenB);

        // Set max input too low
        vm.prank(bob);
        vm.expectRevert("ChudRouter: EXCESSIVE_INPUT_AMOUNT");
        router.swapTokensForExactTokens(
            1_000e18,
            10e18, // Max input too low
            path,
            bob,
            block.timestamp + 1
        );
    }

    function test_RevertSwapETHInvalidPath() public {
        address[] memory path = new address[](2);
        path[0] = address(tokenA); // Should be WETH
        path[1] = address(tokenB);

        vm.prank(bob);
        vm.expectRevert("ChudRouter: INVALID_PATH");
        router.swapExactETHForTokens{value: 1 ether}(0, path, bob, block.timestamp + 1);
    }

    // ============ LIBRARY TESTS ============

    function test_GetAmountOut() public pure {
        // 1000 in, 10000/10000 reserves, 0.3% fee
        // Expected: (1000 * 997 * 10000) / (10000 * 1000 + 1000 * 997)
        // = 9970000000 / 10997000 = ~906.61
        uint256 amountOut = ChudLibrary.getAmountOut(1000e18, 10_000e18, 10_000e18);
        assertGt(amountOut, 900e18);
        assertLt(amountOut, 910e18);
    }

    function test_GetAmountIn() public pure {
        // Want 900 out, 10000/10000 reserves
        uint256 amountIn = ChudLibrary.getAmountIn(900e18, 10_000e18, 10_000e18);
        // Should be slightly more than 900 due to fees
        assertGt(amountIn, 900e18);
        assertLt(amountIn, 1000e18);
    }

    function testFuzz_SwapRoundTrip(uint256 amountIn) public {
        amountIn = bound(amountIn, 1e18, 1000e18);

        // Setup pool
        vm.prank(alice);
        router.addLiquidity(
            address(tokenA),
            address(tokenB),
            10_000e18,
            10_000e18,
            0,
            0,
            alice,
            block.timestamp + 1
        );

        address[] memory path = new address[](2);
        path[0] = address(tokenA);
        path[1] = address(tokenB);

        // Get expected output
        uint256[] memory amounts = router.getAmountsOut(amountIn, path);

        // Verify we can actually swap for this amount
        uint256 bobBBefore = tokenB.balanceOf(bob);

        vm.prank(bob);
        router.swapExactTokensForTokens(
            amountIn,
            amounts[1], // Exact expected output
            path,
            bob,
            block.timestamp + 1
        );

        assertEq(tokenB.balanceOf(bob), bobBBefore + amounts[1]);
    }
}
