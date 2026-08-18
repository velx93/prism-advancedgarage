import { motion, AnimatePresence } from "framer-motion";
import { useState } from "react";
import { useLocale } from "../lib/LocaleContext";

interface Vehicle {
    plate: string;
    model: string | number;
    vehicleName: string;
    nickName: string;
    fuel: number;
    engine: number;
    body: number;
    garageName: string;
}

interface ShellVehicleInfoProps {
    vehicle: Vehicle | null;
    vehicleImageLocation: string;
    isVisible: boolean;
}

const getStatusColor = (value: number, primaryColor?: string) => {
    if (value >= 70) return primaryColor || "#beee11";
    if (value >= 40) return "#c29720";
    return "#dd3033";
};

const hexToRgb = (hex: string) => {
    const result = /^#?([a-f\d]{2})([a-f\d]{2})([a-f\d]{2})$/i.exec(hex);
    return result ? `${parseInt(result[1], 16)}, ${parseInt(result[2], 16)}, ${parseInt(result[3], 16)}` : '190, 238, 17';
};

const VehicleImage = ({ src, alt, vehicleName }: { src: string; alt: string; vehicleName: string }) => {
    const [imgError, setImgError] = useState(false);
    const [currentSrc, setCurrentSrc] = useState(src);

    const handleError = () => {
        if (!imgError) {
            setCurrentSrc(`https://docs.fivem.net/vehicles/${String(vehicleName || '').toLowerCase()}.webp`);
            setImgError(true);
        }
    };

    return (
        <img
            src={currentSrc}
            alt={alt}
            className="w-full h-full object-contain max-h-[100px]"
            onError={handleError}
        />
    );
};

const ShellVehicleInfo = ({ vehicle, vehicleImageLocation, isVisible, themeSettings }: ShellVehicleInfoProps & { themeSettings?: any }) => {
    const locale = useLocale();

    if (!vehicle) return null;

    const displayName = vehicle.nickName && vehicle.nickName !== '' ? vehicle.nickName : vehicle.vehicleName;
    const ImageLoc = './vehicleImages';

    return (
        <AnimatePresence>
            {isVisible && (
                <motion.div
                    initial={{ opacity: 0, x: -50 }}
                    animate={{ opacity: 1, x: 0 }}
                    exit={{ opacity: 0, x: -50 }}
                    transition={{ duration: 0.3, ease: "easeOut" }}
                    className="fixed left-6 top-1/2 -translate-y-1/2 z-50"
                >
                    <div
                        className="w-[280px] rounded-lg border border-solid border-[#FFFFFF1A] overflow-hidden"
                        style={{
                            background: 'linear-gradient(180deg, rgba(28, 28, 28, 0.95) 0%, rgba(20, 20, 20, 0.98) 100%)',
                            boxShadow: '0 8px 32px rgba(0, 0, 0, 0.4)'
                        }}
                    >
                        <div className="w-full h-[120px] flex items-center justify-center bg-gradient-to-b from-[#FFFFFF08] to-transparent p-4">
                            <VehicleImage
                                alt={vehicle.vehicleName || 'Vehicle'}
                                src={`${ImageLoc}/${String(vehicle.vehicleName || '').toLowerCase()}.png`}
                                vehicleName={vehicle.vehicleName || ''}
                            />
                        </div>

                        <div className="p-4 space-y-3">
                            {/* Name and Plate */}
                            <div className="space-y-1">
                                <h3
                                    className="text-[#F2F2F2] text-lg font-semibold leading-tight"
                                    style={{ fontFamily: 'Gilroy-SemiBold' }}
                                >
                                    {displayName}
                                </h3>
                                <div className="flex items-center gap-2">
                                    <span
                                        className="text-sm px-2 py-0.5 rounded"
                                        style={{
                                            color: themeSettings?.primaryColor,
                                            background: `rgba(${hexToRgb(themeSettings?.primaryColor || '#BEEE11')}, 0.15)`,
                                            fontFamily: 'Gilroy-Medium'
                                        }}
                                    >
                                        {vehicle.plate}
                                    </span>
                                </div>
                            </div>

                            {/* Stats */}
                            <div className="space-y-2">
                                {/* Fuel */}
                                <div className="flex items-center justify-between">
                                    <div className="flex items-center gap-2">
                                        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                            <path d="M3 22V8C3 7.46957 3.21071 6.96086 3.58579 6.58579C3.96086 6.21071 4.46957 6 5 6H13C13.5304 6 14.0391 6.21071 14.4142 6.58579C14.7893 6.96086 15 7.46957 15 8V22" stroke={getStatusColor(vehicle.fuel)} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                            <path d="M15 13H17C17.5304 13 18.0391 13.2107 18.4142 13.5858C18.7893 13.9609 19 14.4696 19 15V19C19 19.5304 19.2107 20.0391 19.5858 20.4142C19.9609 20.7893 20.4696 21 21 21C21.5304 21 22.0391 20.7893 22.4142 20.4142C22.7893 20.0391 23 19.5304 23 19V10L19 6" stroke={getStatusColor(vehicle.fuel)} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                            <path d="M3 22H15" stroke={getStatusColor(vehicle.fuel)} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                            <path d="M6 6V2H12V6" stroke={getStatusColor(vehicle.fuel)} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                        </svg>
                                        <span className="text-[#DDDDDDCC] text-xs" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.garage.fuel}</span>
                                    </div>
                                    <div className="flex items-center gap-2">
                                        <div className="w-20 h-1.5 bg-[#FFFFFF1A] rounded-full overflow-hidden">
                                            <div
                                                className="h-full rounded-full transition-all duration-300"
                                                style={{
                                                    width: `${vehicle.fuel}%`,
                                                    backgroundColor: getStatusColor(vehicle.fuel)
                                                }}
                                            />
                                        </div>
                                        <span className="text-xs w-8 text-right" style={{ color: getStatusColor(vehicle.fuel), fontFamily: 'Gilroy-Medium' }}>
                                            {Math.round(vehicle.fuel)}%
                                        </span>
                                    </div>
                                </div>

                                {/* Engine */}
                                <div className="flex items-center justify-between">
                                    <div className="flex items-center gap-2">
                                        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                            <path d="M7 10H3V14H7V10Z" stroke={getStatusColor(vehicle.engine / 10)} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                            <path d="M14 4V7H10V4" stroke={getStatusColor(vehicle.engine / 10)} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                            <path d="M14 7H18L21 10V17H14V10H7V17H3V14" stroke={getStatusColor(vehicle.engine / 10)} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                            <path d="M14 17V20H7V17" stroke={getStatusColor(vehicle.engine / 10)} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                        </svg>
                                        <span className="text-[#DDDDDDCC] text-xs" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.garage.engine}</span>
                                    </div>
                                    <div className="flex items-center gap-2">
                                        <div className="w-20 h-1.5 bg-[#FFFFFF1A] rounded-full overflow-hidden">
                                            <div
                                                className="h-full rounded-full transition-all duration-300"
                                                style={{
                                                    width: `${vehicle.engine / 10}%`,
                                                    backgroundColor: getStatusColor(vehicle.engine / 10)
                                                }}
                                            />
                                        </div>
                                        <span className="text-xs w-8 text-right" style={{ color: getStatusColor(vehicle.engine / 10), fontFamily: 'Gilroy-Medium' }}>
                                            {Math.round(vehicle.engine / 10)}%
                                        </span>
                                    </div>
                                </div>

                                {/* Body */}
                                <div className="flex items-center justify-between">
                                    <div className="flex items-center gap-2">
                                        <svg width="14" height="14" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                            <path d="M19 17H21V11L17.5 5H6.5L3 11V17H5" stroke={getStatusColor(vehicle.body / 10)} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                            <path d="M3 11H21" stroke={getStatusColor(vehicle.body / 10)} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                            <circle cx="7" cy="17" r="2" stroke={getStatusColor(vehicle.body / 10)} strokeWidth="2"/>
                                            <circle cx="17" cy="17" r="2" stroke={getStatusColor(vehicle.body / 10)} strokeWidth="2"/>
                                            <path d="M9 17H15" stroke={getStatusColor(vehicle.body / 10)} strokeWidth="2" strokeLinecap="round"/>
                                        </svg>
                                        <span className="text-[#DDDDDDCC] text-xs" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.garage.body}</span>
                                    </div>
                                    <div className="flex items-center gap-2">
                                        <div className="w-20 h-1.5 bg-[#FFFFFF1A] rounded-full overflow-hidden">
                                            <div
                                                className="h-full rounded-full transition-all duration-300"
                                                style={{
                                                    width: `${vehicle.body / 10}%`,
                                                    backgroundColor: getStatusColor(vehicle.body / 10)
                                                }}
                                            />
                                        </div>
                                        <span className="text-xs w-8 text-right" style={{ color: getStatusColor(vehicle.body / 10), fontFamily: 'Gilroy-Medium' }}>
                                            {Math.round(vehicle.body / 10)}%
                                        </span>
                                    </div>
                                </div>
                            </div>

                            {/* Drive hint */}
                            <div
                                className="pt-2 border-t border-[#FFFFFF1A] flex items-center justify-center gap-2"
                            >
                                <span
                                    className="text-xs px-2 py-1 rounded"
                                    style={{
                                        color: themeSettings?.primaryColor,
                                        background: `rgba(${hexToRgb(themeSettings?.primaryColor || '#BEEE11')}, 0.1)`,
                                        fontFamily: 'Gilroy-Medium'
                                    }}
                                >
                                    {locale.shell.pressKey}
                                </span>
                                <span className="text-[#DDDDDDCC] text-xs" style={{ fontFamily: 'Gilroy-Regular' }}>
                                    {locale.shell.pressToDrive}
                                </span>
                            </div>
                        </div>
                    </div>
                </motion.div>
            )}
        </AnimatePresence>
    );
};

export default ShellVehicleInfo;
