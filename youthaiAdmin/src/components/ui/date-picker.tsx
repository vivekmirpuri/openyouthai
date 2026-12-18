
'use client';

import * as React from 'react';
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select';
import { es } from 'date-fns/locale';
import { getDaysInMonth, isValid } from 'date-fns';

interface DatePickerProps {
  date?: Date;
  onDateChange: (date?: Date) => void;
}

export function DatePicker({ date, onDateChange }: DatePickerProps) {
  const [selectedYear, setSelectedYear] = React.useState<number | undefined>(
    date?.getFullYear()
  );
  const [selectedMonth, setSelectedMonth] = React.useState<number | undefined>(
    date?.getMonth()
  );
  const [selectedDay, setSelectedDay] = React.useState<number | undefined>(
    date?.getDate()
  );

  const years = React.useMemo(() => {
    const currentYear = new Date().getFullYear();
    const startYear = currentYear - 100;
    const endYear = currentYear - 16;
    return Array.from({ length: endYear - startYear + 1 }, (_, i) => endYear - i);
  }, []);

  const months = React.useMemo(() => {
    return Array.from({ length: 12 }, (_, i) => ({
      value: i,
      label: es.localize?.month(i, { width: 'long' }),
    }));
  }, []);

  const daysInMonth = React.useMemo(() => {
    if (selectedYear !== undefined && selectedMonth !== undefined) {
      return getDaysInMonth(new Date(selectedYear, selectedMonth));
    }
    return 31;
  }, [selectedYear, selectedMonth]);
  
  const days = Array.from({ length: daysInMonth }, (_, i) => i + 1);

  const handleDateChange = () => {
    if (
      selectedYear !== undefined &&
      selectedMonth !== undefined &&
      selectedDay !== undefined
    ) {
      const newDate = new Date(selectedYear, selectedMonth, selectedDay);
      if (isValid(newDate)) {
        const today = new Date();
        const sixteenYearsAgo = new Date(today.getFullYear() - 16, today.getMonth(), today.getDate());
        if(newDate <= sixteenYearsAgo) {
            onDateChange(newDate);
        } else {
            onDateChange(undefined);
        }
      } else {
        onDateChange(undefined);
      }
    } else {
      onDateChange(undefined);
    }
  };
  
  React.useEffect(() => {
    if (selectedDay && selectedDay > daysInMonth) {
      setSelectedDay(daysInMonth);
    }
  }, [daysInMonth, selectedDay]);

  return (
    <div className="flex gap-2" onBlur={handleDateChange}>
      <Select
        onValueChange={(value) => setSelectedDay(Number(value))}
        value={selectedDay?.toString()}
      >
        <SelectTrigger>
          <SelectValue placeholder="Día" />
        </SelectTrigger>
        <SelectContent>
          {days.map((day) => (
            <SelectItem key={day} value={day.toString()}>
              {day}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>
      <Select
         onValueChange={(value) => setSelectedMonth(Number(value))}
         value={selectedMonth?.toString()}
      >
        <SelectTrigger>
          <SelectValue placeholder="Mes" />
        </SelectTrigger>
        <SelectContent>
          {months.map((month) => (
            <SelectItem key={month.value} value={month.value.toString()}>
              {month.label}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>
      <Select
        onValueChange={(value) => setSelectedYear(Number(value))}
        value={selectedYear?.toString()}
      >
        <SelectTrigger>
          <SelectValue placeholder="Año" />
        </SelectTrigger>
        <SelectContent>
          {years.map((year) => (
            <SelectItem key={year} value={year.toString()}>
              {year}
            </SelectItem>
          ))}
        </SelectContent>
      </Select>
    </div>
  );
}
