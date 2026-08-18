import { Button } from "../components/ui/button";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogFooter } from "../components/ui/dialog";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "../components/ui/select";
import { Input } from "../components/ui/input";
import { useState, useEffect } from 'react';
import { motion } from "framer-motion";
import { fetchNui } from "../lib/fetchNui";
import { useLocale } from "../lib/LocaleContext";

interface ParkingSpot {
    id: number;
    type: 'public' | 'reserved' | 'vip';
    label: string;
    coords: { x: number; y: number; z: number; w: number };
    isAvailable: boolean;
    isOwned: boolean;
    isMine: boolean;
    parkedVehicle: { plate: string; isMine: boolean } | null;
    expiresAt: string | null;
}

interface Pricing {
    public: { hourly: number; daily: number; weekly: number };
    reserved: { weekly: number; monthly: number };
    vip: { purchase: number };
}

interface MyParkedVehicle {
    plate: string;
    spotId: number;
    expiresAt: string | null;
    overstayFine?: number;
    isExpired?: boolean;
}

interface CurrentVehicle {
    netId: number;
    plate: string;
    model: number;
    garageType: string;
}

interface ParkingGarageProps {
    data: {
        locationKey: string;
        locationLabel: string;
        spots: ParkingSpot[];
        pricing: Pricing;
        currentVehicle: CurrentVehicle | null;
        mySpots: any[];
        myParkedVehicles: MyParkedVehicle[];
    };
    closeParkingGarage: () => void;
}

const formatPrice = (price: number) => `$${price.toLocaleString()}`;

const formatExpiry = (expiresAt: string | null, locale: any) => {
    if (!expiresAt) return locale?.time?.never || 'Permanent';
    const date = new Date(expiresAt);
    const now = new Date();
    const diff = date.getTime() - now.getTime();
    if (diff < 0) return locale?.time?.expired || 'Expired';
    const hours = Math.floor(diff / (1000 * 60 * 60));
    const days = Math.floor(hours / 24);
    if (days > 0) return `${days}d ${hours % 24}h`;
    if (hours > 0) return `${hours}h`;
    return locale?.time?.now || 'Now';
};

const getSpotTypeLabel = (type: string, locale: any) => {
    switch (type) {
        case 'public': return locale?.parking?.public?.toUpperCase() || 'PUBLIC';
        case 'reserved': return locale?.parking?.reserved?.toUpperCase() || 'RESERVED';
        case 'vip': return locale?.parking?.vip?.toUpperCase() || 'VIP';
        default: return type.toUpperCase();
    }
};

interface NearbyPlayer {
    id: number;
    name: string;
    distance: number;
}

const hexToRgb = (hex: string) => {
    const result = /^#?([a-f\d]{2})([a-f\d]{2})([a-f\d]{2})$/i.exec(hex);
    return result ? `${parseInt(result[1], 16)}, ${parseInt(result[2], 16)}, ${parseInt(result[3], 16)}` : '190, 238, 17';
};

export default function ParkingGarage({ data, closeParkingGarage, themeSettings }: ParkingGarageProps & { themeSettings: any }) {
    const locale = useLocale();
    const [selectedSpot, setSelectedSpot] = useState<ParkingSpot | null>(null);
    const [parkDuration, setParkDuration] = useState<string>('hourly');
    const [rentDuration, setRentDuration] = useState<string>('weekly');
    const [showParkDialog, setShowParkDialog] = useState(false);
    const [showRentDialog, setShowRentDialog] = useState(false);
    const [showVipDialog, setShowVipDialog] = useState(false);
    const [showRetrieveDialog, setShowRetrieveDialog] = useState(false);
    const [showTransferDialog, setShowTransferDialog] = useState(false);
    const [isProcessing, setIsProcessing] = useState(false);
    const [spots, setSpots] = useState<ParkingSpot[]>(data.spots);
    const [searchQuery, setSearchQuery] = useState('');
    const [filterType, setFilterType] = useState<'all' | 'public' | 'reserved' | 'vip'>('all');
    const [spotVehicle, setSpotVehicle] = useState<CurrentVehicle | null>(null);
    const [nearbyPlayers, setNearbyPlayers] = useState<NearbyPlayer[]>([]);
    const [selectedPlayer, setSelectedPlayer] = useState<NearbyPlayer | null>(null);
    const [transferPrice, setTransferPrice] = useState<string>('0');
    const [loadingPlayers, setLoadingPlayers] = useState(false);

    useEffect(() => {
        const handleKeyDown = (e: KeyboardEvent) => {
            if (e.key === 'Escape') {
                closeParkingGarage();
            }
        };
        window.addEventListener('keydown', handleKeyDown);
        return () => window.removeEventListener('keydown', handleKeyDown);
    }, [closeParkingGarage]);

    const handleSpotClick = async (spot: ParkingSpot) => {
        setSelectedSpot(spot);
        fetchNui('showParkingSpotMarker', { coords: spot.coords });

        // Check for vehicle at this specific spot's coordinates
        const result = await fetchNui<{ vehicle: CurrentVehicle | null }>('getVehicleAtSpot', {
            coords: spot.coords
        });

        if (result?.vehicle) {
            setSpotVehicle(result.vehicle);
        } else {
            // Fallback to the initial detected vehicle
            setSpotVehicle(data.currentVehicle);
        }
    };

    // Get the active vehicle (spot-specific or fallback to initial)
    const activeVehicle = spotVehicle || data.currentVehicle;

    const handleParkVehicle = async () => {
        if (!selectedSpot || !activeVehicle || isProcessing) return;
        setIsProcessing(true);

        const result = await fetchNui<{ success: boolean }>('parkVehicle', {
            locationKey: data.locationKey,
            spotId: selectedSpot.id,
            duration: selectedSpot.type === 'public' ? parkDuration : null,
        });

        if (result?.success) {
            setSpots(prev => prev.map(s =>
                s.id === selectedSpot.id
                    ? { ...s, isAvailable: false, parkedVehicle: { plate: activeVehicle.plate, isMine: true } }
                    : s
            ));
            closeParkingGarage();
        }

        setIsProcessing(false);
        setShowParkDialog(false);
        setSelectedSpot(null);
    };

    const handleRetrieveVehicle = async () => {
        if (!selectedSpot || !selectedSpot.parkedVehicle || isProcessing) return;
        setIsProcessing(true);

        const result = await fetchNui<{ success: boolean }>('retrieveParkedVehicle', {
            locationKey: data.locationKey,
            plate: selectedSpot.parkedVehicle.plate,
        });

        if (result?.success) {
            setSpots(prev => prev.map(s =>
                s.id === selectedSpot.id
                    ? { ...s, isAvailable: true, parkedVehicle: null }
                    : s
            ));
            closeParkingGarage();
        }

        setIsProcessing(false);
        setShowRetrieveDialog(false);
        setSelectedSpot(null);
    };

    const handleRentSpot = async () => {
        if (!selectedSpot || isProcessing) return;
        setIsProcessing(true);

        const result = await fetchNui<{ success: boolean }>('rentSpot', {
            locationKey: data.locationKey,
            spotId: selectedSpot.id,
            duration: rentDuration,
        });

        if (result?.success) {
            setSpots(prev => prev.map(s =>
                s.id === selectedSpot.id
                    ? { ...s, isOwned: true, isMine: true, isAvailable: true }
                    : s
            ));
        }

        setIsProcessing(false);
        setShowRentDialog(false);
        setSelectedSpot(null);
    };

    const handlePurchaseVip = async () => {
        if (!selectedSpot || isProcessing) return;
        setIsProcessing(true);

        const result = await fetchNui<{ success: boolean }>('purchaseVipSpot', {
            locationKey: data.locationKey,
            spotId: selectedSpot.id,
        });

        if (result?.success) {
            setSpots(prev => prev.map(s =>
                s.id === selectedSpot.id
                    ? { ...s, isOwned: true, isMine: true, isAvailable: true }
                    : s
            ));
        }

        setIsProcessing(false);
        setShowVipDialog(false);
        setSelectedSpot(null);
    };

    const handleOpenTransferDialog = async () => {
        setLoadingPlayers(true);
        setShowTransferDialog(true);
        setSelectedPlayer(null);
        setTransferPrice('0');

        const result = await fetchNui<{ players: NearbyPlayer[] }>('getNearbyPlayers', {});
        setNearbyPlayers(result?.players || []);
        setLoadingPlayers(false);
    };

    const handleTransferSpot = async () => {
        if (!selectedSpot || !selectedPlayer || isProcessing) return;
        setIsProcessing(true);

        const isVip = selectedSpot.type === 'vip';
        const price = isVip ? parseInt(transferPrice) || 0 : 0;

        const endpoint = isVip ? 'transferVipSpot' : 'transferReservedSpot';
        const result = await fetchNui<{ success: boolean }>(endpoint, {
            locationKey: data.locationKey,
            spotId: selectedSpot.id,
            targetId: selectedPlayer.id,
            price: price,
        });

        if (result?.success) {
            setSpots(prev => prev.map(s =>
                s.id === selectedSpot.id
                    ? { ...s, isMine: false, isOwned: false }
                    : s
            ));
            setShowTransferDialog(false);
            closeParkingGarage();
        }

        setIsProcessing(false);
    };

    const getParkingCost = () => {
        if (!selectedSpot) return 0;
        if (selectedSpot.type !== 'public') return 0;
        return data.pricing.public[parkDuration as keyof typeof data.pricing.public] || 0;
    };

    const getRentCost = () => {
        if (!selectedSpot) return 0;
        return data.pricing.reserved[rentDuration as keyof typeof data.pricing.reserved] || 0;
    };

    const filteredSpots = spots.filter(spot => {
        if (filterType !== 'all' && spot.type !== filterType) return false;
        if (searchQuery) {
            const query = searchQuery.toLowerCase();
            return spot.label.toLowerCase().includes(query) ||
                   (spot.parkedVehicle?.plate?.toLowerCase().includes(query));
        }
        return true;
    });

    const getSpotStatus = (spot: ParkingSpot) => {
        if (spot.parkedVehicle) {
            if (spot.parkedVehicle.isMine) {
                // Check if expired
                const overstayInfo = getVehicleOverstayInfo(spot.parkedVehicle.plate);
                if (overstayInfo?.isExpired) {
                    return { text: locale.common.expired, color: '#dd3033' };
                }
                return { text: locale.parking.yourVehicle, color: '#BEEE11' };
            }
            return { text: locale.common.occupied, color: '#dd3033' };
        }
        if (spot.isMine) return { text: locale.parking.yourSpot, color: '#BEEE11' };
        if (spot.isOwned) return { text: locale.parking.rented, color: '#c29720' };
        return { text: locale.common.available, color: '#4ade80' };
    };

    // Helper function needs to be defined before getSpotStatus uses it
    const getVehicleOverstayInfo = (plate: string) => {
        const vehicle = data.myParkedVehicles?.find(v => v.plate === plate);
        if (!vehicle) return null;
        return {
            isExpired: vehicle.isExpired || false,
            overstayFine: vehicle.overstayFine || 0,
            expiresAt: vehicle.expiresAt
        };
    };

    const getSpotTypeColor = (type: string) => {
        switch (type) {
            case 'public': return '#3b82f6';
            case 'reserved': return '#eab308';
            case 'vip': return '#a855f7';
            default: return '#BEEE11';
        }
    };

    return (
        <>
            {/* Background SVG - Same as main garage */}
            <div className="fixed inset-0 w-screen h-screen overflow-hidden">
                <svg
                    className="w-full h-full"
                    viewBox="0 0 1920 1080"
                    preserveAspectRatio="xMidYMid slice"
                    fill="none"
                    xmlns="http://www.w3.org/2000/svg"
                >
                    <g opacity="0.6">
                        <rect width="1920" height="1080" fill="url(#paint0_radial_686_5028)" fillOpacity="0.9"/>
                        <rect width="1920" height="1080" transform="matrix(1 0 0 -1 0 1080)" fill="url(#paint1_radial_686_5028)" fillOpacity="0.9"/>
                        <rect width="1920" height="1080" fill="url(#paint2_radial_686_5028)"/>
                        <rect width="1920" height="1080" fill="url(#paint3_radial_686_5028)"/>
                        <rect opacity="0.4" width="1920" height="1080" fill="url(#paint4_radial_686_5028)"/>
                    </g>
                    <defs>
                        <radialGradient id="paint0_radial_686_5028" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(319.5 2147) rotate(-92.5585) scale(1534.53 2656.57)">
                            <stop stopColor={themeSettings?.primaryColor}/>
                            <stop offset="1" stopColor={themeSettings?.primaryColor} stopOpacity="0"/>
                        </radialGradient>
                        <radialGradient id="paint1_radial_686_5028" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(-166 839) rotate(-30.9807) scale(580.866 1005.59)">
                            <stop stopColor={themeSettings?.primaryColor}/>
                            <stop offset="1" stopColor={themeSettings?.primaryColor} stopOpacity="0"/>
                        </radialGradient>
                        <radialGradient id="paint2_radial_686_5028" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(-147.5 835) rotate(-22.9584) scale(1816.38 3144.51)">
                            <stop stopColor="#0E081D"/>
                            <stop offset="1" stopColor="#0E081D" stopOpacity="0"/>
                        </radialGradient>
                        <radialGradient id="paint3_radial_686_5028" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(-147.5 835) rotate(-22.9584) scale(1816.38 3144.51)">
                            <stop stopColor="#151419"/>
                            <stop offset="1" stopColor="#151419" stopOpacity="0"/>
                        </radialGradient>
                        <radialGradient id="paint4_radial_686_5028" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(-147.5 835) rotate(-22.9584) scale(1816.38 3144.51)">
                            <stop stopColor="#151419"/>
                            <stop offset="1" stopColor="#151419" stopOpacity="0"/>
                        </radialGradient>
                    </defs>
                </svg>
            </div>

            {/* Logo */}
            <motion.div
                initial={{ opacity: 0, y: -20 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ duration: 0.4, ease: "easeOut" }}
                className="absolute top-[2.188rem] left-1/2 -translate-x-1/2"
            >
                <img src="./logo.png" alt="serverlogo" className="w-[3.75rem] h-[3.75rem]" />
            </motion.div>

            {/* Main Container - Box Layout like main garage */}
            <div className="fixed inset-0 flex items-center justify-center">
                <motion.div
                    initial={{ opacity: 0, y: 30 }}
                    animate={{ opacity: 1, y: 0 }}
                    transition={{ duration: 0.5, ease: [0.16, 1, 0.3, 1], delay: 0.1 }}
                    className="flex flex-col gap-[0.625rem] rounded-[0.45rem] p-[1.25rem] w-[81.875rem] h-[48.75rem]"
                    style={{
                        background: 'linear-gradient(0deg, rgba(21, 20, 25, 0.8), rgba(21, 20, 25, 0.8)), linear-gradient(0deg, rgba(14, 8, 29, 0.9), rgba(14, 8, 29, 0.9))'
                    }}
                >
                    {/* Header */}
                    <div className="font-[300] text-[#F2F2F2] text-[1.125rem]" style={{ fontFamily: 'Gilroy-SemiBold' }}>
                        {data.locationLabel}
                    </div>

                    {/* Search Bar and Controls */}
                    <div className="w-full flex flex-row gap-3">
                        <div className="flex relative gap-[10px] grow rounded-[0.188rem] h-[2rem] border border-solid border-[#FFFFFF1A] overflow-hidden">
                            <div className="bg-[#2D2B36CC] relative -top-[1px] rounded-l-[0.25rem] w-[2rem] h-[2rem] flex items-center justify-center">
                                <svg width="14" height="14" viewBox="0 0 14 14" fill="none" xmlns="http://www.w3.org/2000/svg">
                                    <path d="M13.2501 13.2501L10.1739 10.1739M10.1739 10.1739C10.7001 9.64764 11.1175 9.02294 11.4023 8.33541C11.687 7.64788 11.8336 6.91099 11.8336 6.16681C11.8336 5.42264 11.687 4.68575 11.4023 3.99822C11.1175 3.31069 10.7001 2.68598 10.1739 2.15977C9.64764 1.63356 9.02294 1.21614 8.33541 0.93136C7.64788 0.646576 6.91099 0.5 6.16681 0.5C5.42264 0.5 4.68575 0.646576 3.99822 0.93136C3.31069 1.21614 2.68598 1.63356 2.15977 2.15977C1.09704 3.2225 0.5 4.66388 0.5 6.16681C0.5 7.66974 1.09704 9.11112 2.15977 10.1739C3.2225 11.2366 4.66388 11.8336 6.16681 11.8336C7.66974 11.8336 9.11112 11.2366 10.1739 10.1739Z" stroke="#DDDDDD" strokeOpacity="0.4" strokeLinecap="round" strokeLinejoin="round"/>
                                </svg>
                            </div>
                            <Input
                                placeholder={locale.common.search + '...'}
                                value={searchQuery}
                                onChange={(e) => setSearchQuery(e.target.value)}
                                className="border-0 bg-transparent h-auto p-0 [font-family:'Gilroy-Medium'] font-[500] text-[#dddddd80] text-xs tracking-[-0.24px] focus-visible:ring-0 focus-visible:ring-offset-0"
                            />
                        </div>

                        {/* Filter Buttons */}
                        <div className="flex gap-2">
                            {['all', 'public', 'reserved', 'vip'].map((type) => (
                                <Button
                                    key={type}
                                    onClick={() => setFilterType(type as any)}
                                    className={`h-[2rem] px-3 rounded-[0.188rem] text-xs font-medium transition-all ${
                                        filterType === type
                                            ? 'text-black'
                                            : 'bg-[#2D2B36CC] text-[#dddddd80] hover:bg-[#3D3B46CC]'
                                    }`}
                                    style={{
                                        fontFamily: 'Gilroy-Medium',
                                        backgroundColor: filterType === type ? themeSettings?.primaryColor : undefined
                                    }}
                                >
                                    {type === 'all' ? locale.common.all.toUpperCase() : getSpotTypeLabel(type, locale)}
                                </Button>
                            ))}
                        </div>

                        <div className="relative self-stretch w-px bg-[#d9d9d91a]" />

                        {/* Current Vehicle Info */}
                        {activeVehicle && (
                            <div
                                className="flex items-center gap-2 px-3 h-[2rem] rounded-[0.188rem] border"
                                style={{
                                    backgroundColor: `rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.1)`,
                                    borderColor: `rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.3)`
                                }}
                            >
                                <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke={themeSettings?.primaryColor} strokeWidth="2">
                                    <path d="M5 17h14M5 17v-4l2-6h10l2 6v4M5 17h2m10 0h2"/>
                                    <circle cx="7.5" cy="17" r="1.5"/>
                                    <circle cx="16.5" cy="17" r="1.5"/>
                                </svg>
                                <span className="text-xs" style={{ fontFamily: 'Gilroy-Medium', color: themeSettings?.primaryColor }}>{activeVehicle.plate}</span>
                            </div>
                        )}

                        <div className="relative self-stretch w-px bg-[#d9d9d91a]" />

                        <div className="inline-flex items-center gap-3 relative flex-[0_0_auto]">
                            <Button className="h-8 gap-2.5 px-[18px] py-2.5 rounded shadow-[0px_4px_8px_#0000002e] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Regular',Helvetica] font-normal text-[#ddddddcc] text-[13px] cursor-default tracking-[-0.39px]"
                                style={{
                                    background: 'radial-gradient(79.03% 79.03% at 50% 20.97%, rgba(255, 255, 255, 0.05) 0%, rgba(153, 153, 153, 0.0125) 100%), linear-gradient(180deg, rgba(255, 255, 255, 0.11) -35.33%, rgba(255, 255, 255, 0) 50%)'
                                }}
                            >
                                {locale.common.close}
                            </Button>

                            <div className="h-8 group w-8 rounded-[0.25rem] cursor-pointer flex items-center justify-center hover:shadow-[0px_0px_15.41px_0px_#FFFFFF40_inset,0px_0px_42.67px_0px_#FFFFFF40] transition-shadow duration-300" style={{
                                background: 'radial-gradient(136.49% 182.43% at 50% 50%, rgba(255, 255, 255, 0.27) 0%, rgba(255, 255, 255, 0.1296) 100%)',
                            }}
                                onClick={() => closeParkingGarage()}
                            >
                                <svg className="group-hover:rotate-90 transition-transform duration-300" width="13" height="13" viewBox="0 0 13 13" fill="none" xmlns="http://www.w3.org/2000/svg">
                                    <path d="M12.3535 0.353577L6.35352 6.35358M0.353516 12.3536L6.35352 6.35358M6.35352 6.35358L0.353516 0.353577L12.3535 12.3536" stroke="white"/>
                                </svg>
                            </div>
                        </div>
                    </div>

                    {/* Main Content Area */}
                    <div className="w-full flex flex-row gap-3 flex-1 overflow-hidden">
                        {/* Left Panel - Selected Spot Details */}
                        <div className="w-[23.125rem] h-full flex flex-col pb-[0.938rem] border border-solid border-[#FFFFFF1A] rounded-[0.188rem] relative overflow-hidden">
                            {selectedSpot ? (
                                <>
                                    {/* Spot Header */}
                                    <div className="w-full flex flex-row items-center h-[6.738rem] border-b border-solid border-[#FFFFFF1A] px-4">
                                        <div className="flex flex-col items-start justify-center gap-2">
                                            <div className="flex items-center gap-2">
                                                <div
                                                    className="w-3 h-3 rounded-full"
                                                    style={{ backgroundColor: getSpotTypeColor(selectedSpot.type) }}
                                                />
                                                <span className="text-[#DDDDDDB2] text-sm" style={{ fontFamily: 'Gilroy-Regular' }}>
                                                    {getSpotTypeLabel(selectedSpot.type, locale)} {locale.parking.spot.toUpperCase()}
                                                </span>
                                            </div>

                                            <div className="text-[#F2F2F2] text-xl" style={{ fontFamily: 'Gilroy-SemiBold' }}>
                                                {selectedSpot.label}
                                            </div>

                                            <div className="mt-1 h-[1.625rem] px-4 flex items-center justify-center border-t-[0.5px] border-[#99999933] rounded-[0.25rem]" style={{
                                                background: `radial-gradient(79.03% 79.03% at 50% 20.97%, rgba(255, 255, 255, 0.05) 0%, rgba(153, 153, 153, 0.0125) 100%),
                                                            linear-gradient(180deg, rgba(255, 255, 255, 0.11) -35.33%, rgba(255, 255, 255, 0) 50%)`,
                                                boxShadow: '0px 4px 8px 0px #0000002E'
                                            }}>
                                                <span className="text-[#DDDDDD99] text-sm" style={{ fontFamily: 'Gilroy-Medium' }}>
                                                    {getSpotStatus(selectedSpot).text}
                                                </span>
                                            </div>
                                        </div>
                                    </div>

                                    {/* Spot Info */}
                                    <div className="inline-flex flex-col items-start gap-5 px-[15px] py-7 relative flex-[0_0_auto]">
                                        <div className="items-center gap-3 inline-flex relative flex-[0_0_auto]">
                                            <svg width="18" height="18" viewBox="0 0 24 24" fill="none">
                                                <path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z" stroke="url(#shield_grad)" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                <defs>
                                                    <linearGradient id="shield_grad" x1="12" y1="2" x2="12" y2="22" gradientUnits="userSpaceOnUse">
                                                        <stop stopColor={themeSettings?.primaryColor}/>
                                                        <stop offset="1" stopColor={themeSettings?.secondaryColor}/>
                                                    </linearGradient>
                                                </defs>
                                            </svg>
                                            <div className="flex-col items-start gap-px inline-flex relative flex-[0_0_auto]">
                                                <div className="text-[#dddddd99] text-[11px]" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.protection}</div>
                                                <div className="text-[#f2f2f2] text-sm" style={{ fontFamily: 'Gilroy-SemiBold' }}>{locale.parking.enabled}</div>
                                            </div>
                                        </div>

                                        {selectedSpot.parkedVehicle && (
                                            <div className="items-center gap-3 inline-flex relative flex-[0_0_auto]">
                                                <svg width="18" height="18" viewBox="0 0 24 24" fill="none">
                                                    <path d="M5 17h14M5 17v-4l2-6h10l2 6v4M5 17h2m10 0h2M7 17v2m10-2v2" stroke="url(#car_grad)" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                    <circle cx="7.5" cy="17" r="1.5" stroke="url(#car_grad)" strokeWidth="2"/>
                                                    <circle cx="16.5" cy="17" r="1.5" stroke="url(#car_grad)" strokeWidth="2"/>
                                                    <defs>
                                                        <linearGradient id="car_grad" x1="12" y1="3" x2="12" y2="19" gradientUnits="userSpaceOnUse">
                                                            <stop stopColor={themeSettings?.primaryColor}/>
                                                            <stop offset="1" stopColor={themeSettings?.secondaryColor}/>
                                                        </linearGradient>
                                                    </defs>
                                                </svg>
                                                <div className="flex-col items-start gap-px inline-flex relative flex-[0_0_auto]">
                                                    <div className="text-[#dddddd99] text-[11px]" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.parkedVehicle}</div>
                                                    <div className="text-[#f2f2f2] text-sm" style={{ fontFamily: 'Gilroy-SemiBold' }}>{selectedSpot.parkedVehicle.plate}</div>
                                                </div>
                                            </div>
                                        )}

                                        {selectedSpot.expiresAt && selectedSpot.isMine && (
                                            <div className="items-center gap-3 inline-flex relative flex-[0_0_auto]">
                                                <svg width="18" height="18" viewBox="0 0 24 24" fill="none">
                                                    <circle cx="12" cy="12" r="10" stroke="url(#time_grad)" strokeWidth="2"/>
                                                    <path d="M12 6v6l4 2" stroke="url(#time_grad)" strokeWidth="2" strokeLinecap="round"/>
                                                    <defs>
                                                        <linearGradient id="time_grad" x1="12" y1="2" x2="12" y2="22" gradientUnits="userSpaceOnUse">
                                                            <stop stopColor={themeSettings?.primaryColor}/>
                                                            <stop offset="1" stopColor={themeSettings?.secondaryColor}/>
                                                        </linearGradient>
                                                    </defs>
                                                </svg>
                                                <div className="flex-col items-start gap-px inline-flex relative flex-[0_0_auto]">
                                                    <div className="text-[#dddddd99] text-[11px]" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.expiresIn}</div>
                                                    <div className="text-[#f2f2f2] text-sm" style={{ fontFamily: 'Gilroy-SemiBold' }}>{formatExpiry(selectedSpot.expiresAt, locale)}</div>
                                                </div>
                                            </div>
                                        )}

                                        <div className="items-center gap-3 inline-flex relative flex-[0_0_auto]">
                                            <svg width="18" height="18" viewBox="0 0 24 24" fill="none">
                                                <path d="M21 10c0 7-9 13-9 13s-9-6-9-13a9 9 0 0118 0z" stroke="url(#loc_grad)" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                <circle cx="12" cy="10" r="3" stroke="url(#loc_grad)" strokeWidth="2"/>
                                                <defs>
                                                    <linearGradient id="loc_grad" x1="12" y1="0" x2="12" y2="23" gradientUnits="userSpaceOnUse">
                                                        <stop stopColor={themeSettings?.primaryColor}/>
                                                        <stop offset="1" stopColor={themeSettings?.secondaryColor}/>
                                                    </linearGradient>
                                                </defs>
                                            </svg>
                                            <div className="flex-col items-start gap-px inline-flex relative flex-[0_0_auto]">
                                                <div className="text-[#dddddd99] text-[11px]" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.coordinates}</div>
                                                <div className="text-[#f2f2f2] text-sm font-mono">{selectedSpot.coords.x.toFixed(1)}, {selectedSpot.coords.y.toFixed(1)}</div>
                                            </div>
                                        </div>
                                    </div>

                                    {/* Action Buttons */}
                                    <div className="mt-auto px-4 pb-4 space-y-2">
                                        {selectedSpot.parkedVehicle?.isMine && (
                                            <Button
                                                onClick={() => setShowRetrieveDialog(true)}
                                                className="w-full h-10 rounded border border-solid text-[#1c1c1c] text-[13px]"
                                                style={{ fontFamily: 'Gilroy-Medium', backgroundColor: `${themeSettings?.primaryColor}cc`, borderColor: themeSettings?.primaryColor }}
                                                onMouseEnter={(e) => e.currentTarget.style.backgroundColor = themeSettings?.primaryColor || '#BEEE11'}
                                                onMouseLeave={(e) => e.currentTarget.style.backgroundColor = `${themeSettings?.primaryColor}cc`}
                                            >
                                                {locale.parking.retrieveVehicle}
                                            </Button>
                                        )}

                                        {!selectedSpot.parkedVehicle && selectedSpot.type === 'public' && selectedSpot.isAvailable && activeVehicle && (
                                            <Button
                                                onClick={() => setShowParkDialog(true)}
                                                className="w-full h-10 rounded border border-solid text-[#1c1c1c] text-[13px]"
                                                style={{ fontFamily: 'Gilroy-Medium', backgroundColor: `${themeSettings?.primaryColor}cc`, borderColor: themeSettings?.primaryColor }}
                                                onMouseEnter={(e) => e.currentTarget.style.backgroundColor = themeSettings?.primaryColor || '#BEEE11'}
                                                onMouseLeave={(e) => e.currentTarget.style.backgroundColor = `${themeSettings?.primaryColor}cc`}
                                            >
                                                {locale.parking.parkVehicle}
                                            </Button>
                                        )}

                                        {!selectedSpot.parkedVehicle && selectedSpot.type === 'reserved' && !selectedSpot.isOwned && (
                                            <Button
                                                onClick={() => setShowRentDialog(true)}
                                                className="w-full h-10 bg-[#eab308cc] rounded border border-solid border-[#eab308] hover:bg-[#eab308] text-[#1c1c1c] text-[13px]"
                                                style={{ fontFamily: 'Gilroy-Medium' }}
                                            >
                                                {locale.parking.rentThisSpot}
                                            </Button>
                                        )}

                                        {!selectedSpot.parkedVehicle && selectedSpot.type === 'reserved' && selectedSpot.isMine && activeVehicle && (
                                            <Button
                                                onClick={() => setShowParkDialog(true)}
                                                className="w-full h-10 rounded border border-solid text-[#1c1c1c] text-[13px]"
                                                style={{ fontFamily: 'Gilroy-Medium', backgroundColor: `${themeSettings?.primaryColor}cc`, borderColor: themeSettings?.primaryColor }}
                                                onMouseEnter={(e) => e.currentTarget.style.backgroundColor = themeSettings?.primaryColor || '#BEEE11'}
                                                onMouseLeave={(e) => e.currentTarget.style.backgroundColor = `${themeSettings?.primaryColor}cc`}
                                            >
                                                {locale.parking.parkVehicle}
                                            </Button>
                                        )}

                                        {!selectedSpot.parkedVehicle && selectedSpot.type === 'vip' && !selectedSpot.isOwned && (
                                            <Button
                                                onClick={() => setShowVipDialog(true)}
                                                className="w-full h-10 bg-[#a855f7cc] rounded border border-solid border-[#a855f7] hover:bg-[#a855f7] text-white text-[13px]"
                                                style={{ fontFamily: 'Gilroy-Medium' }}
                                            >
                                                {locale.parking.purchaseVipSpot}
                                            </Button>
                                        )}

                                        {!selectedSpot.parkedVehicle && selectedSpot.type === 'vip' && selectedSpot.isMine && activeVehicle && (
                                            <Button
                                                onClick={() => setShowParkDialog(true)}
                                                className="w-full h-10 rounded border border-solid text-[#1c1c1c] text-[13px]"
                                                style={{ fontFamily: 'Gilroy-Medium', backgroundColor: `${themeSettings?.primaryColor}cc`, borderColor: themeSettings?.primaryColor }}
                                                onMouseEnter={(e) => e.currentTarget.style.backgroundColor = themeSettings?.primaryColor || '#BEEE11'}
                                                onMouseLeave={(e) => e.currentTarget.style.backgroundColor = `${themeSettings?.primaryColor}cc`}
                                            >
                                                {locale.parking.parkVehicle}
                                            </Button>
                                        )}

                                        {/* Transfer VIP Spot Button */}
                                        {!selectedSpot.parkedVehicle && selectedSpot.type === 'vip' && selectedSpot.isMine && (
                                            <Button
                                                onClick={handleOpenTransferDialog}
                                                className="w-full h-10 bg-[#f59e0b]/20 rounded border border-solid border-[#f59e0b] hover:bg-[#f59e0b]/40 text-[#f59e0b] text-[13px]"
                                                style={{ fontFamily: 'Gilroy-Medium' }}
                                            >
                                                {locale.parking.sellTransferSpot}
                                            </Button>
                                        )}

                                        {/* Transfer Reserved Spot Button */}
                                        {!selectedSpot.parkedVehicle && selectedSpot.type === 'reserved' && selectedSpot.isMine && (
                                            <Button
                                                onClick={handleOpenTransferDialog}
                                                className="w-full h-10 bg-[#f59e0b]/20 rounded border border-solid border-[#f59e0b] hover:bg-[#f59e0b]/40 text-[#f59e0b] text-[13px]"
                                                style={{ fontFamily: 'Gilroy-Medium' }}
                                            >
                                                {locale.parking.transferSpot}
                                            </Button>
                                        )}

                                        {!activeVehicle && !selectedSpot.parkedVehicle?.isMine && (selectedSpot.isMine || selectedSpot.type === 'public') && (
                                            <p className="text-center text-[#dddddd66] text-xs" style={{ fontFamily: 'Gilroy-Regular' }}>
                                                {locale.garage.bringVehicle}
                                            </p>
                                        )}
                                    </div>
                                </>
                            ) : (
                                <div className="flex-1 flex flex-col items-center justify-center text-[#dddddd66]">
                                    <svg width="48" height="48" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1" className="mb-3 opacity-50">
                                        <rect x="3" y="3" width="18" height="18" rx="2"/>
                                        <path d="M9 9h6v6H9z"/>
                                    </svg>
                                    <p className="text-sm" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.selectSpot}</p>
                                </div>
                            )}
                        </div>

                        {/* Right Panel - Spot List */}
                        <div className="flex-1 h-full flex flex-col border border-solid border-[#FFFFFF1A] rounded-[0.188rem] overflow-hidden">
                            {/* Pricing Header */}
                            <div className="flex items-center gap-4 px-4 py-3 border-b border-[#FFFFFF1A] bg-[#1a1a1a33]">
                                <div className="flex items-center gap-2">
                                    <div className="w-2 h-2 rounded-full bg-[#3b82f6]"/>
                                    <span className="text-[#dddddd99] text-xs" style={{ fontFamily: 'Gilroy-Regular' }}>
                                        {locale.parking.public}: {formatPrice(data.pricing.public.hourly)}{locale.parking.perHour}
                                    </span>
                                </div>
                                <div className="flex items-center gap-2">
                                    <div className="w-2 h-2 rounded-full bg-[#eab308]"/>
                                    <span className="text-[#dddddd99] text-xs" style={{ fontFamily: 'Gilroy-Regular' }}>
                                        {locale.parking.reserved}: {formatPrice(data.pricing.reserved.weekly)}{locale.parking.perWeek}
                                    </span>
                                </div>
                                <div className="flex items-center gap-2">
                                    <div className="w-2 h-2 rounded-full bg-[#a855f7]"/>
                                    <span className="text-[#dddddd99] text-xs" style={{ fontFamily: 'Gilroy-Regular' }}>
                                        {locale.parking.vip}: {formatPrice(data.pricing.vip.purchase)}
                                    </span>
                                </div>
                            </div>

                            {/* Spots Grid */}
                            <div className="flex-1 overflow-y-auto p-3 custom-scrollbar">
                                <div className="grid grid-cols-4 gap-2">
                                    {filteredSpots.map((spot) => {
                                        const status = getSpotStatus(spot);
                                        const typeColor = getSpotTypeColor(spot.type);
                                        const isSelected = selectedSpot?.id === spot.id;

                                        return (
                                            <motion.div
                                                key={spot.id}
                                                whileHover={{ scale: 1.02 }}
                                                whileTap={{ scale: 0.98 }}
                                                onClick={() => handleSpotClick(spot)}
                                                className={`p-3 rounded-[0.25rem] cursor-pointer transition-all duration-200 border ${
                                                    !isSelected && 'bg-[#1a1a1a66] border-[#FFFFFF1A] hover:border-[#FFFFFF33]'
                                                }`}
                                                style={isSelected ? {
                                                    backgroundColor: `${themeSettings?.primaryColor}33`,
                                                    borderColor: themeSettings?.primaryColor
                                                } : undefined}
                                            >
                                                <div className="flex items-center gap-2 mb-2">
                                                    <div
                                                        className="w-2 h-2 rounded-full"
                                                        style={{ backgroundColor: typeColor }}
                                                    />
                                                    <span className="text-[#f2f2f2] text-sm font-semibold" style={{ fontFamily: 'Gilroy-SemiBold' }}>
                                                        {spot.label}
                                                    </span>
                                                </div>
                                                <div className="flex items-center justify-between">
                                                    <span className="text-xs" style={{ color: status.color, fontFamily: 'Gilroy-Medium' }}>
                                                        {status.text}
                                                    </span>
                                                    {spot.parkedVehicle && (
                                                        <span className="text-[#dddddd66] text-[10px] font-mono">
                                                            {spot.parkedVehicle.plate}
                                                        </span>
                                                    )}
                                                </div>
                                            </motion.div>
                                        );
                                    })}
                                </div>

                                {filteredSpots.length === 0 && (
                                    <div className="flex flex-col items-center justify-center h-full text-[#dddddd66]">
                                        <p className="text-sm" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.noSpotsFound}</p>
                                    </div>
                                )}
                            </div>
                        </div>
                    </div>
                </motion.div>
            </div>

            {/* Park Dialog */}
            <Dialog open={showParkDialog} onOpenChange={setShowParkDialog}>
                <DialogContent aria-describedby={undefined} className="bg-[#151419] border-[#FFFFFF1A] text-white max-w-md">
                    <DialogHeader>
                        <DialogTitle className="text-xl" style={{ fontFamily: 'Gilroy-SemiBold', color: themeSettings?.primaryColor }}>{locale.parking.parkTitle}</DialogTitle>
                    </DialogHeader>
                    <div className="space-y-4 py-4">
                        <div className="p-4 rounded-lg bg-[#1a1a1a66] border border-[#FFFFFF1A]">
                            <div className="flex justify-between mb-2">
                                <span className="text-[#dddddd99]" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.vehicle}</span>
                                <span className="text-white font-mono">{activeVehicle?.plate}</span>
                            </div>
                            <div className="flex justify-between">
                                <span className="text-[#dddddd99]" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.spot}</span>
                                <span style={{ fontFamily: 'Gilroy-SemiBold', color: themeSettings?.primaryColor }}>{selectedSpot?.label}</span>
                            </div>
                        </div>

                        {selectedSpot?.type === 'public' && (
                            <div>
                                <label className="text-sm text-[#dddddd99] mb-2 block" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.parkingDuration}</label>
                                <Select value={parkDuration} onValueChange={setParkDuration}>
                                    <SelectTrigger className="bg-[#1a1a1a66] border-[#FFFFFF1A] text-white">
                                        <SelectValue />
                                    </SelectTrigger>
                                    <SelectContent className="bg-[#151419] border-[#FFFFFF1A]">
                                        <SelectItem value="hourly">{locale.parking.oneHour} - {formatPrice(data.pricing.public.hourly)}</SelectItem>
                                        <SelectItem value="daily">{locale.parking.oneDay} - {formatPrice(data.pricing.public.daily)}</SelectItem>
                                        <SelectItem value="weekly">{locale.parking.oneWeek} - {formatPrice(data.pricing.public.weekly)}</SelectItem>
                                    </SelectContent>
                                </Select>
                            </div>
                        )}

                        <div className="p-3 rounded-lg border" style={{ backgroundColor: `${themeSettings?.primaryColor}1a`, borderColor: `${themeSettings?.primaryColor}33` }}>
                            <p className="text-sm" style={{ fontFamily: 'Gilroy-Regular', color: themeSettings?.primaryColor }}>{locale.parking.protectionMessage}</p>
                        </div>
                    </div>
                    <DialogFooter>
                        <Button variant="ghost" onClick={() => setShowParkDialog(false)} className="text-[#dddddd99]">
                            {locale.common.cancel}
                        </Button>
                        <Button
                            onClick={handleParkVehicle}
                            disabled={isProcessing}
                            className="border text-black"
                            style={{ fontFamily: 'Gilroy-Medium', backgroundColor: `${themeSettings?.primaryColor}cc`, borderColor: themeSettings?.primaryColor }}
                            onMouseEnter={(e) => e.currentTarget.style.backgroundColor = themeSettings?.primaryColor || '#BEEE11'}
                            onMouseLeave={(e) => e.currentTarget.style.backgroundColor = `${themeSettings?.primaryColor}cc`}
                        >
                            {isProcessing ? locale.parking.parking : `${locale.parking.park} ${selectedSpot?.type === 'public' ? `(${formatPrice(getParkingCost())})` : `(${locale.common.free})`}`}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            {/* Retrieve Dialog */}
            <Dialog open={showRetrieveDialog} onOpenChange={setShowRetrieveDialog}>
                <DialogContent aria-describedby={undefined} className="bg-[#151419] border-[#FFFFFF1A] text-white max-w-md">
                    <DialogHeader>
                        <DialogTitle className="text-xl" style={{ fontFamily: 'Gilroy-SemiBold', color: themeSettings?.primaryColor }}>{locale.parking.retrieveTitle}</DialogTitle>
                    </DialogHeader>
                    <div className="space-y-4 py-4">
                        <div className="p-4 rounded-lg bg-[#1a1a1a66] border border-[#FFFFFF1A]">
                            <div className="flex justify-between mb-2">
                                <span className="text-[#dddddd99]" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.vehicle}</span>
                                <span className="text-white font-mono">{selectedSpot?.parkedVehicle?.plate}</span>
                            </div>
                            <div className="flex justify-between">
                                <span className="text-[#dddddd99]" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.spot}</span>
                                <span style={{ fontFamily: 'Gilroy-SemiBold', color: themeSettings?.primaryColor }}>{selectedSpot?.label}</span>
                            </div>
                        </div>

                        {/* Overstay Fine Warning */}
                        {selectedSpot?.parkedVehicle?.plate && (() => {
                            const overstayInfo = getVehicleOverstayInfo(selectedSpot.parkedVehicle.plate);
                            if (overstayInfo?.isExpired && overstayInfo.overstayFine > 0) {
                                return (
                                    <div className="p-4 rounded-lg bg-[#dd3033]/10 border border-[#dd3033]/30">
                                        <div className="flex items-center gap-2 mb-2">
                                            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="#dd3033" strokeWidth="2">
                                                <path d="M12 9v4m0 4h.01M21 12a9 9 0 11-18 0 9 9 0 0118 0z"/>
                                            </svg>
                                            <span className="text-[#dd3033] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold' }}>{locale.parking.parkingExpired}</span>
                                        </div>
                                        <p className="text-[#dddddd99] text-sm mb-2" style={{ fontFamily: 'Gilroy-Regular' }}>
                                            {locale.parking.overstayMessage}
                                        </p>
                                        <div className="flex justify-between items-center mt-3 pt-3 border-t border-[#dd3033]/20">
                                            <span className="text-[#dddddd99]" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.overstayFine}</span>
                                            <span className="text-[#dd3033] text-lg font-bold" style={{ fontFamily: 'Gilroy-SemiBold' }}>
                                                ${overstayInfo.overstayFine.toLocaleString()}
                                            </span>
                                        </div>
                                    </div>
                                );
                            }
                            return null;
                        })()}
                    </div>
                    <DialogFooter>
                        <Button variant="ghost" onClick={() => setShowRetrieveDialog(false)} className="text-[#dddddd99]">
                            {locale.common.cancel}
                        </Button>
                        <Button
                            onClick={handleRetrieveVehicle}
                            disabled={isProcessing}
                            className="border text-black"
                            style={{ fontFamily: 'Gilroy-Medium', backgroundColor: `${themeSettings?.primaryColor}cc`, borderColor: themeSettings?.primaryColor }}
                            onMouseEnter={(e) => e.currentTarget.style.backgroundColor = themeSettings?.primaryColor || '#BEEE11'}
                            onMouseLeave={(e) => e.currentTarget.style.backgroundColor = `${themeSettings?.primaryColor}cc`}
                        >
                            {isProcessing ? locale.impound.retrieving : (() => {
                                const overstayInfo = selectedSpot?.parkedVehicle?.plate
                                    ? getVehicleOverstayInfo(selectedSpot.parkedVehicle.plate)
                                    : null;
                                if (overstayInfo?.isExpired && overstayInfo.overstayFine > 0) {
                                    return locale.parking.payFineAndRetrieve;
                                }
                                return locale.parking.retrieveVehicle;
                            })()}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            {/* Rent Dialog */}
            <Dialog open={showRentDialog} onOpenChange={setShowRentDialog}>
                <DialogContent aria-describedby={undefined} className="bg-[#151419] border-[#FFFFFF1A] text-white max-w-md">
                    <DialogHeader>
                        <DialogTitle className="text-[#eab308] text-xl" style={{ fontFamily: 'Gilroy-SemiBold' }}>{locale.parking.rentTitle}</DialogTitle>
                    </DialogHeader>
                    <div className="space-y-4 py-4">
                        <div className="p-4 rounded-lg bg-[#eab308]/10 border border-[#eab308]/20">
                            <p className="text-[#eab308] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold' }}>{locale.parking.spot} {selectedSpot?.label}</p>
                            <p className="text-[#dddddd99] text-sm" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.spotReservedForYou}</p>
                        </div>

                        <div>
                            <label className="text-sm text-[#dddddd99] mb-2 block" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.rentalDuration}</label>
                            <Select value={rentDuration} onValueChange={setRentDuration}>
                                <SelectTrigger className="bg-[#1a1a1a66] border-[#FFFFFF1A] text-white">
                                    <SelectValue />
                                </SelectTrigger>
                                <SelectContent className="bg-[#151419] border-[#FFFFFF1A]">
                                    <SelectItem value="weekly">{locale.parking.oneWeek} - {formatPrice(data.pricing.reserved.weekly)}</SelectItem>
                                    <SelectItem value="monthly">{locale.parking.oneMonth} - {formatPrice(data.pricing.reserved.monthly)}</SelectItem>
                                </SelectContent>
                            </Select>
                        </div>
                    </div>
                    <DialogFooter>
                        <Button variant="ghost" onClick={() => setShowRentDialog(false)} className="text-[#dddddd99]">
                            {locale.common.cancel}
                        </Button>
                        <Button
                            onClick={handleRentSpot}
                            disabled={isProcessing}
                            className="bg-[#eab308cc] border border-[#eab308] hover:bg-[#eab308] text-black"
                            style={{ fontFamily: 'Gilroy-Medium' }}
                        >
                            {isProcessing ? locale.parking.renting : `${locale.parking.rent} (${formatPrice(getRentCost())})`}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            {/* VIP Purchase Dialog */}
            <Dialog open={showVipDialog} onOpenChange={setShowVipDialog}>
                <DialogContent aria-describedby={undefined} className="bg-[#151419] border-[#FFFFFF1A] text-white max-w-md">
                    <DialogHeader>
                        <DialogTitle className="text-[#a855f7] text-xl" style={{ fontFamily: 'Gilroy-SemiBold' }}>{locale.parking.vipTitle}</DialogTitle>
                    </DialogHeader>
                    <div className="space-y-4 py-4">
                        <div className="p-4 rounded-lg bg-[#a855f7]/10 border border-[#a855f7]/20">
                            <p className="text-[#a855f7] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold' }}>{locale.parking.spot} {selectedSpot?.label}</p>
                            <p className="text-[#dddddd99] text-sm" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.spotYoursPermanently}</p>
                        </div>

                        <div className="text-center p-4 rounded-lg bg-[#1a1a1a66] border border-[#FFFFFF1A]">
                            <p className="text-[#dddddd99] text-sm mb-1" style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.oneTimePurchase}</p>
                            <p className="text-3xl font-bold text-[#a855f7]" style={{ fontFamily: 'Gilroy-SemiBold' }}>{formatPrice(data.pricing.vip.purchase)}</p>
                        </div>

                        <div className="p-3 rounded-lg border" style={{ backgroundColor: `${themeSettings?.primaryColor}1a`, borderColor: `${themeSettings?.primaryColor}33` }}>
                            <p className="text-sm" style={{ fontFamily: 'Gilroy-Regular', color: themeSettings?.primaryColor }}>{locale.parking.vipNeverExpire}</p>
                        </div>
                    </div>
                    <DialogFooter>
                        <Button variant="ghost" onClick={() => setShowVipDialog(false)} className="text-[#dddddd99]">
                            {locale.common.cancel}
                        </Button>
                        <Button
                            onClick={handlePurchaseVip}
                            disabled={isProcessing}
                            className="bg-[#a855f7cc] border border-[#a855f7] hover:bg-[#a855f7] text-white"
                            style={{ fontFamily: 'Gilroy-Medium' }}
                        >
                            {isProcessing ? locale.parking.purchasing : `${locale.parking.purchase} (${formatPrice(data.pricing.vip.purchase)})`}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            {/* Transfer Dialog */}
            <Dialog open={showTransferDialog} onOpenChange={setShowTransferDialog}>
                <DialogContent aria-describedby={undefined} className="bg-[#151419] border-[#FFFFFF1A] text-white max-w-md">
                    <DialogHeader>
                        <DialogTitle className="text-[#f59e0b] text-xl" style={{ fontFamily: 'Gilroy-SemiBold' }}>
                            {selectedSpot?.type === 'vip' ? locale.parking.transferSpotTitle : locale.parking.transferSpot}
                        </DialogTitle>
                    </DialogHeader>
                    <div className="space-y-4 py-4">
                        <div className="p-4 rounded-lg bg-[#f59e0b]/10 border border-[#f59e0b]/20">
                            <p className="text-[#f59e0b] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold' }}>
                                {selectedSpot?.label}
                            </p>
                            <p className="text-[#dddddd99] text-sm" style={{ fontFamily: 'Gilroy-Regular' }}>
                                {locale.parking.transferSpotDesc}
                            </p>
                        </div>

                        {/* Player Selection */}
                        <div>
                            <label className="text-sm text-[#dddddd99] mb-2 block" style={{ fontFamily: 'Gilroy-Regular' }}>
                                {locale.parking.selectPlayerToTransfer}
                            </label>
                            {loadingPlayers ? (
                                <div className="p-4 text-center text-[#dddddd66]">
                                    <span style={{ fontFamily: 'Gilroy-Regular' }}>{locale.common.loading}</span>
                                </div>
                            ) : nearbyPlayers.length === 0 ? (
                                <div className="p-4 text-center text-[#dddddd66] rounded-lg bg-[#1a1a1a66] border border-[#FFFFFF1A]">
                                    <span style={{ fontFamily: 'Gilroy-Regular' }}>{locale.parking.noPlayersNearby}</span>
                                </div>
                            ) : (
                                <div className="max-h-40 overflow-y-auto space-y-2 custom-scrollbar">
                                    {nearbyPlayers.map((player) => (
                                        <div
                                            key={player.id}
                                            onClick={() => setSelectedPlayer(player)}
                                            className={`p-3 rounded-lg cursor-pointer transition-all ${
                                                selectedPlayer?.id === player.id
                                                    ? 'bg-[#f59e0b]/20 border border-[#f59e0b]'
                                                    : 'bg-[#1a1a1a66] border border-[#FFFFFF1A] hover:border-[#f59e0b]/50'
                                            }`}
                                        >
                                            <div className="flex justify-between items-center">
                                                <span className="text-white" style={{ fontFamily: 'Gilroy-Medium' }}>
                                                    {player.name}
                                                </span>
                                                <span className="text-[#dddddd66] text-sm" style={{ fontFamily: 'Gilroy-Regular' }}>
                                                    {player.distance}m
                                                </span>
                                            </div>
                                        </div>
                                    ))}
                                </div>
                            )}
                        </div>

                        {/* Price Input (VIP only) */}
                        {selectedSpot?.type === 'vip' && (
                            <div>
                                <label className="text-sm text-[#dddddd99] mb-2 block" style={{ fontFamily: 'Gilroy-Regular' }}>
                                    {locale.parking.salePrice}
                                </label>
                                <div className="flex items-center gap-2">
                                    <span className="text-[#f59e0b] text-lg">$</span>
                                    <Input
                                        type="number"
                                        min="0"
                                        value={transferPrice}
                                        onChange={(e) => setTransferPrice(e.target.value)}
                                        className="bg-[#1a1a1a66] border-[#FFFFFF1A] text-white"
                                        placeholder="0"
                                    />
                                </div>
                            </div>
                        )}
                    </div>
                    <DialogFooter>
                        <Button variant="ghost" onClick={() => setShowTransferDialog(false)} className="text-[#dddddd99]">
                            {locale.common.cancel}
                        </Button>
                        <Button
                            onClick={handleTransferSpot}
                            disabled={isProcessing || !selectedPlayer}
                            className="bg-[#f59e0b]/80 border border-[#f59e0b] hover:bg-[#f59e0b] text-black"
                            style={{ fontFamily: 'Gilroy-Medium' }}
                        >
                            {isProcessing ? locale.common.loading : (
                                selectedSpot?.type === 'vip'
                                    ? (parseInt(transferPrice) > 0 ? `${locale.parking.sellFor} $${parseInt(transferPrice).toLocaleString()}` : locale.parking.transferFree)
                                    : locale.parking.transferSpot
                            )}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            <style>{`
                .custom-scrollbar::-webkit-scrollbar {
                    width: 4px;
                }
                .custom-scrollbar::-webkit-scrollbar-track {
                    background: transparent;
                }
                .custom-scrollbar::-webkit-scrollbar-thumb {
                    background: #BEEE11;
                    border-radius: 2px;
                }
            `}</style>
        </>
    );
}
