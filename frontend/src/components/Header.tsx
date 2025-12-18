'use client'

import { Link } from '@tanstack/react-router'
import { ConnectButton } from '@rainbow-me/rainbowkit'
import { ArrowLeftRight, Droplets, Vote, Coins } from 'lucide-react'
import { Button } from './ui/8bit/button'

const navLinks = [
  { to: '/', label: 'Swap', icon: ArrowLeftRight },
  { to: '/pool', label: 'Pool', icon: Droplets },
  { to: '/governance', label: 'Governance', icon: Vote },
  { to: '/tokens', label: 'Tokens', icon: Coins },
]

export default function Header() {
  return (
    <header className="border-b-4 border-foreground bg-background">
      <div className="container mx-auto px-4">
        <div className="flex h-16 items-center justify-between">
          {/* Logo */}
          <Link to="/" className="flex items-center gap-2 retro">
            <div className="flex h-10 w-10 items-center justify-center bg-primary text-primary-foreground font-bold border-4 border-foreground">
              C
            </div>
            <span className="text-lg font-bold tracking-tight">CHUD DEX</span>
          </Link>

          {/* Navigation */}
          <nav className="hidden md:flex items-center gap-1">
            {navLinks.map((link) => (
              <Link key={link.to} to={link.to}>
                {({ isActive }) => (
                  <Button
                    variant={isActive ? 'default' : 'ghost'}
                    size="sm"
                    className="gap-2"
                  >
                    <link.icon className="h-4 w-4" />
                    {link.label}
                  </Button>
                )}
              </Link>
            ))}
          </nav>

          {/* Wallet Connect */}
          <div className="flex items-center gap-4">
            <ConnectButton
              chainStatus="icon"
              showBalance={false}
            />
          </div>
        </div>

        {/* Mobile Navigation */}
        <nav className="flex md:hidden items-center justify-around py-2 border-t-4 border-foreground">
          {navLinks.map((link) => (
            <Link key={link.to} to={link.to}>
              {({ isActive }) => (
                <Button
                  variant={isActive ? 'default' : 'ghost'}
                  size="sm"
                  className="flex-col h-auto py-2 gap-1"
                >
                  <link.icon className="h-5 w-5" />
                  <span className="text-[10px]">{link.label}</span>
                </Button>
              )}
            </Link>
          ))}
        </nav>
      </div>
    </header>
  )
}
