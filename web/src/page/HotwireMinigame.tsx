import { useState, useEffect, useCallback, useRef } from 'react'
import { fetchNui } from '../lib/fetchNui'
import { motion, AnimatePresence } from 'framer-motion'
import { useLocale } from '../lib/LocaleContext'

interface HotwireStage {
  seconds: number
  size: number
  chances: number
}

interface HotwireProps {
  stages: HotwireStage[]
  onComplete: (success: boolean) => void
}

const HotwireMinigame = ({ stages, onComplete }: HotwireProps) => {
  const locale = useLocale()
  const [currentStage, setCurrentStage] = useState(0)
  const [position, setPosition] = useState(0)
  const [direction, setDirection] = useState(1)
  const [targetStart, setTargetStart] = useState(0)
  const [targetEnd, setTargetEnd] = useState(0)
  const [chances, setChances] = useState(3)
  const [maxChances, setMaxChances] = useState(3)
  const [isActive, setIsActive] = useState(true)
  const [showResult, setShowResult] = useState<'success' | 'fail' | null>(null)
  const [stageResults, setStageResults] = useState<boolean[]>([])
  const [shake, setShake] = useState(false)
  const animationRef = useRef<number | null>(null)
  const lastTimeRef = useRef<number>(0)

  const setupStage = useCallback((stageIndex: number) => {
    const stage = stages[stageIndex]
    if (!stage) return

    const targetSize = stage.size
    const minStart = 5
    const maxStart = 95 - targetSize
    const start = Math.random() * (maxStart - minStart) + minStart

    setTargetStart(start)
    setTargetEnd(start + targetSize)
    setChances(stage.chances)
    setMaxChances(stage.chances)
    setPosition(0)
    setDirection(1)
  }, [stages])

  useEffect(() => {
    if (stages.length > 0) {
      setupStage(0)
    }
  }, [stages, setupStage])

  useEffect(() => {
    if (!isActive) return

    const stage = stages[currentStage]
    if (!stage) return

    const speed = 100 / stage.seconds / 60

    const animate = (time: number) => {
      if (!lastTimeRef.current) lastTimeRef.current = time
      const delta = (time - lastTimeRef.current) / 16.67
      lastTimeRef.current = time

      setPosition(prev => {
        let newPos = prev + speed * direction * delta
        if (newPos >= 100) {
          newPos = 100
          setDirection(-1)
        } else if (newPos <= 0) {
          newPos = 0
          setDirection(1)
        }
        return newPos
      })

      animationRef.current = requestAnimationFrame(animate)
    }

    animationRef.current = requestAnimationFrame(animate)

    return () => {
      if (animationRef.current) {
        cancelAnimationFrame(animationRef.current)
      }
    }
  }, [isActive, currentStage, direction, stages])

  const handleKeyDown = useCallback((e: KeyboardEvent) => {
    if (!isActive) return

    if (e.code === 'Space') {
      e.preventDefault()

      const isHit = position >= targetStart && position <= targetEnd

      if (isHit) {
        const newResults = [...stageResults, true]
        setStageResults(newResults)

        if (currentStage >= stages.length - 1) {
          setIsActive(false)
          setShowResult('success')
          setTimeout(() => onComplete(true), 1000)
        } else {
          setCurrentStage(prev => prev + 1)
          setupStage(currentStage + 1)
        }
      } else {
        setShake(true)
        setTimeout(() => setShake(false), 300)

        const newChances = chances - 1
        setChances(newChances)

        if (newChances <= 0) {
          setIsActive(false)
          setShowResult('fail')
          setTimeout(() => onComplete(false), 1000)
        }
      }
    }

    if (e.code === 'Escape') {
      setIsActive(false)
      onComplete(false)
    }
  }, [isActive, position, targetStart, targetEnd, currentStage, stages, chances, stageResults, onComplete, setupStage])

  useEffect(() => {
    window.addEventListener('keydown', handleKeyDown)
    return () => window.removeEventListener('keydown', handleKeyDown)
  }, [handleKeyDown])

  return (
    <div className="fixed inset-0 flex items-end justify-center z-50 pb-24 pointer-events-none">
      <motion.div
        initial={{ scale: 0.95, opacity: 0, y: 10 }}
        animate={{ scale: 1, opacity: 1, y: 0, x: shake ? [0, -5, 5, -5, 5, 0] : 0 }}
        transition={{ duration: 0.2 }}
        className="relative pointer-events-auto"
      >
        <div className="bg-zinc-900/90 border border-zinc-700/50 rounded-xl p-4 w-[320px] shadow-xl">
          <div className="flex items-center justify-between mb-3">
            <div className="flex items-center gap-2">
              <div className="w-7 h-7 bg-amber-500/20 rounded-lg flex items-center justify-center">
                <svg className="w-3.5 h-3.5 text-amber-500" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                  <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M15 7a2 2 0 012 2m4 0a6 6 0 01-7.743 5.743L11 17H9v2H7v2H4a1 1 0 01-1-1v-2.586a1 1 0 01.293-.707l5.964-5.964A6 6 0 1121 9z" />
                </svg>
              </div>
              <span className="text-sm font-medium text-white">{locale.hotwire.title}</span>
            </div>

            <div className="flex items-center gap-2">
              <div className="flex gap-1">
                {Array.from({ length: maxChances }).map((_, i) => (
                  <div
                    key={i}
                    className={`w-2 h-2 rounded-full transition-all ${
                      i < chances ? 'bg-red-500' : 'bg-zinc-700'
                    }`}
                  />
                ))}
              </div>
              <span className="text-xs text-zinc-500">{currentStage + 1}/{stages.length}</span>
            </div>
          </div>

          <div className="flex gap-1.5 mb-3">
            {stages.map((_, i) => (
              <div key={i} className="flex-1 h-1 rounded-full overflow-hidden bg-zinc-800">
                <motion.div
                  initial={{ width: 0 }}
                  animate={{
                    width: stageResults[i] ? '100%' : i === currentStage ? '50%' : '0%'
                  }}
                  className={`h-full rounded-full ${
                    stageResults[i]
                      ? 'bg-emerald-500'
                      : i === currentStage
                        ? 'bg-amber-500'
                        : 'bg-zinc-700'
                  }`}
                />
              </div>
            ))}
          </div>

          <div className="relative h-10 mb-3">
            <div className="absolute inset-0 bg-zinc-800/80 rounded-lg overflow-hidden">
              <div className="absolute inset-y-0 flex items-center" style={{ left: '3%', right: '3%' }}>
                <div className="relative w-full h-2 bg-zinc-700/50 rounded-full">
                  <div
                    className="absolute inset-y-0 bg-emerald-500/80 rounded-full"
                    style={{
                      left: `${targetStart}%`,
                      width: `${targetEnd - targetStart}%`
                    }}
                  />
                </div>
              </div>

              <motion.div
                className="absolute top-1/2 -translate-y-1/2 w-0.5 h-7 bg-white rounded-full"
                style={{ left: `calc(3% + ${position}% * 0.94)` }}
                animate={{
                  boxShadow: position >= targetStart && position <= targetEnd
                    ? '0 0 12px rgba(16, 185, 129, 0.9)'
                    : '0 0 6px rgba(255, 255, 255, 0.5)'
                }}
              />
            </div>
          </div>

          <div className="flex items-center justify-center gap-1 text-[11px] text-zinc-500">
            <kbd className="px-1.5 py-0.5 bg-zinc-800 rounded text-[10px] font-mono text-zinc-400">SPACE</kbd>
            <span>{locale.hotwire.lockInZone}</span>
          </div>

          <AnimatePresence>
            {showResult && (
              <motion.div
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
                className="absolute inset-0 flex items-center justify-center bg-zinc-900/95 rounded-xl"
              >
                {showResult === 'success' ? (
                  <div className="flex items-center gap-2">
                    <div className="w-8 h-8 bg-emerald-500/20 rounded-full flex items-center justify-center">
                      <svg className="w-4 h-4 text-emerald-500" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M5 13l4 4L19 7" />
                      </svg>
                    </div>
                    <span className="text-emerald-500 font-medium text-sm">{locale.hotwire.success}</span>
                  </div>
                ) : (
                  <div className="flex items-center gap-2">
                    <div className="w-8 h-8 bg-red-500/20 rounded-full flex items-center justify-center">
                      <svg className="w-4 h-4 text-red-500" fill="none" viewBox="0 0 24 24" stroke="currentColor">
                        <path strokeLinecap="round" strokeLinejoin="round" strokeWidth={2} d="M6 18L18 6M6 6l12 12" />
                      </svg>
                    </div>
                    <span className="text-red-500 font-medium text-sm">{locale.hotwire.failed}</span>
                  </div>
                )}
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </motion.div>
    </div>
  )
}

export default HotwireMinigame
