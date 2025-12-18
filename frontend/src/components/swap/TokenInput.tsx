'use client'

import { useState, useRef, useEffect } from 'react'
import { useAccount, useBalance, useChainId } from 'wagmi'
import { ChevronDown, Search } from 'lucide-react'
import { Token, isNativeEth, getTokenList } from '../../lib/tokens'
import { formatAmount } from '../../lib/utils'

interface TokenInputProps {
  label: string
  token: Token | null
  amount: string
  onAmountChange: (value: string) => void
  onTokenSelect: (token: Token) => void
  excludeToken?: Token | null
  readOnly?: boolean
}

export function TokenInput({
  label,
  token,
  amount,
  onAmountChange,
  onTokenSelect,
  excludeToken,
  readOnly = false,
}: TokenInputProps) {
  const { address } = useAccount()
  const chainId = useChainId()
  const [isOpen, setIsOpen] = useState(false)
  const [search, setSearch] = useState('')
  const dropdownRef = useRef<HTMLDivElement>(null)

  // Get balance - handle native ETH vs ERC20
  const { data: balance } = useBalance({
    address,
    token: token && !isNativeEth(token) ? token.address : undefined,
    chainId,
    query: {
      enabled: !!address && !!token,
    },
  })

  const formattedBalance = balance
    ? formatAmount(balance.value, balance.decimals)
    : '0'

  const handleMaxClick = () => {
    if (balance && !readOnly) {
      onAmountChange(formattedBalance)
    }
  }

  // Filter tokens based on search and exclude
  const tokens = getTokenList(chainId).filter((t) => {
    if (excludeToken && t.address === excludeToken.address) {
      return false
    }
    if (search) {
      const searchLower = search.toLowerCase()
      return (
        t.symbol.toLowerCase().includes(searchLower) ||
        t.name.toLowerCase().includes(searchLower)
      )
    }
    return true
  })

  // Handle token selection
  const handleSelect = (t: Token) => {
    onTokenSelect(t)
    setIsOpen(false)
    setSearch('')
  }

  // Close dropdown when clicking outside
  useEffect(() => {
    const handleClickOutside = (event: MouseEvent) => {
      if (dropdownRef.current && !dropdownRef.current.contains(event.target as Node)) {
        setIsOpen(false)
        setSearch('')
      }
    }

    if (isOpen) {
      document.addEventListener('mousedown', handleClickOutside)
    }

    return () => {
      document.removeEventListener('mousedown', handleClickOutside)
    }
  }, [isOpen])

  return (
    <div className="border-4 border-foreground bg-muted p-4 retro relative" ref={dropdownRef}>
      <div className="flex justify-between items-center mb-2">
        <span className="text-sm text-muted-foreground">{label}</span>
        {address && token && (
          <span className="text-sm text-muted-foreground">
            Balance: {formattedBalance}
          </span>
        )}
      </div>

      <div className="flex items-center gap-2">
        <input
          type="text"
          inputMode="decimal"
          placeholder="0.0"
          value={amount}
          onChange={(e) => {
            const value = e.target.value
            if (value === '' || /^\d*\.?\d*$/.test(value)) {
              onAmountChange(value)
            }
          }}
          readOnly={readOnly}
          className="flex-1 bg-transparent border-none text-2xl font-medium focus:outline-none p-0 retro"
        />

        <div className="flex items-center gap-3">
          {!readOnly && balance && balance.value > 0n && (
            <button
              type="button"
              onClick={handleMaxClick}
              className="text-xs px-2 py-1 border-2 border-foreground bg-muted hover:bg-accent transition-colors retro"
            >
              MAX
            </button>
          )}

          <button
            type="button"
            onClick={() => setIsOpen(!isOpen)}
            className="flex items-center gap-2 h-10 px-3 border-4 border-foreground bg-secondary hover:bg-secondary/80 transition-colors retro"
          >
            {token ? (
              <>
                <div className="w-6 h-6 bg-primary/20 flex items-center justify-center text-xs font-bold border-2 border-foreground">
                  {token.symbol.slice(0, 2)}
                </div>
                <span className="font-medium">{token.symbol}</span>
              </>
            ) : (
              <span>Select</span>
            )}
            <ChevronDown className={`h-4 w-4 transition-transform ${isOpen ? 'rotate-180' : ''}`} />
          </button>
        </div>
      </div>

      {/* Inline Token Dropdown */}
      {isOpen && (
        <div className="absolute left-0 right-0 top-full mt-1 z-50 border-4 border-foreground bg-background shadow-lg retro">
          {/* Search */}
          <div className="flex items-center gap-2 border-b-4 border-foreground p-3">
            <Search className="h-4 w-4 text-muted-foreground flex-shrink-0" />
            <input
              placeholder="Search tokens..."
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              className="flex-1 bg-transparent border-none focus:outline-none retro text-sm"
              autoFocus
            />
          </div>

          {/* Token List */}
          <div className="max-h-48 overflow-y-auto">
            {tokens.length === 0 ? (
              <p className="text-center text-muted-foreground py-6 retro text-sm">No tokens found</p>
            ) : (
              tokens.map((t) => (
                <TokenOption
                  key={t.address}
                  token={t}
                  onSelect={handleSelect}
                />
              ))
            )}
          </div>
        </div>
      )}
    </div>
  )
}

function TokenOption({ token, onSelect }: { token: Token; onSelect: (token: Token) => void }) {
  const { address } = useAccount()
  const chainId = useChainId()

  const { data: balance } = useBalance({
    address,
    token: !isNativeEth(token) ? token.address : undefined,
    chainId,
    query: {
      enabled: !!address,
    },
  })

  return (
    <button
      onClick={() => onSelect(token)}
      className="w-full flex items-center justify-between p-3 border-b-2 border-muted hover:bg-muted transition-colors retro"
    >
      <div className="flex items-center gap-3">
        <div className="w-8 h-8 bg-primary/20 flex items-center justify-center text-sm font-bold border-2 border-foreground">
          {token.symbol.slice(0, 2)}
        </div>
        <div className="text-left">
          <p className="font-medium text-sm">{token.symbol}</p>
          <p className="text-xs text-muted-foreground">{token.name}</p>
        </div>
      </div>

      {balance && (
        <span className="text-xs text-muted-foreground">
          {formatAmount(balance.value, balance.decimals)}
        </span>
      )}
    </button>
  )
}
