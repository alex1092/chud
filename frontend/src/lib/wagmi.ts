import { http, createConfig } from 'wagmi'
import { base, baseSepolia } from 'wagmi/chains'
import { getDefaultConfig } from '@rainbow-me/rainbowkit'

// Contract addresses - these should be updated after deployment
export const CONTRACT_ADDRESSES = {
  [base.id]: {
    router: '0x0000000000000000000000000000000000000000' as `0x${string}`,
    factory: '0x0000000000000000000000000000000000000000' as `0x${string}`,
    chudToken: '0x0000000000000000000000000000000000000000' as `0x${string}`,
    governor: '0x0000000000000000000000000000000000000000' as `0x${string}`,
    timelock: '0x0000000000000000000000000000000000000000' as `0x${string}`,
    weth: '0x4200000000000000000000000000000000000006' as `0x${string}`, // Base WETH
  },
  [baseSepolia.id]: {
    router: '0x0000000000000000000000000000000000000000' as `0x${string}`,
    factory: '0x0000000000000000000000000000000000000000' as `0x${string}`,
    chudToken: '0x0000000000000000000000000000000000000000' as `0x${string}`,
    governor: '0x0000000000000000000000000000000000000000' as `0x${string}`,
    timelock: '0x0000000000000000000000000000000000000000' as `0x${string}`,
    weth: '0x4200000000000000000000000000000000000006' as `0x${string}`,
  },
} as const

// WalletConnect project ID - get yours at https://cloud.walletconnect.com
const WALLETCONNECT_PROJECT_ID = import.meta.env.VITE_WALLETCONNECT_PROJECT_ID || 'YOUR_PROJECT_ID'

export const config = getDefaultConfig({
  appName: 'Chud DEX',
  projectId: WALLETCONNECT_PROJECT_ID,
  chains: [base, baseSepolia],
  transports: {
    [base.id]: http(),
    [baseSepolia.id]: http(),
  },
})

export function getContractAddress(
  chainId: number,
  contract: keyof typeof CONTRACT_ADDRESSES[typeof base.id]
): `0x${string}` {
  const addresses = CONTRACT_ADDRESSES[chainId as keyof typeof CONTRACT_ADDRESSES]
  if (!addresses) {
    throw new Error(`Unsupported chain: ${chainId}`)
  }
  return addresses[contract]
}
