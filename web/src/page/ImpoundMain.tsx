import { Label } from "../components/ui/label";
import { Input } from "../components/ui/input";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "../components/ui/select";
import { Textarea } from "../components/ui/textarea";
import { Button } from "../components/ui/button";
import { Checkbox } from "../components/ui/checkbox";
import { Calendar } from "../components/ui/calendar";
import { Popover, PopoverContent, PopoverTrigger } from "../components/ui/popover";
import { useState, useEffect } from "react";
import { format } from "date-fns";
import { cn } from "../lib/utils";
import { motion } from "framer-motion";
import { fetchNui } from "../lib/fetchNui";
import { useLocale } from "../lib/LocaleContext";

interface ImpoundLocation {
    key: string;
    label: string;
}

interface ImpoundData {
    plate: string;
    vehicleNetId: number;
    locations: ImpoundLocation[];
    defaultCost: number;
    vehicleGarageType?: string;
}

interface ImpoundMenuPageProps {
    data: ImpoundData;
    closeImpound: () => void;
    themeSettings: any;
}

const hexToRgb = (hex: string) => {
    const result = /^#?([a-f\d]{2})([a-f\d]{2})([a-f\d]{2})$/i.exec(hex);
    return result ? `${parseInt(result[1], 16)}, ${parseInt(result[2], 16)}, ${parseInt(result[3], 16)}` : '190, 238, 17';
};

const ImpoundMenuPage = ({ data, closeImpound, themeSettings }: ImpoundMenuPageProps) => {
    const locale = useLocale();
    const [plate, setPlate] = useState(data?.plate || "");
    const [impoundLocation, setImpoundLocation] = useState<string>("");
    const [reason, setReason] = useState("");
    const [retrievable, setRetrievable] = useState(true);
    const [impoundTime, setImpoundTime] = useState("available-immediately");
    const [customDate, setCustomDate] = useState<Date>();
    const [cost, setCost] = useState(data?.defaultCost?.toString() || "250");

    useEffect(() => {
        if (data?.plate) {
            setPlate(data.plate);
        }
        if (data?.locations && data.locations.length > 0) {
            setImpoundLocation(data.locations[0].key);
        }
        if (data?.defaultCost) {
            setCost(data.defaultCost.toString());
        }
    }, [data]);

    useEffect(() => {
        const handleKeyDown = (e: KeyboardEvent) => {
            if (e.key === "Escape") {
                closeImpound();
            }
        };
        window.addEventListener("keydown", handleKeyDown);
        return () => window.removeEventListener("keydown", handleKeyDown);
    }, [closeImpound]);

    const impoundTimeOptions = [
        { value: "available-immediately", label: locale.impound.availableImmediately },
        { value: "1-day", label: locale.impound.oneDay },
        { value: "2-day", label: locale.impound.twoDays },
        { value: "3-day", label: locale.impound.threeDays },
        { value: "4-day", label: locale.impound.fourDays },
        { value: "5-day", label: locale.impound.fiveDays },
        { value: "6-day", label: locale.impound.sixDays },
        { value: "7-day", label: locale.impound.sevenDays },
        { value: "custom-date", label: locale.impound.customDate },
    ];

    const calculateReleaseTime = (): number => {
        const now = Date.now();

        if (impoundTime === "available-immediately") {
            return now;
        }

        if (impoundTime === "custom-date" && customDate) {
            return customDate.getTime();
        }

        const days = parseInt(impoundTime.split("-")[0]);
        if (!isNaN(days)) {
            return now + (days * 24 * 60 * 60 * 1000);
        }

        return now;
    };

    const handleImpound = () => {
        if (!plate.trim()) {
            return;
        }

        const impoundData = {
            plate: plate.trim(),
            vehicleNetId: data?.vehicleNetId,
            location: impoundLocation,
            reason: reason.trim(),
            retrievable: retrievable,
            releaseTime: calculateReleaseTime(),
            cost: parseInt(cost) || 0,
            vehicleGarageType: data?.vehicleGarageType || 'car',
        };

        fetchNui("impoundVehicle", impoundData);
        closeImpound();
    };

    const impoundLocations = data?.locations || [];

    return (
        <div className="fixed inset-0 flex items-center justify-center">
            <motion.div
                initial={{ opacity: 0, scale: 0.95 }}
                animate={{ opacity: 1, scale: 1 }}
                exit={{ opacity: 0, scale: 0.95 }}
                transition={{ duration: 0.4, ease: [0.16, 1, 0.3, 1] }}
                className="flex flex-col w-[530px] py-[20px] rounded-[7.2px] gap-[30px]"
                style={{
                    background: `linear-gradient(0deg, rgba(21, 20, 25, 0.8), rgba(21, 20, 25, 0.8)),
                                linear-gradient(0deg, rgba(14, 8, 29, 0.9), rgba(14, 8, 29, 0.9))`
                }}
            >
                <div className="flex flex-col items-start gap-[15px] pt-0 pb-2.5 px-0 w-full">
                    <div className="flex flex-col items-center justify-center gap-2.5 w-full">
                        <div className="flex flex-col items-start gap-2.5 px-5 py-0 w-full">
                            <h1 className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-SemiBold',Helvetica] font-semibold text-[#dddddde6] text-[19px] tracking-[-0.38px] leading-normal">
                                {locale.impound.title}
                            </h1>
                        </div>
                        <div className="w-full h-px bg-[#d9d9d91a]" />
                    </div>

                    <div className="flex flex-col items-start gap-[17px] w-full overflow-y-auto">
                        <motion.div
                            initial={{ opacity: 0, x: -20 }}
                            animate={{ opacity: 1, x: 0 }}
                            transition={{ duration: 0.3, ease: "easeOut", delay: 0.2 }}
                            className="flex flex-col items-start gap-1.5 px-5 py-0 w-full"
                        >
                            <Label className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#dddddd] text-xs tracking-[-0.24px] leading-normal">
                                {locale.impound.vehiclePlate}
                            </Label>

                            <Input
                                value={plate}
                                readOnly
                                disabled
                                placeholder={locale.impound.vehiclePlate}
                                className="h-[35px] w-full bg-[#3b3b3d4c] rounded-[5px] border-[0.8px] border-solid border-[#d9d9d90f] shadow-[0px_4px_8px_#00000026] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#dddddd] text-[13px] tracking-[-0.26px] px-[11px] cursor-not-allowed opacity-70"
                            />
                        </motion.div>

                        <motion.div
                            initial={{ opacity: 0, x: -20 }}
                            animate={{ opacity: 1, x: 0 }}
                            transition={{ duration: 0.3, ease: "easeOut", delay: 0.3 }}
                            className="flex flex-col items-start gap-1.5 px-5 py-0 w-full"
                        >
                            <Label className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#dddddd] text-xs tracking-[-0.24px] leading-normal">
                                {locale.impound.impoundLocation}
                            </Label>

                            <Select value={impoundLocation} onValueChange={setImpoundLocation}>
                                <SelectTrigger className="h-[35px] w-full bg-[#3b3b3d4c] rounded-[5px] border-[0.8px] border-solid border-[#d9d9d90f] shadow-[0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#919191] text-[13px] tracking-[-0.26px] px-[11px] focus:outline-none focus:ring-0 focus:ring-offset-0">
                                    <SelectValue placeholder={locale.impound.selectLocation} />
                                </SelectTrigger>
                                <SelectContent
                                    className="bg-[#151419] border-[#d9d9d90f] rounded-[5px]"
                                    style={{
                                        background: 'linear-gradient(0deg, rgba(21, 20, 25, 0.95), rgba(21, 20, 25, 0.95)), linear-gradient(0deg, rgba(14, 8, 29, 0.95), rgba(14, 8, 29, 0.95))'
                                    }}
                                >
                                    {impoundLocations.map((location) => (
                                        <SelectItem
                                            key={location.key}
                                            value={location.key}
                                            className="text-[#dddddd] hover:bg-[#3b3b3d4c] hover:text-white focus:bg-[#3b3b3d4c] focus:text-white text-[13px]"
                                            style={{ fontFamily: 'Gilroy-Medium' }}
                                        >
                                            {location.label}
                                        </SelectItem>
                                    ))}
                                </SelectContent>
                            </Select>
                        </motion.div>

                        <motion.div
                            initial={{ opacity: 0, x: -20 }}
                            animate={{ opacity: 1, x: 0 }}
                            transition={{ duration: 0.3, ease: "easeOut", delay: 0.4 }}
                            className="flex flex-col items-start gap-1.5 px-5 py-0 w-full"
                        >
                            <Label className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#dddddd] text-xs tracking-[-0.24px] leading-normal">
                                {locale.impound.reason}
                            </Label>

                            <div className="relative w-full">
                                <Textarea
                                    value={reason}
                                    onChange={(e) => setReason(e.target.value)}
                                    placeholder={locale.impound.reasonPlaceholder}
                                    className="h-20 w-full bg-[#3b3b3d4c] rounded-[5px] border-[1.2px] border-solid border-[#d9d9d90f] focus:border-[#beee1159] shadow-[0px_4px_8px_#00000026] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#dddddd] text-[13px] tracking-[-0.26px] pl-[11px] pr-1.5 pt-2.5 pb-1.5 resize-none focus:outline-none focus:ring-0 focus:ring-offset-0"
                                />
                            </div>

                            <div className="inline-flex items-center gap-2.5">
                                <Checkbox
                                    id="retrievable"
                                    checked={retrievable}
                                    onCheckedChange={(checked) => setRetrievable(checked as boolean)}
                                    className="w-[18px] h-[18px] bg-[#3b3b3d4c] rounded-[3px] border-[#d9d9d90f]"
                                    primaryColor={themeSettings?.primaryColor}
                                    secondaryColor={themeSettings?.secondaryColor}
                                />
                                <Label
                                    htmlFor="retrievable"
                                    className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium-Medium',Helvetica] font-medium text-[#dddddd80] text-xs tracking-[-0.24px] leading-normal cursor-pointer"
                                >
                                    {locale.impound.retrievableByOwner}
                                </Label>
                            </div>
                        </motion.div>

                        <motion.div
                            initial={{ opacity: 0, x: -20 }}
                            animate={{ opacity: 1, x: 0 }}
                            transition={{ duration: 0.3, ease: "easeOut", delay: 0.5 }}
                            className="flex flex-col items-start gap-1.5 px-5 py-0 w-full"
                        >
                            <Label className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#dddddd] text-xs tracking-[-0.24px] leading-normal">
                                {locale.impound.impoundTime}
                            </Label>

                            <Select value={impoundTime} onValueChange={setImpoundTime}>
                                <SelectTrigger className="h-[35px] w-full bg-[#3b3b3d4c] rounded-[5px] border-[0.8px] border-solid border-[#d9d9d90f] shadow-[0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#919191] text-[13px] tracking-[-0.26px] px-[11px] focus:outline-none focus:ring-0 focus:ring-offset-0">
                                    <SelectValue />
                                </SelectTrigger>
                                <SelectContent
                                    className="bg-[#151419] border-[#d9d9d90f] rounded-[5px]"
                                    style={{
                                        background: 'linear-gradient(0deg, rgba(21, 20, 25, 0.95), rgba(21, 20, 25, 0.95)), linear-gradient(0deg, rgba(14, 8, 29, 0.95), rgba(14, 8, 29, 0.95))'
                                    }}
                                >
                                    {impoundTimeOptions.map((option) => (
                                        <SelectItem
                                            key={option.value}
                                            value={option.value}
                                            className="text-[#dddddd] hover:bg-[#3b3b3d4c] hover:text-white focus:bg-[#3b3b3d4c] focus:text-white text-[13px]"
                                            style={{ fontFamily: 'Gilroy-Medium' }}
                                        >
                                            {option.label}
                                        </SelectItem>
                                    ))}
                                </SelectContent>
                            </Select>

                            {impoundTime === "custom-date" && (
                                <div className="w-full mt-2">
                                    <Popover>
                                        <PopoverTrigger asChild>
                                            <button
                                                className={cn(
                                                    "h-[35px] w-full bg-[#3b3b3d4c] rounded-[5px] border-[0.8px] border-solid border-[#d9d9d90f] shadow-[0px_4px_8px_#00000026] font-medium text-[13px] tracking-[-0.26px] px-[11px] text-left focus:outline-none focus:ring-0",
                                                    !customDate && "text-[#919191]",
                                                    customDate && "text-[#dddddd]"
                                                )}
                                                style={{ fontFamily: 'Gilroy-Medium' }}
                                            >
                                                {customDate ? format(customDate, "PPP") : locale.impound.pickDate}
                                            </button>
                                        </PopoverTrigger>
                                        <PopoverContent className="w-auto p-0 bg-[#151419] border-[#d9d9d90f]" align="start">
                                            <Calendar
                                                selected={customDate}
                                                onSelect={setCustomDate}
                                                minDate={new Date()}
                                            />
                                        </PopoverContent>
                                    </Popover>
                                </div>
                            )}
                        </motion.div>

                        <motion.div
                            initial={{ opacity: 0, x: -20 }}
                            animate={{ opacity: 1, x: 0 }}
                            transition={{ duration: 0.3, ease: "easeOut", delay: 0.6 }}
                            className="flex flex-col items-start gap-1.5 px-5 py-0 w-full"
                        >
                            <Label className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#dddddd] text-xs tracking-[-0.24px] leading-normal">
                                {locale.impound.cost}
                            </Label>

                            <div className="flex items-start w-full">
                                <div className="inline-flex h-[35px] items-center px-[11px] py-2.5 bg-[#3b3b3d99] rounded-[5px_0px_0px_5px] border-[0.8px] border-solid border-[#d9d9d90f] shadow-[0px_4px_8px_#00000026]">
                                    <span className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#919191] text-[13px] tracking-[-0.26px] leading-normal">
                                        $
                                    </span>
                                </div>

                                <div className="relative flex-1">
                                    <Input
                                        type="number"
                                        value={cost}
                                        onChange={(e) => setCost(e.target.value)}
                                        min="0"
                                        className="h-[35px] w-full bg-[#3b3b3d4c] rounded-[0px_5px_5px_0px] border-t-[0.8px] border-r-[0.8px] border-b-[0.8px] border-l-0 border-solid border-[#d9d9d90f] shadow-[0px_4px_8px_#00000026] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#dddddd] text-[13px] tracking-[-0.26px] px-[11px]"
                                    />
                                </div>
                            </div>
                        </motion.div>
                    </div>
                </div>

                <div className="flex flex-col items-start justify-center gap-[15px] w-full">
                    <div className="w-full h-px bg-[#d9d9d91a]" />

                    <div className="flex items-center justify-between px-5 py-0 w-full">
                        <Button
                            onClick={handleImpound}
                            className="w-[124px] h-[30px] px-3 rounded border-[0.9px] border-solid hover:opacity-90"
                            style={{
                                borderColor: themeSettings?.primaryColor,
                                boxShadow: `0px 4px 8px #00000026, 0px 4px 8px rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.15)`,
                                background: `linear-gradient(153deg, ${themeSettings?.primaryColor} 0%, ${themeSettings?.secondaryColor} 100%)`
                            }}
                        >
                            <span className="[font-family:'Gilroy-SemiBold',Helvetica] font-semibold text-[#1c1c1c] text-[13px] text-center tracking-[0] leading-normal">
                                {locale.impound.impoundVehicle}
                            </span>
                        </Button>

                        <Button
                            onClick={closeImpound}
                            className="w-[124px] h-[30px] px-3 bg-[#3b3b3dcc] rounded border-[0.8px] border-solid border-[#d9d9d90f] shadow-[0px_4px_8px_#00000026] hover:bg-[#3b3b3dcc]/90"
                        >
                            <span className="[font-family:'Gilroy-SemiBold',Helvetica] font-semibold text-[#ddddddb2] text-[13px] text-center tracking-[0] leading-normal">
                                {locale.common.cancel}
                            </span>
                        </Button>
                    </div>
                </div>
            </motion.div>
        </div>
    )
}

export default ImpoundMenuPage
