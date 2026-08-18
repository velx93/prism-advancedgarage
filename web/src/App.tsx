import { useState, useRef, useCallback } from 'react'
import GarageMain from './page/GarageMain'
import ImpoundMenuPage from './page/ImpoundMain'
import HotwireMinigame from './page/HotwireMinigame'
import LockpickMinigame from './page/LockpickMinigame'
import ShellVehicleInfo from './page/ShellVehicleInfo'
import ParkingGarage from './page/ParkingGarage'
import './App.css'
import {useNuiEvent} from './lib/useNuiEvent'
import { fetchNui } from './lib/fetchNui'
import { LocaleProvider } from './lib/LocaleContext'
import type { Locale } from './lib/LocaleContext'

const soundCache: { [key: string]: HTMLAudioElement } = {}

interface HotwireStage {
  seconds: number
  size: number
  chances: number
}

interface ImpoundData {
  plate: string
  vehicleNetId: number
  locations: { key: string; label: string }[]
  defaultCost: number
}

interface ShellVehicleData {
  vehicle: any
  garageKey: string
  vehicleImageLocation: string
}

interface ParkingGarageData {
  locationKey: string
  locationLabel: string
  spots: any[]
  pricing: any
  currentVehicle: any
  mySpots: any[]
  myParkedVehicles: any[]
}

function App() {
  const [ isGarageOpen , setIsGarageOpen ] = useState(false)
  const [ isImpoundMenuOpen , setIsImpoundMenuOpen ] = useState(false)
  const [garageData, setGarageData] = useState<any>(null)
  const [impoundData, setImpoundData] = useState<ImpoundData | null>(null)
  const [isHotwireOpen, setIsHotwireOpen] = useState(false)
  const [hotwireStages, setHotwireStages] = useState<HotwireStage[]>([])
  const [isLockpickOpen, setIsLockpickOpen] = useState(false)
  const [lockpickData, setLockpickData] = useState<{ pins: number; difficulty: number; chances: number } | null>(null)
  const [shellVehicleInfo, setShellVehicleInfo] = useState<ShellVehicleData | null>(null)
  const [isShellVehicleInfoVisible, setIsShellVehicleInfoVisible] = useState(false)
  const [isParkingGarageOpen, setIsParkingGarageOpen] = useState(false)
  const [parkingGarageData, setParkingGarageData] = useState<ParkingGarageData | null>(null)
  const [themeSettings, setThemeSettings] = useState<any>(null)
  const [locale, setLocale] = useState<Partial<Locale> | undefined>(undefined)

  useNuiEvent('openGarage', (data:any) => {
    setIsGarageOpen(true)
    setThemeSettings(data.themeSettings)
    setLocale(data.locale)
    setGarageData(data)
  })

  useNuiEvent('closeGarage', () => {
    setIsGarageOpen(false)
    setGarageData(null)
  })

  useNuiEvent('openImpound', (data: ImpoundData & { themeSettings: any; locale?: Partial<Locale> }) => {
    setImpoundData(data)
    setThemeSettings(data.themeSettings)
    if (data.locale) setLocale(data.locale)
    setIsImpoundMenuOpen(true)
  })

  useNuiEvent('openHotwire', (data: { stages: HotwireStage[] }) => {
    setHotwireStages(data.stages)
    setIsHotwireOpen(true)
  })

  useNuiEvent('openLockpick', (data: { pins: number; difficulty: number; chances: number }) => {
    setLockpickData(data)
    setIsLockpickOpen(true)
  })

  useNuiEvent('showShellVehicleInfo', (data: ShellVehicleData & { themeSettings: any; locale?: Partial<Locale> }) => {
    setShellVehicleInfo(data)
    setThemeSettings(data.themeSettings)
    if (data.locale) setLocale(data.locale)
    setIsShellVehicleInfoVisible(true)
  })

  useNuiEvent('hideShellVehicleInfo', () => {
    setIsShellVehicleInfoVisible(false)
  })

  useNuiEvent('openParkingGarage', (data: ParkingGarageData & { themeSettings: any; locale?: Partial<Locale> }) => {
    setParkingGarageData(data)
    setThemeSettings(data.themeSettings)
    if (data.locale) setLocale(data.locale)
    setIsParkingGarageOpen(true)
  })

  useNuiEvent('playSound', (data: { sound: string; volume?: number }) => {
    const { sound, volume = 0.5 } = data
    const soundPath = `./sounds/${sound}`

    try {
      let audio = soundCache[soundPath]

      if (!audio) {
        audio = new Audio(soundPath)
        soundCache[soundPath] = audio
      }

      audio.currentTime = 0
      audio.volume = Math.max(0, Math.min(1, volume))
      audio.play().catch(err => console.log('Sound play error:', err))
    } catch (err) {
      console.log('Sound error:', err)
    }
  })

  const closeGarage = () => {
    fetchNui('closeGarage', {})
    setIsGarageOpen(false)
    setGarageData(null)
  }

  const closeImpound = () => {
    fetchNui('closeImpound', {})
    setIsImpoundMenuOpen(false)
    setImpoundData(null)
  }

  const handleHotwireComplete = (success: boolean) => {
    fetchNui('hotwireResult', { success })
    setIsHotwireOpen(false)
  }

  const handleLockpickComplete = (success: boolean) => {
    fetchNui('lockpickResult', { success })
    setIsLockpickOpen(false)
    setLockpickData(null)
  }

  const closeParkingGarage = () => {
    fetchNui('closeParkingGarage', {})
    setIsParkingGarageOpen(false)
    setParkingGarageData(null)
  }

  return (
    <LocaleProvider locale={locale}>
      <div className="w-full h-full dark">
        { isGarageOpen && <GarageMain data={garageData} closeGarage={closeGarage} themeSettings={themeSettings} /> }
        { isImpoundMenuOpen && impoundData && <ImpoundMenuPage data={impoundData} closeImpound={closeImpound} themeSettings={themeSettings} /> }
        { isHotwireOpen && <HotwireMinigame stages={hotwireStages} onComplete={handleHotwireComplete} /> }
        { isLockpickOpen && lockpickData && <LockpickMinigame pins={lockpickData.pins} difficulty={lockpickData.difficulty} chances={lockpickData.chances} onComplete={handleLockpickComplete} /> }
        { isParkingGarageOpen && parkingGarageData && <ParkingGarage data={parkingGarageData} closeParkingGarage={closeParkingGarage} themeSettings={themeSettings} /> }
        <ShellVehicleInfo
          vehicle={shellVehicleInfo?.vehicle || null}
          vehicleImageLocation={shellVehicleInfo?.vehicleImageLocation || 'https://docs.fivem.net/vehicles'}
          isVisible={isShellVehicleInfoVisible}
          themeSettings={themeSettings}
        />
      </div>
    </LocaleProvider>
  )
}

export default App
