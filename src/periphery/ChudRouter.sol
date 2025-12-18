// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ChudLibrary} from "./ChudLibrary.sol";
import {ChudFactory} from "../core/ChudFactory.sol";
import {ChudPair} from "../core/ChudPair.sol";
import {IWETH} from "./interfaces/IWETH.sol";

interface IERC20 {
    function balanceOf(address owner) external view returns (uint256);
    function transfer(address to, uint256 value) external returns (bool);
    function transferFrom(address from, address to, uint256 value) external returns (bool);
    function approve(address spender, uint256 value) external returns (bool);
}

contract ChudRouter {
    address public immutable factory;
    address public immutable WETH;

    modifier ensure(uint256 deadline) {
        require(deadline >= block.timestamp, "ChudRouter: EXPIRED");
        _;
    }

    constructor(address _factory, address _WETH) {
        factory = _factory;
        WETH = _WETH;
    }

    receive() external payable {
        // Only accept ETH from WETH contract (during withdrawals)
        require(msg.sender == WETH, "ChudRouter: INVALID_SENDER");
    }

    // ============ INTERNAL HELPERS ============

    // Calculate optimal liquidity amounts given desired amounts and current reserves
    function _addLiquidity(
        address tokenA,
        address tokenB,
        uint256 amountADesired,
        uint256 amountBDesired,
        uint256 amountAMin,
        uint256 amountBMin
    ) internal returns (uint256 amountA, uint256 amountB) {
        // Create pair if it doesn't exist
        if (ChudFactory(factory).getPair(tokenA, tokenB) == address(0)) {
            ChudFactory(factory).createPair(tokenA, tokenB);
        }

        (uint256 reserveA, uint256 reserveB) = ChudLibrary.getReserves(factory, tokenA, tokenB);

        if (reserveA == 0 && reserveB == 0) {
            // First liquidity - use exact amounts
            (amountA, amountB) = (amountADesired, amountBDesired);
        } else {
            // Calculate optimal amounts to maintain ratio
            uint256 amountBOptimal = ChudLibrary.quote(amountADesired, reserveA, reserveB);
            if (amountBOptimal <= amountBDesired) {
                require(amountBOptimal >= amountBMin, "ChudRouter: INSUFFICIENT_B_AMOUNT");
                (amountA, amountB) = (amountADesired, amountBOptimal);
            } else {
                uint256 amountAOptimal = ChudLibrary.quote(amountBDesired, reserveB, reserveA);
                require(amountAOptimal <= amountADesired, "ChudRouter: EXCESSIVE_A_AMOUNT");
                require(amountAOptimal >= amountAMin, "ChudRouter: INSUFFICIENT_A_AMOUNT");
                (amountA, amountB) = (amountAOptimal, amountBDesired);
            }
        }
    }

    // Execute swaps along a path
    function _swap(
        uint256[] memory amounts,
        address[] memory path,
        address _to
    ) internal {
        for (uint256 i; i < path.length - 1; i++) {
            (address input, address output) = (path[i], path[i + 1]);
            (address token0, ) = ChudLibrary.sortTokens(input, output);
            uint256 amountOut = amounts[i + 1];

            // Determine which token is being output
            (uint256 amount0Out, uint256 amount1Out) = input == token0
                ? (uint256(0), amountOut)
                : (amountOut, uint256(0));

            // Determine recipient: next pair or final destination
            address to = i < path.length - 2
                ? ChudLibrary.pairFor(factory, output, path[i + 2])
                : _to;

            ChudPair(ChudLibrary.pairFor(factory, input, output)).swap(
                amount0Out,
                amount1Out,
                to
            );
        }
    }

    // ============ ADD LIQUIDITY ============

    function addLiquidity(
        address tokenA,
        address tokenB,
        uint256 amountADesired,
        uint256 amountBDesired,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    )
        external
        ensure(deadline)
        returns (uint256 amountA, uint256 amountB, uint256 liquidity)
    {
        (amountA, amountB) = _addLiquidity(
            tokenA,
            tokenB,
            amountADesired,
            amountBDesired,
            amountAMin,
            amountBMin
        );

        address pair = ChudLibrary.pairFor(factory, tokenA, tokenB);

        // Transfer tokens to pair
        IERC20(tokenA).transferFrom(msg.sender, pair, amountA);
        IERC20(tokenB).transferFrom(msg.sender, pair, amountB);

        // Mint LP tokens
        liquidity = ChudPair(pair).mint(to);
    }

    function addLiquidityETH(
        address token,
        uint256 amountTokenDesired,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline
    )
        external
        payable
        ensure(deadline)
        returns (uint256 amountToken, uint256 amountETH, uint256 liquidity)
    {
        (amountToken, amountETH) = _addLiquidity(
            token,
            WETH,
            amountTokenDesired,
            msg.value,
            amountTokenMin,
            amountETHMin
        );

        address pair = ChudLibrary.pairFor(factory, token, WETH);

        // Transfer token to pair
        IERC20(token).transferFrom(msg.sender, pair, amountToken);

        // Wrap ETH and send to pair
        IWETH(WETH).deposit{value: amountETH}();
        require(IWETH(WETH).transfer(pair, amountETH), "ChudRouter: WETH_TRANSFER_FAILED");

        // Mint LP tokens
        liquidity = ChudPair(pair).mint(to);

        // Refund excess ETH
        if (msg.value > amountETH) {
            payable(msg.sender).transfer(msg.value - amountETH);
        }
    }

    // ============ REMOVE LIQUIDITY ============

    function removeLiquidity(
        address tokenA,
        address tokenB,
        uint256 liquidity,
        uint256 amountAMin,
        uint256 amountBMin,
        address to,
        uint256 deadline
    ) public ensure(deadline) returns (uint256 amountA, uint256 amountB) {
        address pair = ChudLibrary.pairFor(factory, tokenA, tokenB);

        // Transfer LP tokens to pair
        IERC20(pair).transferFrom(msg.sender, pair, liquidity);

        // Burn and receive tokens
        (uint256 amount0, uint256 amount1) = ChudPair(pair).burn(to);

        // Sort to match return order
        (address token0, ) = ChudLibrary.sortTokens(tokenA, tokenB);
        (amountA, amountB) = tokenA == token0 ? (amount0, amount1) : (amount1, amount0);

        require(amountA >= amountAMin, "ChudRouter: INSUFFICIENT_A_AMOUNT");
        require(amountB >= amountBMin, "ChudRouter: INSUFFICIENT_B_AMOUNT");
    }

    function removeLiquidityETH(
        address token,
        uint256 liquidity,
        uint256 amountTokenMin,
        uint256 amountETHMin,
        address to,
        uint256 deadline
    ) public ensure(deadline) returns (uint256 amountToken, uint256 amountETH) {
        // Remove liquidity to this contract
        (amountToken, amountETH) = removeLiquidity(
            token,
            WETH,
            liquidity,
            amountTokenMin,
            amountETHMin,
            address(this),
            deadline
        );

        // Transfer token to user
        IERC20(token).transfer(to, amountToken);

        // Unwrap and send ETH to user
        IWETH(WETH).withdraw(amountETH);
        payable(to).transfer(amountETH);
    }

    // ============ SWAP (EXACT INPUT) ============

    function swapExactTokensForTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external ensure(deadline) returns (uint256[] memory amounts) {
        amounts = ChudLibrary.getAmountsOut(factory, amountIn, path);
        require(
            amounts[amounts.length - 1] >= amountOutMin,
            "ChudRouter: INSUFFICIENT_OUTPUT_AMOUNT"
        );

        // Transfer input tokens to first pair
        IERC20(path[0]).transferFrom(
            msg.sender,
            ChudLibrary.pairFor(factory, path[0], path[1]),
            amounts[0]
        );

        _swap(amounts, path, to);
    }

    function swapExactETHForTokens(
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable ensure(deadline) returns (uint256[] memory amounts) {
        require(path[0] == WETH, "ChudRouter: INVALID_PATH");

        amounts = ChudLibrary.getAmountsOut(factory, msg.value, path);
        require(
            amounts[amounts.length - 1] >= amountOutMin,
            "ChudRouter: INSUFFICIENT_OUTPUT_AMOUNT"
        );

        // Wrap ETH
        IWETH(WETH).deposit{value: amounts[0]}();

        // Transfer WETH to first pair
        require(
            IWETH(WETH).transfer(ChudLibrary.pairFor(factory, path[0], path[1]), amounts[0]),
            "ChudRouter: WETH_TRANSFER_FAILED"
        );

        _swap(amounts, path, to);
    }

    function swapExactTokensForETH(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external ensure(deadline) returns (uint256[] memory amounts) {
        require(path[path.length - 1] == WETH, "ChudRouter: INVALID_PATH");

        amounts = ChudLibrary.getAmountsOut(factory, amountIn, path);
        require(
            amounts[amounts.length - 1] >= amountOutMin,
            "ChudRouter: INSUFFICIENT_OUTPUT_AMOUNT"
        );

        // Transfer input tokens to first pair
        IERC20(path[0]).transferFrom(
            msg.sender,
            ChudLibrary.pairFor(factory, path[0], path[1]),
            amounts[0]
        );

        // Swap to this contract, then unwrap and send ETH
        _swap(amounts, path, address(this));
        IWETH(WETH).withdraw(amounts[amounts.length - 1]);
        payable(to).transfer(amounts[amounts.length - 1]);
    }

    // ============ SWAP (EXACT OUTPUT) ============

    function swapTokensForExactTokens(
        uint256 amountOut,
        uint256 amountInMax,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external ensure(deadline) returns (uint256[] memory amounts) {
        amounts = ChudLibrary.getAmountsIn(factory, amountOut, path);
        require(amounts[0] <= amountInMax, "ChudRouter: EXCESSIVE_INPUT_AMOUNT");

        // Transfer input tokens to first pair
        IERC20(path[0]).transferFrom(
            msg.sender,
            ChudLibrary.pairFor(factory, path[0], path[1]),
            amounts[0]
        );

        _swap(amounts, path, to);
    }

    function swapETHForExactTokens(
        uint256 amountOut,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable ensure(deadline) returns (uint256[] memory amounts) {
        require(path[0] == WETH, "ChudRouter: INVALID_PATH");

        amounts = ChudLibrary.getAmountsIn(factory, amountOut, path);
        require(amounts[0] <= msg.value, "ChudRouter: EXCESSIVE_INPUT_AMOUNT");

        // Wrap required ETH
        IWETH(WETH).deposit{value: amounts[0]}();

        // Transfer WETH to first pair
        require(
            IWETH(WETH).transfer(ChudLibrary.pairFor(factory, path[0], path[1]), amounts[0]),
            "ChudRouter: WETH_TRANSFER_FAILED"
        );

        _swap(amounts, path, to);

        // Refund excess ETH
        if (msg.value > amounts[0]) {
            payable(msg.sender).transfer(msg.value - amounts[0]);
        }
    }

    function swapTokensForExactETH(
        uint256 amountOut,
        uint256 amountInMax,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external ensure(deadline) returns (uint256[] memory amounts) {
        require(path[path.length - 1] == WETH, "ChudRouter: INVALID_PATH");

        amounts = ChudLibrary.getAmountsIn(factory, amountOut, path);
        require(amounts[0] <= amountInMax, "ChudRouter: EXCESSIVE_INPUT_AMOUNT");

        // Transfer input tokens to first pair
        IERC20(path[0]).transferFrom(
            msg.sender,
            ChudLibrary.pairFor(factory, path[0], path[1]),
            amounts[0]
        );

        // Swap to this contract, then unwrap and send ETH
        _swap(amounts, path, address(this));
        IWETH(WETH).withdraw(amounts[amounts.length - 1]);
        payable(to).transfer(amounts[amounts.length - 1]);
    }

    // ============ LIBRARY GETTERS ============

    function quote(
        uint256 amountA,
        uint256 reserveA,
        uint256 reserveB
    ) public pure returns (uint256 amountB) {
        return ChudLibrary.quote(amountA, reserveA, reserveB);
    }

    function getAmountOut(
        uint256 amountIn,
        uint256 reserveIn,
        uint256 reserveOut
    ) public pure returns (uint256 amountOut) {
        return ChudLibrary.getAmountOut(amountIn, reserveIn, reserveOut);
    }

    function getAmountIn(
        uint256 amountOut,
        uint256 reserveIn,
        uint256 reserveOut
    ) public pure returns (uint256 amountIn) {
        return ChudLibrary.getAmountIn(amountOut, reserveIn, reserveOut);
    }

    function getAmountsOut(
        uint256 amountIn,
        address[] memory path
    ) public view returns (uint256[] memory amounts) {
        return ChudLibrary.getAmountsOut(factory, amountIn, path);
    }

    function getAmountsIn(
        uint256 amountOut,
        address[] memory path
    ) public view returns (uint256[] memory amounts) {
        return ChudLibrary.getAmountsIn(factory, amountOut, path);
    }
}
