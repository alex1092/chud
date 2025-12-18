// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test, console} from "forge-std/Test.sol";
import {ChudFactory} from "../../src/core/ChudFactory.sol";
import {ChudPair} from "../../src/core/ChudPair.sol";
import {MockERC20} from "../mocks/MockERC20.sol";

contract ChudPairTest is Test {
    ChudFactory factory;
    ChudPair pair;
    MockERC20 tokenA;
    MockERC20 tokenB;
    MockERC20 token0; // Sorted: lower address
    MockERC20 token1; // Sorted: higher address

    address alice = makeAddr("alice");
    address bob = makeAddr("bob");

    uint256 constant INITIAL_LIQUIDITY = 10_000e18;
    uint256 constant MINIMUM_LIQUIDITY = 1000;

    function setUp() public {
        // Deploy factory and tokens
        factory = new ChudFactory();
        tokenA = new MockERC20("Token A", "TKNA");
        tokenB = new MockERC20("Token B", "TKNB");

        // Create pair through factory
        address pairAddress = factory.createPair(address(tokenA), address(tokenB));
        pair = ChudPair(pairAddress);

        // Sort tokens to match pair's token0/token1
        (token0, token1) = address(tokenA) < address(tokenB)
            ? (tokenA, tokenB)
            : (tokenB, tokenA);

        // Mint tokens to alice for testing
        token0.mint(alice, 100_000e18);
        token1.mint(alice, 100_000e18);
    }

    // ============ Factory Tests ============

    function test_CreatePair() public view {
        // Verify pair was created correctly
        assertEq(pair.factory(), address(factory));
        assertEq(pair.token0(), address(token0));
        assertEq(pair.token1(), address(token1));
        assertEq(factory.allPairsLength(), 1);
        assertEq(factory.getPair(address(token0), address(token1)), address(pair));
        assertEq(factory.getPair(address(token1), address(token0)), address(pair)); // Works both ways
    }

    function test_CreatePairRevertsIdenticalTokens() public {
        vm.expectRevert("Identical addresses");
        factory.createPair(address(tokenA), address(tokenA));
    }

    function test_CreatePairRevertsZeroAddress() public {
        vm.expectRevert("Zero address");
        factory.createPair(address(0), address(tokenA));

        vm.expectRevert("Zero address");
        factory.createPair(address(tokenA), address(0));
    }

    function test_CreatePairRevertsDuplicate() public {
        vm.expectRevert("Pair already exists");
        factory.createPair(address(tokenA), address(tokenB));

        // Also fails with reversed order
        vm.expectRevert("Pair already exists");
        factory.createPair(address(tokenB), address(tokenA));
    }

    // ============ Mint Tests ============

    function test_Mint() public {
        uint256 amount0 = 1_000e18;
        uint256 amount1 = 4_000e18;

        // Transfer tokens to pair (push-style)
        vm.startPrank(alice);
        token0.transfer(address(pair), amount0);
        token1.transfer(address(pair), amount1);

        // Mint LP tokens
        uint256 liquidity = pair.mint(alice);
        vm.stopPrank();

        // Expected: sqrt(1000e18 * 4000e18) - 1000 = 2000e18 - 1000
        uint256 expectedLiquidity = 2_000e18 - MINIMUM_LIQUIDITY;
        assertEq(liquidity, expectedLiquidity);
        assertEq(pair.balanceOf(alice), expectedLiquidity);

        // MINIMUM_LIQUIDITY burned to address(0)
        assertEq(pair.balanceOf(address(0)), MINIMUM_LIQUIDITY);
        assertEq(pair.totalSupply(), 2_000e18);

        // Reserves updated
        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        assertEq(reserve0, amount0);
        assertEq(reserve1, amount1);
    }

    function test_MintSubsequent() public {
        // First mint to establish the pool
        _addLiquidity(alice, 1_000e18, 1_000e18);

        uint256 aliceLpBefore = pair.balanceOf(alice);
        uint256 totalSupplyBefore = pair.totalSupply();

        // Second mint: add proportional liquidity
        uint256 addAmount0 = 500e18;
        uint256 addAmount1 = 500e18;

        vm.startPrank(alice);
        token0.transfer(address(pair), addAmount0);
        token1.transfer(address(pair), addAmount1);
        uint256 liquidity = pair.mint(alice);
        vm.stopPrank();

        // Expected: min((500 * totalSupply) / 1000, (500 * totalSupply) / 1000)
        // = 500 * totalSupply / 1000 = 0.5 * totalSupply
        uint256 expectedLiquidity = (addAmount0 * totalSupplyBefore) / 1_000e18;
        assertEq(liquidity, expectedLiquidity);
        assertEq(pair.balanceOf(alice), aliceLpBefore + expectedLiquidity);
    }

    function test_MintImbalanced() public {
        // First mint
        _addLiquidity(alice, 1_000e18, 1_000e18);
        uint256 totalSupplyBefore = pair.totalSupply();

        // Second mint with imbalanced amounts
        // This tests that LP tokens are based on the SMALLER ratio
        uint256 addAmount0 = 500e18;
        uint256 addAmount1 = 1_000e18; // Excess - won't get extra LP for this

        vm.startPrank(alice);
        token0.transfer(address(pair), addAmount0);
        token1.transfer(address(pair), addAmount1);
        uint256 liquidity = pair.mint(alice);
        vm.stopPrank();

        // LP tokens based on smaller ratio (500/1000 = 0.5)
        uint256 expectedLiquidity = (addAmount0 * totalSupplyBefore) / 1_000e18;
        assertEq(liquidity, expectedLiquidity);
    }

    // ============ Burn Tests ============

    function test_Burn() public {
        // Add liquidity first
        _addLiquidity(alice, 1_000e18, 1_000e18);

        uint256 aliceLp = pair.balanceOf(alice);
        uint256 aliceToken0Before = token0.balanceOf(alice);
        uint256 aliceToken1Before = token1.balanceOf(alice);

        // Transfer LP tokens to pair, then burn
        vm.startPrank(alice);
        pair.transfer(address(pair), aliceLp);
        (uint256 amount0, uint256 amount1) = pair.burn(alice);
        vm.stopPrank();

        // Alice should receive proportional share of reserves
        // She has (totalSupply - MINIMUM_LIQUIDITY) / totalSupply of the pool
        assertGt(amount0, 0);
        assertGt(amount1, 0);
        assertEq(token0.balanceOf(alice), aliceToken0Before + amount0);
        assertEq(token1.balanceOf(alice), aliceToken1Before + amount1);

        // LP tokens burned
        assertEq(pair.balanceOf(alice), 0);

        // Only MINIMUM_LIQUIDITY remains
        assertEq(pair.totalSupply(), MINIMUM_LIQUIDITY);
    }

    function test_BurnPartial() public {
        _addLiquidity(alice, 1_000e18, 1_000e18);

        uint256 aliceLp = pair.balanceOf(alice);
        uint256 burnAmount = aliceLp / 2; // Burn half

        vm.startPrank(alice);
        pair.transfer(address(pair), burnAmount);
        (uint256 amount0, uint256 amount1) = pair.burn(alice);
        vm.stopPrank();

        // Should receive roughly half the reserves (minus MINIMUM_LIQUIDITY effect)
        assertGt(amount0, 0);
        assertGt(amount1, 0);
        assertEq(pair.balanceOf(alice), aliceLp - burnAmount);
    }

    // ============ Swap Tests ============

    function test_Swap() public {
        // Set up pool with 10:10 ratio
        _addLiquidity(alice, 10_000e18, 10_000e18);

        uint256 swapAmountIn = 1_000e18;

        // Calculate expected output using constant product formula with 0.3% fee
        // amountIn * 997 / 1000 (after fee)
        // amountOut = (reserveOut * amountInWithFee) / (reserveIn + amountInWithFee)
        uint256 amountInWithFee = swapAmountIn * 997;
        uint256 expectedOut = (10_000e18 * amountInWithFee) / (10_000e18 * 1000 + amountInWithFee);

        // Bob swaps token0 for token1
        token0.mint(bob, swapAmountIn);

        vm.startPrank(bob);
        token0.transfer(address(pair), swapAmountIn);
        pair.swap(0, expectedOut, bob);
        vm.stopPrank();

        assertEq(token1.balanceOf(bob), expectedOut);
        assertEq(token0.balanceOf(bob), 0); // All spent
    }

    function test_SwapReverseDirection() public {
        _addLiquidity(alice, 10_000e18, 10_000e18);

        uint256 swapAmountIn = 1_000e18;
        uint256 amountInWithFee = swapAmountIn * 997;
        uint256 expectedOut = (10_000e18 * amountInWithFee) / (10_000e18 * 1000 + amountInWithFee);

        // Bob swaps token1 for token0 (reverse direction)
        token1.mint(bob, swapAmountIn);

        vm.startPrank(bob);
        token1.transfer(address(pair), swapAmountIn);
        pair.swap(expectedOut, 0, bob);
        vm.stopPrank();

        assertEq(token0.balanceOf(bob), expectedOut);
    }

    function test_SwapRevertsInsufficientLiquidity() public {
        _addLiquidity(alice, 1_000e18, 1_000e18);

        // Try to withdraw more than reserves
        token0.mint(bob, 100e18);

        vm.startPrank(bob);
        token0.transfer(address(pair), 100e18);

        vm.expectRevert("Insufficient liquidity");
        pair.swap(0, 2_000e18, bob); // More than reserve1
        vm.stopPrank();
    }

    function test_SwapRevertsInsufficientInput() public {
        _addLiquidity(alice, 1_000e18, 1_000e18);

        // Try to swap without sending any tokens
        vm.expectRevert("Insufficient input amount");
        pair.swap(0, 100e18, bob);
    }

    function test_SwapRevertsKViolation() public {
        _addLiquidity(alice, 10_000e18, 10_000e18);

        // Send tokens but request too much output (violates k)
        token0.mint(bob, 1_000e18);

        vm.startPrank(bob);
        token0.transfer(address(pair), 1_000e18);

        // Request more output than the formula allows
        vm.expectRevert(bytes("K"));
        pair.swap(0, 5_000e18, bob); // Way too much
        vm.stopPrank();
    }

    // ============ Fuzz Tests ============

    function testFuzz_Swap(uint256 reserve0Init, uint256 reserve1Init, uint256 swapAmount) public {
        // Bound inputs to reasonable ranges
        reserve0Init = bound(reserve0Init, 1_000e18, 1_000_000e18);
        reserve1Init = bound(reserve1Init, 1_000e18, 1_000_000e18);
        swapAmount = bound(swapAmount, 1e18, reserve0Init / 10); // Max 10% of reserve

        // Setup pool
        token0.mint(alice, reserve0Init);
        token1.mint(alice, reserve1Init);

        vm.startPrank(alice);
        token0.transfer(address(pair), reserve0Init);
        token1.transfer(address(pair), reserve1Init);
        pair.mint(alice);
        vm.stopPrank();

        // Calculate valid output amount
        uint256 amountInWithFee = swapAmount * 997;
        uint256 amountOut = (reserve1Init * amountInWithFee) / (reserve0Init * 1000 + amountInWithFee);

        // Perform swap
        token0.mint(bob, swapAmount);

        vm.startPrank(bob);
        token0.transfer(address(pair), swapAmount);
        pair.swap(0, amountOut, bob);
        vm.stopPrank();

        // Verify bob received tokens
        assertEq(token1.balanceOf(bob), amountOut);

        // Verify k increased (due to fees)
        (uint112 newReserve0, uint112 newReserve1,) = pair.getReserves();
        uint256 newK = uint256(newReserve0) * uint256(newReserve1);
        uint256 oldK = reserve0Init * reserve1Init;
        assertGe(newK, oldK, "K should never decrease");
    }

    function testFuzz_MintBurn(uint256 amount0, uint256 amount1) public {
        // Bound to reasonable ranges - must be large enough that MINIMUM_LIQUIDITY (1000) is negligible
        amount0 = bound(amount0, 1e18, 1_000_000e18);
        amount1 = bound(amount1, 1e18, 1_000_000e18);

        // Mint
        token0.mint(alice, amount0);
        token1.mint(alice, amount1);

        vm.startPrank(alice);
        token0.transfer(address(pair), amount0);
        token1.transfer(address(pair), amount1);
        uint256 liquidity = pair.mint(alice);

        // Burn all LP tokens
        pair.transfer(address(pair), liquidity);
        (uint256 returned0, uint256 returned1) = pair.burn(alice);
        vm.stopPrank();

        // Due to MINIMUM_LIQUIDITY, we don't get everything back
        assertLe(returned0, amount0);
        assertLe(returned1, amount1);

        // But we should get almost everything (minus dust from MINIMUM_LIQUIDITY)
        // With 1e18 minimum, MINIMUM_LIQUIDITY (1000 wei) is < 0.0001%, so 99% is safe
        assertGt(returned0, amount0 * 99 / 100);
        assertGt(returned1, amount1 * 99 / 100);
    }

    // ============ Helper Functions ============

    function _addLiquidity(address user, uint256 amount0, uint256 amount1) internal returns (uint256) {
        vm.startPrank(user);
        token0.transfer(address(pair), amount0);
        token1.transfer(address(pair), amount1);
        uint256 liquidity = pair.mint(user);
        vm.stopPrank();
        return liquidity;
    }
}

// ============ Invariant Tests ============

contract ChudPairInvariantTest is Test {
    ChudFactory factory;
    ChudPair pair;
    MockERC20 token0;
    MockERC20 token1;
    PairHandler handler;

    function setUp() public {
        factory = new ChudFactory();
        MockERC20 tokenA = new MockERC20("Token A", "TKNA");
        MockERC20 tokenB = new MockERC20("Token B", "TKNB");

        address pairAddress = factory.createPair(address(tokenA), address(tokenB));
        pair = ChudPair(pairAddress);

        (token0, token1) = address(tokenA) < address(tokenB)
            ? (tokenA, tokenB)
            : (tokenB, tokenA);

        // Deploy handler with initial liquidity
        handler = new PairHandler(pair, token0, token1);

        // Target only the handler for invariant testing
        targetContract(address(handler));
    }

    function invariant_kNeverDecreases() public view {
        uint256 currentK = handler.currentK();
        uint256 initialK = handler.initialK();

        // K should never decrease (fees should only increase it)
        assertGe(currentK, initialK, "K decreased!");
    }

    function invariant_reservesMatchBalances() public view {
        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();

        // Reserves should match actual token balances
        assertEq(reserve0, token0.balanceOf(address(pair)));
        assertEq(reserve1, token1.balanceOf(address(pair)));
    }
}

contract PairHandler is Test {
    ChudPair pair;
    MockERC20 token0;
    MockERC20 token1;

    uint256 public initialK;
    address user = makeAddr("handler_user");

    constructor(ChudPair _pair, MockERC20 _token0, MockERC20 _token1) {
        pair = _pair;
        token0 = _token0;
        token1 = _token1;

        // Add initial liquidity
        uint256 amount0 = 10_000e18;
        uint256 amount1 = 10_000e18;

        token0.mint(address(this), amount0);
        token1.mint(address(this), amount1);
        token0.transfer(address(pair), amount0);
        token1.transfer(address(pair), amount1);
        pair.mint(address(this));

        initialK = amount0 * amount1;
    }

    function swap(uint256 amountIn, bool zeroForOne) external {
        amountIn = bound(amountIn, 1e15, 100e18);

        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();

        if (zeroForOne) {
            uint256 amountInWithFee = amountIn * 997;
            uint256 amountOut = (uint256(reserve1) * amountInWithFee) / (uint256(reserve0) * 1000 + amountInWithFee);

            if (amountOut > 0 && amountOut < reserve1) {
                token0.mint(user, amountIn);
                vm.prank(user);
                token0.transfer(address(pair), amountIn);
                pair.swap(0, amountOut, user);
            }
        } else {
            uint256 amountInWithFee = amountIn * 997;
            uint256 amountOut = (uint256(reserve0) * amountInWithFee) / (uint256(reserve1) * 1000 + amountInWithFee);

            if (amountOut > 0 && amountOut < reserve0) {
                token1.mint(user, amountIn);
                vm.prank(user);
                token1.transfer(address(pair), amountIn);
                pair.swap(amountOut, 0, user);
            }
        }
    }

    function currentK() external view returns (uint256) {
        (uint112 reserve0, uint112 reserve1,) = pair.getReserves();
        return uint256(reserve0) * uint256(reserve1);
    }
}
