import { useState, useEffect, useCallback, useRef } from 'react'
import { motion, AnimatePresence } from 'framer-motion'
import { useLocale } from '../lib/LocaleContext'

interface LockpickProps {
  pins: number
  difficulty: number
  chances: number
  onComplete: (success: boolean) => void
}

interface Pin {
  position: number
  targetPosition: number
  isLocked: boolean
}

const LockpickMinigame = ({ pins: pinCount, difficulty, chances: initialChances, onComplete }: LockpickProps) => {
  const locale = useLocale()
  const [pinsState, setPinsState] = useState<Pin[]>([])
  const [currentPin, setCurrentPin] = useState(0)
  const [chances, setChances] = useState(initialChances)
  const [isActive, setIsActive] = useState(true)
  const [showResult, setShowResult] = useState<'success' | 'fail' | null>(null)
  const [shake, setShake] = useState(false)
  const [flash, setFlash] = useState<'success' | 'error' | null>(null)
  const moveDirectionRef = useRef<number>(0)
  const animationRef = useRef<number | null>(null)
  const lastTimeRef = useRef<number>(0)

  const targetZoneSize = Math.max(10, 28 - (difficulty * 3))

  useEffect(() => {
    const initialPins: Pin[] = []
    for (let i = 0; i < pinCount; i++) {
      const targetPos = 20 + Math.random() * 60
      initialPins.push({
        position: 85,
        targetPosition: targetPos,
        isLocked: false
      })
    }
    setPinsState(initialPins)
  }, [pinCount])

  useEffect(() => {
    if (!isActive || pinsState.length === 0) return

    const speed = 0.6 + (difficulty * 0.12)

    const animate = (time: number) => {
      if (!lastTimeRef.current) lastTimeRef.current = time
      const delta = (time - lastTimeRef.current) / 16.67
      lastTimeRef.current = time

      if (moveDirectionRef.current !== 0) {
        setPinsState(prev => {
          const newPins = [...prev]
          if (newPins[currentPin] && !newPins[currentPin].isLocked) {
            let newPos = newPins[currentPin].position + (speed * moveDirectionRef.current * delta)
            newPos = Math.max(5, Math.min(95, newPos))
            newPins[currentPin] = { ...newPins[currentPin], position: newPos }
          }
          return newPins
        })
      }

      animationRef.current = requestAnimationFrame(animate)
    }

    animationRef.current = requestAnimationFrame(animate)

    return () => {
      if (animationRef.current) {
        cancelAnimationFrame(animationRef.current)
      }
    }
  }, [isActive, currentPin, difficulty, pinsState.length])

  const checkPinInTarget = (pin: Pin): boolean => {
    const halfZone = targetZoneSize / 2
    return pin.position >= pin.targetPosition - halfZone &&
           pin.position <= pin.targetPosition + halfZone
  }

  const handleKeyDown = useCallback((e: KeyboardEvent) => {
    if (!isActive || pinsState.length === 0) return

    if (e.code === 'KeyW' || e.code === 'ArrowUp') {
      e.preventDefault()
      moveDirectionRef.current = -1
    } else if (e.code === 'KeyS' || e.code === 'ArrowDown') {
      e.preventDefault()
      moveDirectionRef.current = 1
    } else if (e.code === 'Space') {
      e.preventDefault()

      const pin = pinsState[currentPin]
      if (!pin || pin.isLocked) return

      const isInTarget = checkPinInTarget(pin)

      if (isInTarget) {
        setFlash('success')
        setTimeout(() => setFlash(null), 200)

        const newPinsState = [...pinsState]
        newPinsState[currentPin] = { ...newPinsState[currentPin], isLocked: true }
        setPinsState(newPinsState)

        const allLocked = newPinsState.every(p => p.isLocked)

        if (allLocked) {
          setIsActive(false)
          setShowResult('success')
          setTimeout(() => onComplete(true), 1200)
        } else {
          const nextUnlocked = newPinsState.findIndex((p, i) => i > currentPin && !p.isLocked)
          if (nextUnlocked !== -1) {
            setCurrentPin(nextUnlocked)
          } else {
            const firstUnlocked = newPinsState.findIndex(p => !p.isLocked)
            if (firstUnlocked !== -1) {
              setCurrentPin(firstUnlocked)
            }
          }
        }
      } else {
        setShake(true)
        setFlash('error')
        setTimeout(() => {
          setShake(false)
          setFlash(null)
        }, 300)

        const newChances = chances - 1
        setChances(newChances)

        if (newChances <= 0) {
          setIsActive(false)
          setShowResult('fail')
          setTimeout(() => onComplete(false), 1200)
        }
      }
    } else if (e.code === 'KeyA' || e.code === 'ArrowLeft') {
      e.preventDefault()
      for (let i = currentPin - 1; i >= 0; i--) {
        if (!pinsState[i].isLocked) {
          setCurrentPin(i)
          break
        }
      }
    } else if (e.code === 'KeyD' || e.code === 'ArrowRight') {
      e.preventDefault()
      for (let i = currentPin + 1; i < pinsState.length; i++) {
        if (!pinsState[i].isLocked) {
          setCurrentPin(i)
          break
        }
      }
    } else if (e.code === 'Escape') {
      setIsActive(false)
      onComplete(false)
    }
  }, [isActive, pinsState, currentPin, chances, onComplete, targetZoneSize])

  const handleKeyUp = useCallback((e: KeyboardEvent) => {
    if (e.code === 'KeyW' || e.code === 'ArrowUp' || e.code === 'KeyS' || e.code === 'ArrowDown') {
      moveDirectionRef.current = 0
    }
  }, [])

  useEffect(() => {
    window.addEventListener('keydown', handleKeyDown)
    window.addEventListener('keyup', handleKeyUp)
    return () => {
      window.removeEventListener('keydown', handleKeyDown)
      window.removeEventListener('keyup', handleKeyUp)
    }
  }, [handleKeyDown, handleKeyUp])

  const lockedCount = pinsState.filter(p => p.isLocked).length

  return (
    <div className="fixed inset-0 flex items-end justify-center z-50 pb-28 pointer-events-none">
      <motion.div
        initial={{ scale: 0.9, opacity: 0, y: 20 }}
        animate={{
          scale: 1,
          opacity: 1,
          y: 0,
          x: shake ? [0, -8, 8, -8, 8, 0] : 0
        }}
        transition={{ duration: 0.3, ease: "easeOut" }}
        className="relative pointer-events-auto"
      >
        <div
          className="relative rounded-2xl p-5 shadow-2xl"
          style={{
            width: Math.max(300, 100 + pinCount * 52),
            background: 'linear-gradient(180deg, rgba(24,24,27,0.95) 0%, rgba(9,9,11,0.98) 100%)',
            border: '1px solid rgba(63,63,70,0.5)',
            boxShadow: flash === 'success'
              ? '0 0 40px rgba(34,197,94,0.3), inset 0 0 20px rgba(34,197,94,0.1)'
              : flash === 'error'
                ? '0 0 40px rgba(239,68,68,0.3), inset 0 0 20px rgba(239,68,68,0.1)'
                : '0 25px 50px -12px rgba(0,0,0,0.6)'
          }}
        >
          {/* Header */}
          <div className="flex items-center justify-between mb-4">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 bg-gradient-to-br from-cyan-500/30 to-blue-600/30 rounded-xl flex items-center justify-center border border-cyan-500/30">
                <svg className="w-4 h-4 text-cyan-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={2}>
                  <path strokeLinecap="round" strokeLinejoin="round" d="M15 7a2 2 0 012 2m4 0a6 6 0 01-7.743 5.743L11 17H9v2H7v2H4a1 1 0 01-1-1v-2.586a1 1 0 01.293-.707l5.964-5.964A6 6 0 1121 9z" />
                </svg>
              </div>
              <div>
                <span className="text-sm font-semibold text-white tracking-wide">{locale.lockpick?.title || 'Lockpick'}</span>
                <div className="text-[10px] text-zinc-500 font-medium">SECURITY BYPASS</div>
              </div>
            </div>

            <div className="flex items-center gap-3">
              <div className="flex gap-1.5">
                {Array.from({ length: initialChances }).map((_, i) => (
                  <motion.div
                    key={i}
                    animate={{
                      scale: i < chances ? 1 : 0.8,
                      opacity: i < chances ? 1 : 0.3
                    }}
                    className={`w-2.5 h-2.5 rounded-full transition-colors ${
                      i < chances
                        ? 'bg-gradient-to-br from-red-400 to-red-600 shadow-[0_0_8px_rgba(239,68,68,0.5)]'
                        : 'bg-zinc-700'
                    }`}
                  />
                ))}
              </div>
              <div className="px-2 py-1 bg-zinc-800/80 rounded-md border border-zinc-700/50">
                <span className="text-xs font-mono text-cyan-400">{lockedCount}</span>
                <span className="text-xs font-mono text-zinc-500">/{pinCount}</span>
              </div>
            </div>
          </div>

          {/* Progress bar */}
          <div className="flex gap-1 mb-4">
            {pinsState.map((pin, i) => (
              <div key={i} className="flex-1 h-1 rounded-full overflow-hidden bg-zinc-800/80">
                <motion.div
                  animate={{
                    width: pin.isLocked ? '100%' : i === currentPin ? '40%' : '0%',
                  }}
                  transition={{ duration: 0.3 }}
                  className={`h-full rounded-full ${
                    pin.isLocked
                      ? 'bg-gradient-to-r from-emerald-500 to-emerald-400'
                      : i === currentPin
                        ? 'bg-gradient-to-r from-cyan-500 to-cyan-400'
                        : 'bg-zinc-700'
                  }`}
                  style={{
                    boxShadow: pin.isLocked
                      ? '0 0 10px rgba(16,185,129,0.5)'
                      : i === currentPin
                        ? '0 0 10px rgba(6,182,212,0.5)'
                        : 'none'
                  }}
                />
              </div>
            ))}
          </div>

          {/* Lock mechanism */}
          <div className="relative rounded-xl p-4 mb-4" style={{
            background: 'linear-gradient(180deg, rgba(39,39,42,0.8) 0%, rgba(24,24,27,0.9) 100%)',
            border: '1px solid rgba(63,63,70,0.4)'
          }}>
            {/* Lock body decoration */}
            <div className="absolute top-2 left-1/2 -translate-x-1/2 w-16 h-1 rounded-full bg-gradient-to-r from-transparent via-zinc-600 to-transparent opacity-50" />

            <div className="flex justify-center gap-3">
              {pinsState.map((pin, i) => {
                const isInTarget = checkPinInTarget(pin)
                const isCurrent = i === currentPin

                return (
                  <div
                    key={i}
                    className="relative"
                    style={{ width: 44 }}
                  >
                    {/* Pin track */}
                    <div
                      className={`relative h-32 rounded-lg transition-all duration-200 overflow-hidden ${
                        isCurrent ? 'ring-2 ring-cyan-500/50' : ''
                      }`}
                      style={{
                        background: isCurrent
                          ? 'linear-gradient(180deg, rgba(39,39,42,1) 0%, rgba(24,24,27,1) 100%)'
                          : 'linear-gradient(180deg, rgba(30,30,32,1) 0%, rgba(20,20,22,1) 100%)',
                        border: `1px solid ${isCurrent ? 'rgba(6,182,212,0.3)' : 'rgba(63,63,70,0.3)'}`,
                        boxShadow: isCurrent ? 'inset 0 0 20px rgba(6,182,212,0.1)' : 'inset 0 2px 4px rgba(0,0,0,0.3)'
                      }}
                    >
                      {/* Target zone */}
                      <motion.div
                        className="absolute left-1 right-1 rounded-sm"
                        style={{
                          top: `${pin.targetPosition - targetZoneSize/2}%`,
                          height: `${targetZoneSize}%`,
                          background: 'linear-gradient(90deg, rgba(34,197,94,0.15) 0%, rgba(34,197,94,0.25) 50%, rgba(34,197,94,0.15) 100%)',
                          border: '1px solid rgba(34,197,94,0.4)',
                          boxShadow: 'inset 0 0 10px rgba(34,197,94,0.2)'
                        }}
                      >
                        <div className="absolute inset-x-0 top-0 h-px bg-gradient-to-r from-transparent via-emerald-400/60 to-transparent" />
                        <div className="absolute inset-x-0 bottom-0 h-px bg-gradient-to-r from-transparent via-emerald-400/60 to-transparent" />
                      </motion.div>

                      {/* Pin slider */}
                      <motion.div
                        className="absolute left-1.5 right-1.5 h-3 rounded-sm"
                        animate={{
                          top: `calc(${pin.position}% - 6px)`,
                        }}
                        transition={{ type: 'spring', stiffness: 400, damping: 35 }}
                        style={{
                          background: pin.isLocked
                            ? 'linear-gradient(180deg, #34d399 0%, #10b981 100%)'
                            : isInTarget
                              ? 'linear-gradient(180deg, #4ade80 0%, #22c55e 100%)'
                              : isCurrent
                                ? 'linear-gradient(180deg, #22d3ee 0%, #06b6d4 100%)'
                                : 'linear-gradient(180deg, #a1a1aa 0%, #71717a 100%)',
                          boxShadow: pin.isLocked
                            ? '0 0 15px rgba(16,185,129,0.6), 0 2px 4px rgba(0,0,0,0.3)'
                            : isInTarget
                              ? '0 0 12px rgba(34,197,94,0.5), 0 2px 4px rgba(0,0,0,0.3)'
                              : isCurrent
                                ? '0 0 12px rgba(6,182,212,0.5), 0 2px 4px rgba(0,0,0,0.3)'
                                : '0 2px 4px rgba(0,0,0,0.3)',
                          border: '1px solid rgba(255,255,255,0.2)'
                        }}
                      >
                        <div className="absolute inset-x-0 top-0 h-px bg-white/30 rounded-t-sm" />
                      </motion.div>
                    </div>

                    {/* Pin number / Locked indicator */}
                    <div className="mt-2 flex justify-center">
                      {pin.isLocked ? (
                        <motion.div
                          initial={{ scale: 0 }}
                          animate={{ scale: 1 }}
                          className="w-5 h-5 bg-gradient-to-br from-emerald-500 to-emerald-600 rounded-full flex items-center justify-center shadow-[0_0_10px_rgba(16,185,129,0.5)]"
                        >
                          <svg className="w-3 h-3 text-white" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={3}>
                            <path strokeLinecap="round" strokeLinejoin="round" d="M5 13l4 4L19 7" />
                          </svg>
                        </motion.div>
                      ) : (
                        <span className={`text-xs font-mono ${isCurrent ? 'text-cyan-400' : 'text-zinc-600'}`}>
                          {i + 1}
                        </span>
                      )}
                    </div>
                  </div>
                )
              })}
            </div>
          </div>

          {/* Controls hint */}
          <div className="flex items-center justify-center gap-4 text-[11px]">
            <div className="flex items-center gap-1.5 text-zinc-400">
              <div className="flex gap-0.5">
                <kbd className="px-1.5 py-0.5 bg-zinc-800 rounded border border-zinc-700 text-[10px] font-mono text-zinc-300">W</kbd>
                <kbd className="px-1.5 py-0.5 bg-zinc-800 rounded border border-zinc-700 text-[10px] font-mono text-zinc-300">S</kbd>
              </div>
              <span>{locale.lockpick?.movePin || 'Move'}</span>
            </div>
            <div className="w-px h-3 bg-zinc-700" />
            <div className="flex items-center gap-1.5 text-zinc-400">
              <kbd className="px-2 py-0.5 bg-zinc-800 rounded border border-zinc-700 text-[10px] font-mono text-zinc-300">SPACE</kbd>
              <span>{locale.lockpick?.setPin || 'Lock'}</span>
            </div>
            <div className="w-px h-3 bg-zinc-700" />
            <div className="flex items-center gap-1.5 text-zinc-400">
              <kbd className="px-1.5 py-0.5 bg-zinc-800 rounded border border-zinc-700 text-[10px] font-mono text-red-400">ESC</kbd>
              <span>Cancel</span>
            </div>
          </div>

          {/* Result overlay */}
          <AnimatePresence>
            {showResult && (
              <motion.div
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
                className="absolute inset-0 flex items-center justify-center rounded-2xl backdrop-blur-sm"
                style={{
                  background: showResult === 'success'
                    ? 'linear-gradient(180deg, rgba(16,185,129,0.1) 0%, rgba(9,9,11,0.98) 100%)'
                    : 'linear-gradient(180deg, rgba(239,68,68,0.1) 0%, rgba(9,9,11,0.98) 100%)'
                }}
              >
                {showResult === 'success' ? (
                  <motion.div
                    initial={{ scale: 0.5, opacity: 0 }}
                    animate={{ scale: 1, opacity: 1 }}
                    className="flex flex-col items-center gap-3"
                  >
                    <motion.div
                      className="w-14 h-14 bg-gradient-to-br from-emerald-500/30 to-emerald-600/30 rounded-2xl flex items-center justify-center border border-emerald-500/40"
                      animate={{
                        boxShadow: ['0 0 20px rgba(16,185,129,0.3)', '0 0 40px rgba(16,185,129,0.5)', '0 0 20px rgba(16,185,129,0.3)']
                      }}
                      transition={{ duration: 1, repeat: Infinity }}
                    >
                      <svg className="w-7 h-7 text-emerald-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={2.5}>
                        <path strokeLinecap="round" strokeLinejoin="round" d="M8 11V7a4 4 0 118 0m-4 8v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2z" />
                      </svg>
                    </motion.div>
                    <span className="text-emerald-400 font-semibold text-base tracking-wide">{locale.lockpick?.success || 'Unlocked!'}</span>
                  </motion.div>
                ) : (
                  <motion.div
                    initial={{ scale: 0.5, opacity: 0 }}
                    animate={{ scale: 1, opacity: 1 }}
                    className="flex flex-col items-center gap-3"
                  >
                    <motion.div
                      className="w-14 h-14 bg-gradient-to-br from-red-500/30 to-red-600/30 rounded-2xl flex items-center justify-center border border-red-500/40"
                      animate={{ rotate: [0, -5, 5, -5, 5, 0] }}
                      transition={{ duration: 0.5 }}
                    >
                      <svg className="w-7 h-7 text-red-400" fill="none" viewBox="0 0 24 24" stroke="currentColor" strokeWidth={2.5}>
                        <path strokeLinecap="round" strokeLinejoin="round" d="M12 15v2m-6 4h12a2 2 0 002-2v-6a2 2 0 00-2-2H6a2 2 0 00-2 2v6a2 2 0 002 2zm10-10V7a4 4 0 00-8 0v4h8z" />
                      </svg>
                    </motion.div>
                    <span className="text-red-400 font-semibold text-base tracking-wide">{locale.lockpick?.failed || 'Lock Jammed!'}</span>
                  </motion.div>
                )}
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </motion.div>
    </div>
  )
}

export default LockpickMinigame
