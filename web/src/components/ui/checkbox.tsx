import * as React from "react"
import * as CheckboxPrimitive from "@radix-ui/react-checkbox"
import { Check } from "lucide-react"

import { cn } from "../../lib/utils"

interface CheckboxProps extends React.ComponentPropsWithoutRef<typeof CheckboxPrimitive.Root> {
  primaryColor?: string;
  secondaryColor?: string;
}

const hexToRgb = (hex: string) => {
  const result = /^#?([a-f\d]{2})([a-f\d]{2})([a-f\d]{2})$/i.exec(hex);
  return result ? `${parseInt(result[1], 16)}, ${parseInt(result[2], 16)}, ${parseInt(result[3], 16)}` : '190, 238, 17';
};

const Checkbox = React.forwardRef<
  React.ElementRef<typeof CheckboxPrimitive.Root>,
  CheckboxProps
>(({ className, style, primaryColor = '#BEEE11', secondaryColor = '#6D880A', ...props }, ref) => {
  const [isChecked, setIsChecked] = React.useState(props.checked || props.defaultChecked || false);

  React.useEffect(() => {
    if (props.checked !== undefined) {
      setIsChecked(props.checked);
    }
  }, [props.checked]);

  return (
    <CheckboxPrimitive.Root
      ref={ref}
      className={cn(
        "grid place-content-center peer h-4 w-4 shrink-0 rounded-sm border border-[#d9d9d90f] bg-[#3b3b3d4c] shadow-[0px_4px_8px_#00000026] focus-visible:outline-none focus-visible:ring-0 disabled:cursor-not-allowed disabled:opacity-50",
        className
      )}
      style={{
        ...style,
        background: isChecked ? `linear-gradient(152.92deg, ${primaryColor} 16.92%, ${secondaryColor} 163.82%)` : undefined,
        borderColor: isChecked ? primaryColor : undefined,
        boxShadow: isChecked ? `0px 4px 8px #00000026, 0px 4px 8px rgba(${hexToRgb(primaryColor)}, 0.15)` : '0px 4px 8px #00000026'
      }}
      onCheckedChange={(checked) => {
        setIsChecked(checked === true);
        props.onCheckedChange?.(checked);
      }}
      {...props}
    >
      <CheckboxPrimitive.Indicator
        className={cn("grid place-content-center")}
      >
        <Check className="h-3 w-3 stroke-[#1C1C1C] stroke-[2.5]" />
      </CheckboxPrimitive.Indicator>
    </CheckboxPrimitive.Root>
  )
})
Checkbox.displayName = CheckboxPrimitive.Root.displayName

export { Checkbox }
