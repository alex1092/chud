import { useReadContract, useWriteContract, useAccount, useChainId } from 'wagmi'
import { parseUnits } from 'viem'
import { ChudRouterABI, ERC20ABI } from '../lib/contracts'
import { getContractAddress } from '../lib/wagmi'
import { Token, isNativeEth, getWethAddress } from '../lib/tokens'
import { getDeadline } from '../lib/utils'

interface UseSwapParams {
  tokenIn: Token | null
  tokenOut: Token | null
  amountIn: string
  slippageBps: number // basis points (e.g., 50 = 0.5%)
}

export function useSwap({ tokenIn, tokenOut, amountIn, slippageBps }: UseSwapParams) {
  const { address } = useAccount()
  const chainId = useChainId()
  const { writeContractAsync, isPending: isSwapping } = useWriteContract()

  const routerAddress = getContractAddress(chainId, 'router')
  const wethAddress = getWethAddress(chainId)

  // Determine the actual path (replace native ETH with WETH)
  const getPath = (): [`0x${string}`, `0x${string}`] | null => {
    if (!tokenIn || !tokenOut) return null

    const addressIn = isNativeEth(tokenIn) ? wethAddress : tokenIn.address
    const addressOut = isNativeEth(tokenOut) ? wethAddress : tokenOut.address

    return [addressIn, addressOut]
  }

  const path = getPath()

  // Parse amount
  const parsedAmountIn = tokenIn && amountIn
    ? parseUnits(amountIn || '0', tokenIn.decimals)
    : 0n

  // Get quote from router
  const { data: amountsOut, isLoading: isLoadingQuote } = useReadContract({
    address: routerAddress,
    abi: ChudRouterABI,
    functionName: 'getAmountsOut',
    args: path && parsedAmountIn > 0n ? [parsedAmountIn, path] : undefined,
    query: {
      enabled: !!path && parsedAmountIn > 0n,
    },
  })

  const amountOut = amountsOut ? (amountsOut as bigint[])[1] : 0n

  // Calculate minimum amount out with slippage
  const amountOutMin = amountOut > 0n
    ? (amountOut * BigInt(10000 - slippageBps)) / 10000n
    : 0n

  // Check allowance for token swaps
  const { data: allowance } = useReadContract({
    address: tokenIn?.address,
    abi: ERC20ABI,
    functionName: 'allowance',
    args: address && routerAddress ? [address, routerAddress] : undefined,
    query: {
      enabled: !!tokenIn && !isNativeEth(tokenIn) && !!address,
    },
  })

  const needsApproval = tokenIn && !isNativeEth(tokenIn) && (allowance ?? 0n) < parsedAmountIn

  // Approve tokens
  const approve = async () => {
    if (!tokenIn || isNativeEth(tokenIn)) return

    await writeContractAsync({
      address: tokenIn.address,
      abi: ERC20ABI,
      functionName: 'approve',
      args: [routerAddress, parsedAmountIn],
    })
  }

  // Execute swap
  const swap = async () => {
    if (!tokenIn || !tokenOut || !address || !path) {
      throw new Error('Missing swap parameters')
    }

    const deadline = getDeadline(20) // 20 minutes

    // ETH -> Token
    if (isNativeEth(tokenIn)) {
      return writeContractAsync({
        address: routerAddress,
        abi: ChudRouterABI,
        functionName: 'swapExactETHForTokens',
        args: [amountOutMin, path, address, deadline],
        value: parsedAmountIn,
      })
    }

    // Token -> ETH
    if (isNativeEth(tokenOut)) {
      return writeContractAsync({
        address: routerAddress,
        abi: ChudRouterABI,
        functionName: 'swapExactTokensForETH',
        args: [parsedAmountIn, amountOutMin, path, address, deadline],
      })
    }

    // Token -> Token
    return writeContractAsync({
      address: routerAddress,
      abi: ChudRouterABI,
      functionName: 'swapExactTokensForTokens',
      args: [parsedAmountIn, amountOutMin, path, address, deadline],
    })
  }

  return {
    amountOut,
    amountOutMin,
    isLoadingQuote,
    isSwapping,
    needsApproval,
    approve,
    swap,
  }
}
