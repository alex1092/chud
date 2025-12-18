import { type ClassValue, clsx } from "clsx"
import { twMerge } from "tailwind-merge"

export function cn(...inputs: ClassValue[]) {
  return twMerge(clsx(inputs))
}

export function formatAddress(address: string): string {
  return `${address.slice(0, 6)}...${address.slice(-4)}`
}

export function formatAmount(amount: bigint, decimals: number = 18): string {
  const divisor = BigInt(10 ** decimals)
  const integerPart = amount / divisor
  const fractionalPart = amount % divisor

  const fractionalStr = fractionalPart.toString().padStart(decimals, '0')
  const significantFractional = fractionalStr.slice(0, 6).replace(/0+$/, '')

  if (significantFractional) {
    return `${integerPart}.${significantFractional}`
  }
  return integerPart.toString()
}

export function parseAmount(amount: string, decimals: number = 18): bigint {
  if (!amount || amount === '') return 0n

  const [integerPart, fractionalPart = ''] = amount.split('.')
  const paddedFractional = fractionalPart.padEnd(decimals, '0').slice(0, decimals)

  return BigInt(integerPart + paddedFractional)
}

export function calculatePriceImpact(
  amountIn: bigint,
  amountOut: bigint,
  reserveIn: bigint,
  reserveOut: bigint
): number {
  if (reserveIn === 0n || reserveOut === 0n) return 0

  const spotPrice = Number(reserveOut) / Number(reserveIn)
  const executionPrice = Number(amountOut) / Number(amountIn)

  return ((spotPrice - executionPrice) / spotPrice) * 100
}

export function getDeadline(minutes: number = 20): bigint {
  return BigInt(Math.floor(Date.now() / 1000) + minutes * 60)
}
