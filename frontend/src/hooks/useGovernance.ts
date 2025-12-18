import { useReadContract, useWriteContract, useAccount, useChainId } from 'wagmi'
import { ChudTokenABI, ChudGovernorABI } from '../lib/contracts'
import { getContractAddress } from '../lib/wagmi'

export function useVotingPower() {
  const { address } = useAccount()
  const chainId = useChainId()

  const chudTokenAddress = getContractAddress(chainId, 'chudToken')

  const { data: votingPower } = useReadContract({
    address: chudTokenAddress,
    abi: ChudTokenABI,
    functionName: 'getVotes',
    args: address ? [address] : undefined,
    query: {
      enabled: !!address,
    },
  })

  const { data: delegate } = useReadContract({
    address: chudTokenAddress,
    abi: ChudTokenABI,
    functionName: 'delegates',
    args: address ? [address] : undefined,
    query: {
      enabled: !!address,
    },
  })

  const { data: balance } = useReadContract({
    address: chudTokenAddress,
    abi: ChudTokenABI,
    functionName: 'balanceOf',
    args: address ? [address] : undefined,
    query: {
      enabled: !!address,
    },
  })

  return {
    votingPower: votingPower as bigint | undefined,
    delegate: delegate as `0x${string}` | undefined,
    balance: balance as bigint | undefined,
  }
}

export function useDelegate() {
  const chainId = useChainId()
  const { writeContractAsync, isPending } = useWriteContract()

  const chudTokenAddress = getContractAddress(chainId, 'chudToken')

  const delegateTo = async (delegatee: `0x${string}`) => {
    return writeContractAsync({
      address: chudTokenAddress,
      abi: ChudTokenABI,
      functionName: 'delegate',
      args: [delegatee],
    })
  }

  return {
    delegateTo,
    isPending,
  }
}

export function useProposalThreshold() {
  const chainId = useChainId()
  const governorAddress = getContractAddress(chainId, 'governor')

  const { data: threshold } = useReadContract({
    address: governorAddress,
    abi: ChudGovernorABI,
    functionName: 'proposalThreshold',
  })

  return threshold as bigint | undefined
}

export function useCastVote() {
  const chainId = useChainId()
  const { writeContractAsync, isPending } = useWriteContract()

  const governorAddress = getContractAddress(chainId, 'governor')

  const castVote = async (proposalId: bigint, support: number) => {
    // support: 0 = Against, 1 = For, 2 = Abstain
    return writeContractAsync({
      address: governorAddress,
      abi: ChudGovernorABI,
      functionName: 'castVote',
      args: [proposalId, support],
    })
  }

  return {
    castVote,
    isPending,
  }
}

export function useProposalState(proposalId: bigint | undefined) {
  const chainId = useChainId()
  const governorAddress = getContractAddress(chainId, 'governor')

  const { data: state } = useReadContract({
    address: governorAddress,
    abi: ChudGovernorABI,
    functionName: 'state',
    args: proposalId ? [proposalId] : undefined,
    query: {
      enabled: !!proposalId,
    },
  })

  // State enum: Pending, Active, Canceled, Defeated, Succeeded, Queued, Expired, Executed
  const stateLabels = ['Pending', 'Active', 'Canceled', 'Defeated', 'Succeeded', 'Queued', 'Expired', 'Executed']

  return {
    state: state as number | undefined,
    stateLabel: state !== undefined ? stateLabels[state as number] : undefined,
  }
}
