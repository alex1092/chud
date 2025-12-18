import { base, baseSepolia } from 'wagmi/chains'

export interface Token {
  address: `0x${string}`
  symbol: string
  name: string
  decimals: number
  logoURI?: string
}

// Native ETH representation
export const NATIVE_ETH: Token = {
  address: '0x0000000000000000000000000000000000000000',
  symbol: 'ETH',
  name: 'Ether',
  decimals: 18,
}

// WETH addresses per chain
export const WETH_ADDRESSES: Record<number, `0x${string}`> = {
  [base.id]: '0x4200000000000000000000000000000000000006',
  [baseSepolia.id]: '0x4200000000000000000000000000000000000006',
}

// Default token lists per chain - add your deployed tokens here
export const TOKEN_LISTS: Record<number, Token[]> = {
  [base.id]: [
    NATIVE_ETH,
    {
      address: '0x4200000000000000000000000000000000000006',
      symbol: 'WETH',
      name: 'Wrapped Ether',
      decimals: 18,
    },
    {
      address: '0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913',
      symbol: 'USDC',
      name: 'USD Coin',
      decimals: 6,
    },
    {
      address: '0x50c5725949A6F0c72E6C4a641F24049A917DB0Cb',
      symbol: 'DAI',
      name: 'Dai Stablecoin',
      decimals: 18,
    },
    // Add CHUD token address after deployment
    // {
    //   address: '0x...',
    //   symbol: 'CHUD',
    //   name: 'Chud Token',
    //   decimals: 18,
    // },
  ],
  [baseSepolia.id]: [
    NATIVE_ETH,
    {
      address: '0x4200000000000000000000000000000000000006',
      symbol: 'WETH',
      name: 'Wrapped Ether',
      decimals: 18,
    },
    // Add testnet tokens after deployment
  ],
}

export function getTokenList(chainId: number): Token[] {
  return TOKEN_LISTS[chainId] || []
}

export function getWethAddress(chainId: number): `0x${string}` {
  return WETH_ADDRESSES[chainId] || '0x0000000000000000000000000000000000000000'
}

export function isNativeEth(token: Token): boolean {
  return token.address === NATIVE_ETH.address
}
