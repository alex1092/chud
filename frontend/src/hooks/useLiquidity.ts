import { useReadContract, useWriteContract, useAccount, useChainId } from 'wagmi'
import { parseUnits } from 'viem'
import { ChudRouterABI, ChudFactoryABI, ChudPairABI, ERC20ABI } from '../lib/contracts'
import { getContractAddress } from '../lib/wagmi'
import { Token, isNativeEth, getWethAddress } from '../lib/tokens'
import { getDeadline } from '../lib/utils'

interface UseAddLiquidityParams {
  tokenA: Token | null
  tokenB: Token | null
  amountA: string
  amountB: string
  slippageBps: number
}

export function useAddLiquidity({ tokenA, tokenB, amountA, amountB, slippageBps }: UseAddLiquidityParams) {
  const { address } = useAccount()
  const chainId = useChainId()
  const { writeContractAsync, isPending } = useWriteContract()

  const routerAddress = getContractAddress(chainId, 'router')
  const factoryAddress = getContractAddress(chainId, 'factory')
  const wethAddress = getWethAddress(chainId)

  const addressA = tokenA ? (isNativeEth(tokenA) ? wethAddress : tokenA.address) : undefined
  const addressB = tokenB ? (isNativeEth(tokenB) ? wethAddress : tokenB.address) : undefined

  const parsedAmountA = tokenA && amountA ? parseUnits(amountA, tokenA.decimals) : 0n
  const parsedAmountB = tokenB && amountB ? parseUnits(amountB, tokenB.decimals) : 0n

  // Check if pair exists
  const { data: pairAddress } = useReadContract({
    address: factoryAddress,
    abi: ChudFactoryABI,
    functionName: 'getPair',
    args: addressA && addressB ? [addressA, addressB] : undefined,
    query: {
      enabled: !!addressA && !!addressB,
    },
  })

  const pairExists = pairAddress && pairAddress !== '0x0000000000000000000000000000000000000000'

  // Get pair reserves
  const { data: reserves } = useReadContract({
    address: pairAddress as `0x${string}`,
    abi: ChudPairABI,
    functionName: 'getReserves',
    query: {
      enabled: !!pairExists,
    },
  })

  // Check allowances
  const { data: allowanceA } = useReadContract({
    address: tokenA?.address,
    abi: ERC20ABI,
    functionName: 'allowance',
    args: address && routerAddress ? [address, routerAddress] : undefined,
    query: {
      enabled: !!tokenA && !isNativeEth(tokenA) && !!address,
    },
  })

  const { data: allowanceB } = useReadContract({
    address: tokenB?.address,
    abi: ERC20ABI,
    functionName: 'allowance',
    args: address && routerAddress ? [address, routerAddress] : undefined,
    query: {
      enabled: !!tokenB && !isNativeEth(tokenB) && !!address,
    },
  })

  const needsApprovalA = tokenA && !isNativeEth(tokenA) && (allowanceA ?? 0n) < parsedAmountA
  const needsApprovalB = tokenB && !isNativeEth(tokenB) && (allowanceB ?? 0n) < parsedAmountB

  const approveA = async () => {
    if (!tokenA || isNativeEth(tokenA)) return
    await writeContractAsync({
      address: tokenA.address,
      abi: ERC20ABI,
      functionName: 'approve',
      args: [routerAddress, parsedAmountA],
    })
  }

  const approveB = async () => {
    if (!tokenB || isNativeEth(tokenB)) return
    await writeContractAsync({
      address: tokenB.address,
      abi: ERC20ABI,
      functionName: 'approve',
      args: [routerAddress, parsedAmountB],
    })
  }

  const addLiquidity = async () => {
    if (!tokenA || !tokenB || !address) {
      throw new Error('Missing parameters')
    }

    const deadline = getDeadline(20)
    const amountAMin = (parsedAmountA * BigInt(10000 - slippageBps)) / 10000n
    const amountBMin = (parsedAmountB * BigInt(10000 - slippageBps)) / 10000n

    // ETH + Token
    if (isNativeEth(tokenA)) {
      return writeContractAsync({
        address: routerAddress,
        abi: ChudRouterABI,
        functionName: 'addLiquidityETH',
        args: [tokenB.address, parsedAmountB, amountBMin, amountAMin, address, deadline],
        value: parsedAmountA,
      })
    }

    if (isNativeEth(tokenB)) {
      return writeContractAsync({
        address: routerAddress,
        abi: ChudRouterABI,
        functionName: 'addLiquidityETH',
        args: [tokenA.address, parsedAmountA, amountAMin, amountBMin, address, deadline],
        value: parsedAmountB,
      })
    }

    // Token + Token
    return writeContractAsync({
      address: routerAddress,
      abi: ChudRouterABI,
      functionName: 'addLiquidity',
      args: [tokenA.address, tokenB.address, parsedAmountA, parsedAmountB, amountAMin, amountBMin, address, deadline],
    })
  }

  return {
    pairExists,
    reserves: reserves as [bigint, bigint, number] | undefined,
    isPending,
    needsApprovalA,
    needsApprovalB,
    approveA,
    approveB,
    addLiquidity,
  }
}

// Hook for user's LP positions
export function useUserPositions() {
  const { address } = useAccount()
  const chainId = useChainId()

  const factoryAddress = getContractAddress(chainId, 'factory')

  const { data: pairsCount } = useReadContract({
    address: factoryAddress,
    abi: ChudFactoryABI,
    functionName: 'allPairsLength',
    query: {
      enabled: !!factoryAddress,
    },
  })

  // In a real implementation, you'd fetch all pairs and check balances
  // For now, this is a placeholder
  return {
    pairsCount: pairsCount as bigint | undefined,
    positions: [], // Would need to iterate through pairs and check LP balances
  }
}
