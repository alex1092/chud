import ChudRouterABI from './abis/ChudRouter.json'
import ChudFactoryABI from './abis/ChudFactory.json'
import ChudPairABI from './abis/ChudPair.json'
import ChudTokenABI from './abis/ChudToken.json'
import ChudGovernorABI from './abis/ChudGovernor.json'
import ERC20ABI from './abis/ERC20.json'

export const ABIS = {
  router: ChudRouterABI,
  factory: ChudFactoryABI,
  pair: ChudPairABI,
  chudToken: ChudTokenABI,
  governor: ChudGovernorABI,
  erc20: ERC20ABI,
} as const

export { ChudRouterABI, ChudFactoryABI, ChudPairABI, ChudTokenABI, ChudGovernorABI, ERC20ABI }
