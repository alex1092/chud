import { createFileRoute } from '@tanstack/react-router'
import { useChainId, useReadContract } from 'wagmi'
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from '../components/ui/8bit/card'
import { Tabs, TabsContent, TabsList, TabsTrigger } from '../components/ui/8bit/tabs'
import { Skeleton } from '../components/ui/8bit/skeleton'
import { getTokenList, Token } from '../lib/tokens'
import { ChudFactoryABI } from '../lib/contracts'
import { getContractAddress } from '../lib/wagmi'
import { Coins, Droplets } from 'lucide-react'

export const Route = createFileRoute('/tokens')({ component: TokensPage })

function TokensPage() {
  return (
    <div className="max-w-4xl mx-auto">
      <Tabs defaultValue="tokens" className="w-full">
        <TabsList className="grid w-full grid-cols-2">
          <TabsTrigger value="tokens">Tokens</TabsTrigger>
          <TabsTrigger value="pools">Pools</TabsTrigger>
        </TabsList>

        <TabsContent value="tokens">
          <TokensTab />
        </TabsContent>

        <TabsContent value="pools">
          <PoolsTab />
        </TabsContent>
      </Tabs>
    </div>
  )
}

function TokensTab() {
  const chainId = useChainId()
  const tokens = getTokenList(chainId)

  return (
    <Card>
      <CardHeader>
        <CardTitle className="flex items-center gap-2">
          <Coins className="h-5 w-5" />
          Available Tokens
        </CardTitle>
        <CardDescription>
          Tokens available for trading on Chud DEX
        </CardDescription>
      </CardHeader>
      <CardContent>
        <div className="border-4 border-foreground">
          <table className="w-full retro">
            <thead>
              <tr className="border-b-4 border-foreground bg-muted/50">
                <th className="text-left p-4 font-medium">Token</th>
                <th className="text-left p-4 font-medium">Symbol</th>
                <th className="text-right p-4 font-medium">Decimals</th>
              </tr>
            </thead>
            <tbody>
              {tokens.map((token) => (
                <TokenRow key={token.address} token={token} />
              ))}
            </tbody>
          </table>
        </div>
      </CardContent>
    </Card>
  )
}

function TokenRow({ token }: { token: Token }) {
  return (
    <tr className="border-b-2 border-foreground last:border-0 hover:bg-muted/50 transition-colors">
      <td className="p-4">
        <div className="flex items-center gap-3">
          <div className="w-8 h-8 bg-primary/20 flex items-center justify-center text-sm font-bold border-2 border-foreground">
            {token.symbol.slice(0, 2)}
          </div>
          <span className="font-medium">{token.name}</span>
        </div>
      </td>
      <td className="p-4">
        <span className="text-muted-foreground">{token.symbol}</span>
      </td>
      <td className="p-4 text-right">
        <span className="text-muted-foreground">{token.decimals}</span>
      </td>
    </tr>
  )
}

function PoolsTab() {
  const chainId = useChainId()
  const factoryAddress = getContractAddress(chainId, 'factory')

  const { data: pairsCount, isLoading } = useReadContract({
    address: factoryAddress,
    abi: ChudFactoryABI,
    functionName: 'allPairsLength',
  })

  return (
    <Card>
      <CardHeader>
        <CardTitle className="flex items-center gap-2">
          <Droplets className="h-5 w-5" />
          Liquidity Pools
        </CardTitle>
        <CardDescription>
          Active trading pairs on Chud DEX
        </CardDescription>
      </CardHeader>
      <CardContent>
        {isLoading ? (
          <div className="space-y-4">
            <Skeleton className="h-12 w-full" />
            <Skeleton className="h-12 w-full" />
            <Skeleton className="h-12 w-full" />
          </div>
        ) : pairsCount !== undefined && pairsCount > 0n ? (
          <div className="border-4 border-foreground">
            <table className="w-full retro">
              <thead>
                <tr className="border-b-4 border-foreground bg-muted/50">
                  <th className="text-left p-4 font-medium">Pool</th>
                  <th className="text-right p-4 font-medium">TVL</th>
                  <th className="text-right p-4 font-medium">Volume (24h)</th>
                </tr>
              </thead>
              <tbody>
                <tr>
                  <td colSpan={3} className="p-8 text-center text-muted-foreground">
                    Pool data will be displayed here after deployment
                  </td>
                </tr>
              </tbody>
            </table>
          </div>
        ) : (
          <div className="flex flex-col items-center justify-center py-12">
            <Droplets className="h-12 w-12 text-muted-foreground mb-4" />
            <p className="text-muted-foreground mb-2">No pools yet</p>
            <p className="text-sm text-muted-foreground">
              Pools will appear here when liquidity is added
            </p>
          </div>
        )}

        <div className="mt-6 border-4 border-foreground bg-muted p-4 retro">
          <p className="text-sm text-muted-foreground">
            <strong>Total Pairs:</strong> {pairsCount?.toString() ?? '0'}
          </p>
        </div>
      </CardContent>
    </Card>
  )
}
