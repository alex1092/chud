import { createFileRoute } from '@tanstack/react-router'
import { SwapCard } from '../components/swap'

export const Route = createFileRoute('/')({ component: SwapPage })

function SwapPage() {
  return (
    <div className="flex flex-col items-center justify-center py-8">
      <SwapCard />
    </div>
  )
}
