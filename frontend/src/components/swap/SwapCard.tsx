'use client'

import { useState } from 'react'
import { useAccount } from 'wagmi'
import { ConnectButton } from '@rainbow-me/rainbowkit'
import { Card, CardContent, CardHeader, CardTitle } from '../ui/8bit/card'
import { Button } from '../ui/8bit/button'
import { TokenInput } from './TokenInput'
import { useSwap } from '../../hooks/useSwap'
import { Token } from '../../lib/tokens'
import { formatAmount } from '../../lib/utils'
import { ArrowDownUp, Settings, Loader2 } from 'lucide-react'

export function SwapCard() {
  const { isConnected } = useAccount()

  const [tokenIn, setTokenIn] = useState<Token | null>(null)
  const [tokenOut, setTokenOut] = useState<Token | null>(null)
  const [amountIn, setAmountIn] = useState('')
  const [slippageBps] = useState(50) // 0.5% default slippage

  const {
    amountOut,
    isLoadingQuote,
    isSwapping,
    needsApproval,
    approve,
    swap,
  } = useSwap({
    tokenIn,
    tokenOut,
    amountIn,
    slippageBps,
  })

  const handleSwitchTokens = () => {
    setTokenIn(tokenOut)
    setTokenOut(tokenIn)
    setAmountIn('')
  }

  const handleSwap = async () => {
    try {
      if (needsApproval) {
        await approve()
      }
      await swap()
      setAmountIn('')
    } catch (error) {
      console.error('Swap failed:', error)
    }
  }

  const formattedAmountOut = tokenOut && amountOut > 0n
    ? formatAmount(amountOut, tokenOut.decimals)
    : ''

  const canSwap = tokenIn && tokenOut && amountIn && parseFloat(amountIn) > 0

  return (
    <Card className="w-full max-w-md mx-auto">
      <CardHeader className="flex flex-row items-center justify-between pb-2">
        <CardTitle>Swap</CardTitle>
        <Button variant="ghost" size="icon" className="h-8 w-8">
          <Settings className="h-4 w-4" />
        </Button>
      </CardHeader>

      <CardContent className="space-y-2">
        {/* Token In */}
        <TokenInput
          label="You pay"
          token={tokenIn}
          amount={amountIn}
          onAmountChange={setAmountIn}
          onTokenSelect={setTokenIn}
          excludeToken={tokenOut}
        />

        {/* Switch Button */}
        <div className="flex justify-center -my-1 relative z-10">
          <Button
            variant="outline"
            size="icon"
            onClick={handleSwitchTokens}
            className="rounded-full h-10 w-10 bg-background border-2"
          >
            <ArrowDownUp className="h-4 w-4" />
          </Button>
        </div>

        {/* Token Out */}
        <TokenInput
          label="You receive"
          token={tokenOut}
          amount={isLoadingQuote ? '...' : formattedAmountOut}
          onAmountChange={() => {}}
          onTokenSelect={setTokenOut}
          excludeToken={tokenIn}
          readOnly
        />

        {/* Swap Details */}
        {tokenIn && tokenOut && amountOut > 0n && (
          <div className="border-4 border-foreground bg-muted/50 p-3 text-sm space-y-1 retro">
            <div className="flex justify-between">
              <span className="text-muted-foreground">Rate</span>
              <span>
                1 {tokenIn.symbol} = {formatAmount(amountOut * BigInt(10 ** tokenIn.decimals) / (BigInt(amountIn ? Math.floor(parseFloat(amountIn) * 10 ** tokenIn.decimals) : 1) || 1n), tokenOut.decimals)} {tokenOut.symbol}
              </span>
            </div>
            <div className="flex justify-between">
              <span className="text-muted-foreground">Slippage</span>
              <span>{slippageBps / 100}%</span>
            </div>
          </div>
        )}

        {/* Action Button */}
        {!isConnected ? (
          <ConnectButton.Custom>
            {({ openConnectModal }) => (
              <Button onClick={openConnectModal} className="w-full" size="lg">
                Connect Wallet
              </Button>
            )}
          </ConnectButton.Custom>
        ) : !tokenIn || !tokenOut ? (
          <Button disabled className="w-full" size="lg">
            Select tokens
          </Button>
        ) : !amountIn || parseFloat(amountIn) === 0 ? (
          <Button disabled className="w-full" size="lg">
            Enter amount
          </Button>
        ) : isSwapping ? (
          <Button disabled className="w-full" size="lg">
            <Loader2 className="mr-2 h-4 w-4 animate-spin" />
            {needsApproval ? 'Approving...' : 'Swapping...'}
          </Button>
        ) : needsApproval ? (
          <Button onClick={handleSwap} className="w-full" size="lg">
            Approve {tokenIn.symbol}
          </Button>
        ) : (
          <Button onClick={handleSwap} className="w-full" size="lg">
            Swap
          </Button>
        )}
      </CardContent>
    </Card>
  )
}
