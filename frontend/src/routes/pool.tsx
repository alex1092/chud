import { createFileRoute } from '@tanstack/react-router'
import { useState } from 'react'
import { useAccount } from 'wagmi'
import { ConnectButton } from '@rainbow-me/rainbowkit'
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from '../components/ui/8bit/card'
import { Button } from '../components/ui/8bit/button'
import { Tabs, TabsContent, TabsList, TabsTrigger } from '../components/ui/8bit/tabs'
import { TokenInput } from '../components/swap/TokenInput'
import { useAddLiquidity, useUserPositions } from '../hooks/useLiquidity'
import { Token } from '../lib/tokens'
import { Plus, Loader2, Droplets } from 'lucide-react'

export const Route = createFileRoute('/pool')({ component: PoolPage })

function PoolPage() {
  const { isConnected } = useAccount()

  return (
    <div className="max-w-2xl mx-auto">
      <Tabs defaultValue="positions" className="w-full">
        <TabsList className="grid w-full grid-cols-2">
          <TabsTrigger value="positions">Your Positions</TabsTrigger>
          <TabsTrigger value="add">Add Liquidity</TabsTrigger>
        </TabsList>

        <TabsContent value="positions">
          <PositionsTab />
        </TabsContent>

        <TabsContent value="add">
          <AddLiquidityTab />
        </TabsContent>
      </Tabs>
    </div>
  )
}

function PositionsTab() {
  const { isConnected } = useAccount()
  const { positions } = useUserPositions()

  if (!isConnected) {
    return (
      <Card>
        <CardContent className="flex flex-col items-center justify-center py-12">
          <Droplets className="h-12 w-12 text-muted-foreground mb-4" />
          <p className="text-muted-foreground mb-4">Connect your wallet to view your positions</p>
          <ConnectButton />
        </CardContent>
      </Card>
    )
  }

  if (positions.length === 0) {
    return (
      <Card>
        <CardContent className="flex flex-col items-center justify-center py-12">
          <Droplets className="h-12 w-12 text-muted-foreground mb-4" />
          <p className="text-muted-foreground mb-4">You don't have any liquidity positions yet</p>
          <p className="text-sm text-muted-foreground">Add liquidity to earn fees from trades</p>
        </CardContent>
      </Card>
    )
  }

  return (
    <div className="space-y-4">
      {/* Position cards would go here */}
    </div>
  )
}

function AddLiquidityTab() {
  const { isConnected } = useAccount()

  const [tokenA, setTokenA] = useState<Token | null>(null)
  const [tokenB, setTokenB] = useState<Token | null>(null)
  const [amountA, setAmountA] = useState('')
  const [amountB, setAmountB] = useState('')

  const {
    pairExists,
    isPending,
    needsApprovalA,
    needsApprovalB,
    approveA,
    approveB,
    addLiquidity,
  } = useAddLiquidity({
    tokenA,
    tokenB,
    amountA,
    amountB,
    slippageBps: 50,
  })

  const handleAddLiquidity = async () => {
    try {
      if (needsApprovalA) await approveA()
      if (needsApprovalB) await approveB()
      await addLiquidity()
      setAmountA('')
      setAmountB('')
    } catch (error) {
      console.error('Add liquidity failed:', error)
    }
  }

  const canAdd = tokenA && tokenB && amountA && amountB && parseFloat(amountA) > 0 && parseFloat(amountB) > 0

  return (
    <Card>
      <CardHeader>
        <CardTitle className="flex items-center gap-2">
          <Plus className="h-5 w-5" />
          Add Liquidity
        </CardTitle>
        <CardDescription>
          Provide liquidity to earn 0.3% of all trades on this pair
        </CardDescription>
      </CardHeader>

      <CardContent className="space-y-4">
        <TokenInput
          label="Token A"
          token={tokenA}
          amount={amountA}
          onAmountChange={setAmountA}
          onTokenSelect={setTokenA}
          excludeToken={tokenB}
        />

        <div className="flex justify-center">
          <div className="bg-muted p-2 border-4 border-foreground">
            <Plus className="h-4 w-4" />
          </div>
        </div>

        <TokenInput
          label="Token B"
          token={tokenB}
          amount={amountB}
          onAmountChange={setAmountB}
          onTokenSelect={setTokenB}
          excludeToken={tokenA}
        />

        {tokenA && tokenB && !pairExists && (
          <div className="border-4 border-yellow-500 bg-yellow-500/10 p-3 text-sm retro">
            <p className="text-yellow-600 dark:text-yellow-400">
              This will create a new trading pair. You are the first liquidity provider and will set the initial price.
            </p>
          </div>
        )}

        {!isConnected ? (
          <ConnectButton.Custom>
            {({ openConnectModal }) => (
              <Button onClick={openConnectModal} className="w-full" size="lg">
                Connect Wallet
              </Button>
            )}
          </ConnectButton.Custom>
        ) : !tokenA || !tokenB ? (
          <Button disabled className="w-full" size="lg">
            Select tokens
          </Button>
        ) : !canAdd ? (
          <Button disabled className="w-full" size="lg">
            Enter amounts
          </Button>
        ) : isPending ? (
          <Button disabled className="w-full" size="lg">
            <Loader2 className="mr-2 h-4 w-4 animate-spin" />
            {needsApprovalA || needsApprovalB ? 'Approving...' : 'Adding liquidity...'}
          </Button>
        ) : needsApprovalA ? (
          <Button onClick={() => approveA()} className="w-full" size="lg">
            Approve {tokenA.symbol}
          </Button>
        ) : needsApprovalB ? (
          <Button onClick={() => approveB()} className="w-full" size="lg">
            Approve {tokenB.symbol}
          </Button>
        ) : (
          <Button onClick={handleAddLiquidity} className="w-full" size="lg">
            Add Liquidity
          </Button>
        )}
      </CardContent>
    </Card>
  )
}
