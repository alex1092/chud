import { createFileRoute } from '@tanstack/react-router'
import { useState } from 'react'
import { useAccount } from 'wagmi'
import { ConnectButton } from '@rainbow-me/rainbowkit'
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from '../components/ui/8bit/card'
import { Button } from '../components/ui/8bit/button'
import { Input } from '../components/ui/8bit/input'
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogTrigger } from '../components/ui/8bit/dialog'
import { useVotingPower, useDelegate, useProposalThreshold } from '../hooks/useGovernance'
import { formatAmount, formatAddress } from '../lib/utils'
import { Vote, Users, Loader2, FileText, AlertCircle } from 'lucide-react'

export const Route = createFileRoute('/governance')({ component: GovernancePage })

function GovernancePage() {
  const { isConnected, address } = useAccount()

  return (
    <div className="max-w-4xl mx-auto space-y-6">
      {/* Voting Power Card */}
      <VotingPowerCard />

      {/* Proposals Section */}
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <FileText className="h-5 w-5" />
            Proposals
          </CardTitle>
          <CardDescription>
            View and vote on governance proposals
          </CardDescription>
        </CardHeader>
        <CardContent>
          {!isConnected ? (
            <div className="flex flex-col items-center justify-center py-12">
              <Vote className="h-12 w-12 text-muted-foreground mb-4" />
              <p className="text-muted-foreground mb-4">Connect your wallet to participate in governance</p>
              <ConnectButton />
            </div>
          ) : (
            <div className="flex flex-col items-center justify-center py-12">
              <FileText className="h-12 w-12 text-muted-foreground mb-4" />
              <p className="text-muted-foreground mb-4">No active proposals</p>
              <p className="text-sm text-muted-foreground">Proposals will appear here when created</p>
            </div>
          )}
        </CardContent>
      </Card>

      {/* Governance Info */}
      <GovernanceInfoCard />
    </div>
  )
}

function VotingPowerCard() {
  const { isConnected, address } = useAccount()
  const { votingPower, delegate, balance } = useVotingPower()
  const { delegateTo, isPending } = useDelegate()
  const threshold = useProposalThreshold()

  const [delegateAddress, setDelegateAddress] = useState('')
  const [isDialogOpen, setIsDialogOpen] = useState(false)

  const handleDelegate = async () => {
    if (!delegateAddress) return
    try {
      await delegateTo(delegateAddress as `0x${string}`)
      setIsDialogOpen(false)
      setDelegateAddress('')
    } catch (error) {
      console.error('Delegation failed:', error)
    }
  }

  const handleSelfDelegate = async () => {
    if (!address) return
    try {
      await delegateTo(address)
    } catch (error) {
      console.error('Self-delegation failed:', error)
    }
  }

  const isSelfDelegated = delegate && address && delegate.toLowerCase() === address.toLowerCase()
  const hasVotingPower = votingPower && votingPower > 0n

  if (!isConnected) {
    return (
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <Vote className="h-5 w-5" />
            Voting Power
          </CardTitle>
        </CardHeader>
        <CardContent className="flex justify-center">
          <ConnectButton />
        </CardContent>
      </Card>
    )
  }

  return (
    <Card>
      <CardHeader>
        <CardTitle className="flex items-center gap-2">
          <Vote className="h-5 w-5" />
          Voting Power
        </CardTitle>
      </CardHeader>
      <CardContent className="space-y-4">
        <div className="grid grid-cols-2 gap-4">
          <div className="border-4 border-foreground bg-muted p-4 retro">
            <p className="text-sm text-muted-foreground mb-1">Your Voting Power</p>
            <p className="text-xl font-bold">
              {votingPower ? formatAmount(votingPower, 18) : '0'} CHUD
            </p>
          </div>
          <div className="border-4 border-foreground bg-muted p-4 retro">
            <p className="text-sm text-muted-foreground mb-1">Token Balance</p>
            <p className="text-xl font-bold">
              {balance ? formatAmount(balance, 18) : '0'} CHUD
            </p>
          </div>
        </div>

        {delegate && (
          <div className="flex items-center gap-2 text-sm">
            <Users className="h-4 w-4" />
            <span className="text-muted-foreground">Delegated to:</span>
            <span className="font-medium">
              {isSelfDelegated ? 'Yourself' : formatAddress(delegate)}
            </span>
          </div>
        )}

        {balance && balance > 0n && !hasVotingPower && (
          <div className="border-4 border-yellow-500 bg-yellow-500/10 p-3 retro">
            <div className="flex items-center gap-2 text-yellow-600 dark:text-yellow-400">
              <AlertCircle className="h-4 w-4 flex-shrink-0" />
              <p className="text-xs">
                You have CHUD tokens but no voting power. Delegate to yourself to activate voting.
              </p>
            </div>
          </div>
        )}

        <div className="flex gap-2">
          {!isSelfDelegated && (
            <Button
              onClick={handleSelfDelegate}
              disabled={isPending}
              variant="outline"
              className="flex-1"
            >
              {isPending ? (
                <Loader2 className="mr-2 h-4 w-4 animate-spin" />
              ) : null}
              Self-Delegate
            </Button>
          )}

          <Dialog open={isDialogOpen} onOpenChange={setIsDialogOpen}>
            <DialogTrigger asChild>
              <Button variant="outline" className="flex-1">
                Delegate to Address
              </Button>
            </DialogTrigger>
            <DialogContent>
              <DialogHeader>
                <DialogTitle>Delegate Voting Power</DialogTitle>
              </DialogHeader>
              <div className="space-y-4 pt-4">
                <Input
                  placeholder="Enter address (0x...)"
                  value={delegateAddress}
                  onChange={(e) => setDelegateAddress(e.target.value)}
                />
                <Button
                  onClick={handleDelegate}
                  disabled={!delegateAddress || isPending}
                  className="w-full"
                >
                  {isPending ? (
                    <Loader2 className="mr-2 h-4 w-4 animate-spin" />
                  ) : null}
                  Delegate
                </Button>
              </div>
            </DialogContent>
          </Dialog>
        </div>
      </CardContent>
    </Card>
  )
}

function GovernanceInfoCard() {
  const threshold = useProposalThreshold()

  return (
    <Card>
      <CardHeader>
        <CardTitle>Governance Parameters</CardTitle>
      </CardHeader>
      <CardContent>
        <div className="grid grid-cols-2 md:grid-cols-4 gap-4">
          <div>
            <p className="text-sm text-muted-foreground">Proposal Threshold</p>
            <p className="font-medium">{threshold ? `${formatAmount(threshold, 18)} CHUD` : '1M CHUD'}</p>
          </div>
          <div>
            <p className="text-sm text-muted-foreground">Voting Delay</p>
            <p className="font-medium">~1 day</p>
          </div>
          <div>
            <p className="text-sm text-muted-foreground">Voting Period</p>
            <p className="font-medium">~3 days</p>
          </div>
          <div>
            <p className="text-sm text-muted-foreground">Quorum</p>
            <p className="font-medium">4%</p>
          </div>
        </div>
      </CardContent>
    </Card>
  )
}
