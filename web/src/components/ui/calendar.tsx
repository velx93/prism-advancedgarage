import * as React from "react"
import { ChevronLeft, ChevronRight } from "lucide-react"
import { motion } from "framer-motion"
import { cn } from "../../lib/utils"

interface CalendarProps {
  selected?: Date
  onSelect?: (date: Date) => void
  minDate?: Date
  className?: string
}

export function Calendar({ selected, onSelect, minDate, className }: CalendarProps) {
  const [currentMonth, setCurrentMonth] = React.useState(selected || new Date())

  const monthNames = [
    "January", "February", "March", "April", "May", "June",
    "July", "August", "September", "October", "November", "December"
  ]

  const daysInMonth = (date: Date) => {
    return new Date(date.getFullYear(), date.getMonth() + 1, 0).getDate()
  }

  const firstDayOfMonth = (date: Date) => {
    return new Date(date.getFullYear(), date.getMonth(), 1).getDay()
  }

  const isDateDisabled = (date: Date) => {
    if (!minDate) return false
    const compareDate = new Date(date.getFullYear(), date.getMonth(), date.getDate())
    const compareMin = new Date(minDate.getFullYear(), minDate.getMonth(), minDate.getDate())
    return compareDate < compareMin
  }

  const isSameDay = (date1: Date | undefined, date2: Date) => {
    if (!date1) return false
    return (
      date1.getDate() === date2.getDate() &&
      date1.getMonth() === date2.getMonth() &&
      date1.getFullYear() === date2.getFullYear()
    )
  }

  const handlePrevMonth = () => {
    setCurrentMonth(new Date(currentMonth.getFullYear(), currentMonth.getMonth() - 1))
  }

  const handleNextMonth = () => {
    setCurrentMonth(new Date(currentMonth.getFullYear(), currentMonth.getMonth() + 1))
  }

  const handleDateClick = (day: number) => {
    const clickedDate = new Date(currentMonth.getFullYear(), currentMonth.getMonth(), day)
    if (!isDateDisabled(clickedDate)) {
      onSelect?.(clickedDate)
    }
  }

  const renderCalendar = () => {
    const days = []
    const totalDays = daysInMonth(currentMonth)
    const firstDay = firstDayOfMonth(currentMonth)

    // Empty cells for days before the first day of month
    for (let i = 0; i < firstDay; i++) {
      days.push(<div key={`empty-${i}`} className="h-8 w-8" />)
    }

    // Days of the month
    for (let day = 1; day <= totalDays; day++) {
      const date = new Date(currentMonth.getFullYear(), currentMonth.getMonth(), day)
      const disabled = isDateDisabled(date)
      const isSelected = isSameDay(selected, date)

      days.push(
        <motion.button
          key={day}
          onClick={() => handleDateClick(day)}
          disabled={disabled}
          whileHover={!disabled ? { scale: 1.05 } : {}}
          whileTap={!disabled ? { scale: 0.95 } : {}}
          transition={{ duration: 0.12, ease: "easeInOut" }}
          className={cn(
            "h-8 w-8 rounded text-[13px] font-medium transition-colors",
            "hover:bg-[#3b3b3d4c] focus:outline-none focus:ring-0",
            disabled && "text-[#4a4a4a] cursor-not-allowed hover:bg-transparent",
            !disabled && !isSelected && "text-[#dddddd]",
            isSelected && "bg-[#BEEE11] text-[#1C1C1C] font-semibold hover:bg-[#BEEE11]"
          )}
          style={{ fontFamily: 'Gilroy-Medium' }}
        >
          {day}
        </motion.button>
      )
    }

    return days
  }

  return (
    <div
      className={cn(
        "w-full bg-[#151419] rounded-[5px] border-[0.8px] border-[#beee11] shadow-[0px_4px_8px_#00000026] p-3",
        className
      )}
      style={{
        background: 'linear-gradient(0deg, rgba(21, 20, 25, 0.98), rgba(21, 20, 25, 0.98)), linear-gradient(0deg, rgba(14, 8, 29, 0.98), rgba(14, 8, 29, 0.98))'
      }}
    >
      {/* Header */}
      <div className="flex items-center justify-between mb-3">
        <motion.button
          onClick={handlePrevMonth}
          whileHover={{ scale: 1.1 }}
          whileTap={{ scale: 0.95 }}
          transition={{ duration: 0.15, ease: "easeInOut" }}
          className="h-7 w-7 flex items-center justify-center rounded hover:bg-[#2a2a2c] focus:outline-none focus:ring-0 transition-colors"
        >
          <ChevronLeft className="h-4 w-4 text-[#dddddd]" />
        </motion.button>

        <div className="text-[13px] font-semibold text-[#dddddd]" style={{ fontFamily: 'Gilroy-SemiBold' }}>
          {monthNames[currentMonth.getMonth()]} {currentMonth.getFullYear()}
        </div>

        <motion.button
          onClick={handleNextMonth}
          whileHover={{ scale: 1.1 }}
          whileTap={{ scale: 0.95 }}
          transition={{ duration: 0.15, ease: "easeInOut" }}
          className="h-7 w-7 flex items-center justify-center rounded hover:bg-[#2a2a2c] focus:outline-none focus:ring-0 transition-colors"
        >
          <ChevronRight className="h-4 w-4 text-[#dddddd]" />
        </motion.button>
      </div>

      {/* Weekday headers */}
      <div className="grid grid-cols-7 gap-1 mb-2">
        {['Su', 'Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa'].map((day) => (
          <div
            key={day}
            className="h-8 w-8 flex items-center justify-center text-[11px] font-medium text-[#919191]"
            style={{ fontFamily: 'Gilroy-Medium' }}
          >
            {day}
          </div>
        ))}
      </div>

      {/* Calendar grid */}
      <div className="grid grid-cols-7 gap-1">
        {renderCalendar()}
      </div>
    </div>
  )
}
