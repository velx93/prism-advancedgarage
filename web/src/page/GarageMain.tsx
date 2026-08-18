import { Input } from "../components/ui/input";
import { Button } from "../components/ui/button";
import { Card, CardContent } from "../components/ui/card";
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogFooter } from "../components/ui/dialog";
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from "../components/ui/select";
import { AlertTriangleIcon } from "lucide-react";
import { useState, useEffect } from 'react';
import { X } from "lucide-react";
import { motion } from "framer-motion";
import { fetchNui } from "../lib/fetchNui";
import { useLocale } from "../lib/LocaleContext";

interface NearbyPlayer {
    id: number;
    name: string;
    identifier: string;
    distance: number;
}


interface Vehicle {
    identifier: string;
    plate: string;
    model: string;
    garageType: 'car' | 'air' | 'boat' | 'impound' | 'depot';
    garageName: string;
    isFav: boolean;
    nickName: string;
    isStored: boolean;
    fuel: number;
    engine: number;
    body: number;
    vehicleName: string;
    last_used: string;
    isJobVehicle?: boolean;
    isGangVehicle?: boolean;
    vehicleSource?: 'preset' | 'personal' | 'society';
    maxUpgrades?: boolean;
    label?: string;
    // Parking fields
    isParked?: boolean;
    parkingLocation?: string;
    parkingSpot?: number;
    // Impound fields
    isImpounded?: boolean;
    impoundReason?: string;
    impoundCost?: number;
    impoundLocation?: string;
    impoundLocationLabel?: string;
    impoundedBy?: string;
    impoundedAt?: number;
    releaseTime?: number;
    retrievable?: boolean;
    canRetrieve?: boolean;
    // Insurance fields
    insurance?: {
        type: string;
        label: string;
        expires: string;
        color: string;
        coverage: number;
    };
}

interface InsuranceTier {
    name: string;
    label: string;
    price: number;
    impoundCoverage: number;
    color: string;
}

const getStatusColor = (value: number) => {
    if (value >= 70) return "#beee11";
    if (value >= 40) return "#c29720";
    return "#dd3033";
};

const formatDate = (timestamp: string | number, locale: any, isJobVehicle?: boolean, isGangVehicle?: boolean) => {
    if (isJobVehicle) return locale?.garage?.jobVehicle || 'Job Vehicle';
    if (isGangVehicle) return locale?.garage?.gangVehicle || 'Gang Vehicle';
    if (!timestamp) return locale?.garage?.notAvailable || 'N/A';
    const date = new Date(Number(timestamp));
    const day = String(date.getDate()).padStart(2, '0');
    const month = String(date.getMonth() + 1).padStart(2, '0');
    const year = date.getFullYear();
    return `${day}-${month}-${year}`;
};

const getVehicleKey = (vehicle: Vehicle): string => {
    if ((vehicle.isJobVehicle || vehicle.isGangVehicle) && vehicle.identifier) {
        return vehicle.identifier;
    }
    return vehicle.plate;
};

const getGarageLabel = (garages: { id: string; label: string }[], garageName: string, locale: any, isJobVehicle?: boolean, isGangVehicle?: boolean): string => {
    if (isJobVehicle) {
        const label = garageName || locale?.garage?.jobGarage || 'Job Garage';
        return label.length > 13 ? label.slice(0, 13) + '...' : label;
    }
    if (isGangVehicle) {
        const label = garageName || locale?.garage?.gangGarage || 'Gang Garage';
        return label.length > 13 ? label.slice(0, 13) + '...' : label;
    }
    if (garageName && garageName.startsWith('house_')) {
        const label = locale?.garage?.houseGarage || 'House Garage';
        return label.length > 13 ? label.slice(0, 13) + '...' : label;
    }
    const garage = garages?.find(g => g.id === garageName);
    const label = garage?.label || locale?.garage?.unknownGarage || 'Unknown Garage';
    return label.length > 13 ? label.slice(0, 13) + '...' : label;
};

const hexToRgb = (hex: string) => {
    const result = /^#?([a-f\d]{2})([a-f\d]{2})([a-f\d]{2})$/i.exec(hex);
    return result ? `${parseInt(result[1], 16)}, ${parseInt(result[2], 16)}, ${parseInt(result[3], 16)}` : '190, 238, 17';
};

const VehicleSilhouette = ({themeSettings}:{themeSettings:any}) => (
    <div className="flex items-center justify-center">
        <svg width="100" height="60" viewBox="0 0 100 60" fill="none" xmlns="http://www.w3.org/2000/svg">
            <path
                d="M10 38 L10 32 C10 30 11 28 13 28 L22 28 L28 18 C29 16 31 15 33 15 L52 15 C54 15 56 16 57 18 L65 28 L85 28 C88 28 90 30 90 33 L90 38"
                stroke={themeSettings?.primaryColor}
                strokeWidth="2"
                strokeLinecap="round"
                strokeLinejoin="round"
                fill="none"
            />
            <path d="M32 15 L30 28 M56 15 L62 28" stroke={themeSettings?.primaryColor} strokeWidth="1.5" strokeLinecap="round" opacity="0.6"/>
            <path d="M32 17 L30.5 26 L42 26 L42 17 Z" stroke={themeSettings?.primaryColor} strokeWidth="1.5" fill={themeSettings?.primaryColor} fillOpacity="0.1" strokeLinejoin="round"/>
            <path d="M44 17 L44 26 L58 26 L54 17 Z" stroke={themeSettings?.primaryColor} strokeWidth="1.5" fill={themeSettings?.primaryColor} fillOpacity="0.1" strokeLinejoin="round"/>
            <line x1="18" y1="38" x2="82" y2="38" stroke={themeSettings?.primaryColor} strokeWidth="2" strokeLinecap="round"/>
            <circle cx="25" cy="38" r="8" stroke={themeSettings?.primaryColor} strokeWidth="2" fill="none"/>
            <circle cx="25" cy="38" r="4" stroke={themeSettings?.primaryColor} strokeWidth="1.5" fill="none" opacity="0.5"/>
            <circle cx="25" cy="38" r="1.5" fill={themeSettings?.primaryColor}/>
            <circle cx="75" cy="38" r="8" stroke={themeSettings?.primaryColor} strokeWidth="2" fill="none"/>
            <circle cx="75" cy="38" r="4" stroke={themeSettings?.primaryColor} strokeWidth="1.5" fill="none" opacity="0.5"/>
            <circle cx="75" cy="38" r="1.5" fill={themeSettings?.primaryColor}/>
            <ellipse cx="88" cy="32" rx="2" ry="3" fill={themeSettings?.primaryColor} fillOpacity="0.8"/>
            <ellipse cx="12" cy="32" rx="1.5" ry="2.5" fill={themeSettings?.primaryColor} fillOpacity="0.6"/>
        </svg>
    </div>
);

const VehiclePlaceholder = ({themeSettings}:{themeSettings:any}) => (
    <motion.div
        className="flex items-center justify-center relative"
        initial={{ opacity: 0.6 }}
        animate={{ opacity: [0.6, 1, 0.6] }}
        transition={{ duration: 2.5, repeat: Infinity, ease: "easeInOut" }}
    >
        <svg width="100" height="60" viewBox="0 0 100 60" fill="none" xmlns="http://www.w3.org/2000/svg">
            <path
                d="M10 38 L10 32 C10 30 11 28 13 28 L22 28 L28 18 C29 16 31 15 33 15 L52 15 C54 15 56 16 57 18 L65 28 L85 28 C88 28 90 30 90 33 L90 38"
                stroke={themeSettings?.primaryColor}
                strokeWidth="2"
                strokeLinecap="round"
                strokeLinejoin="round"
                fill="none"
            />
            <path d="M32 15 L30 28 M56 15 L62 28" stroke={themeSettings?.primaryColor} strokeWidth="1.5" strokeLinecap="round" opacity="0.6"/>
            <path d="M32 17 L30.5 26 L42 26 L42 17 Z" stroke={themeSettings?.primaryColor} strokeWidth="1.5" fill={themeSettings?.primaryColor} fillOpacity="0.1" strokeLinejoin="round"/>
            <path d="M44 17 L44 26 L58 26 L54 17 Z" stroke={themeSettings?.primaryColor} strokeWidth="1.5" fill={themeSettings?.primaryColor} fillOpacity="0.1" strokeLinejoin="round"/>
            <line x1="18" y1="38" x2="82" y2="38" stroke={themeSettings?.primaryColor} strokeWidth="2" strokeLinecap="round"/>
            <circle cx="25" cy="38" r="8" stroke={themeSettings?.primaryColor} strokeWidth="2" fill="none"/>
            <circle cx="25" cy="38" r="4" stroke={themeSettings?.primaryColor} strokeWidth="1.5" fill="none" opacity="0.5"/>
            <circle cx="25" cy="38" r="1.5" fill={themeSettings?.primaryColor}/>
            <circle cx="75" cy="38" r="8" stroke={themeSettings?.primaryColor} strokeWidth="2" fill="none"/>
            <circle cx="75" cy="38" r="4" stroke={themeSettings?.primaryColor} strokeWidth="1.5" fill="none" opacity="0.5"/>
            <circle cx="75" cy="38" r="1.5" fill={themeSettings?.primaryColor}/>
            <ellipse cx="88" cy="32" rx="2" ry="3" fill={themeSettings?.primaryColor} fillOpacity="0.8"/>
            <ellipse cx="12" cy="32" rx="1.5" ry="2.5" fill={themeSettings?.primaryColor} fillOpacity="0.6"/>
        </svg>
        <motion.div
            className="absolute inset-0 flex items-center justify-center"
            initial={{ scale: 1, opacity: 0.9 }}
            animate={{ scale: [1, 1.1, 1], opacity: [0.9, 1, 0.9] }}
            transition={{ duration: 1.8, repeat: Infinity, ease: "easeInOut" }}
        >
            <span style={{
                color: '#BEEE11',
                fontSize: '24px',
                fontWeight: 'bold',
                textShadow: '0 0 10px rgba(190, 238, 17, 0.5)'
            }}>?</span>
        </motion.div>
    </motion.div>
);

const VehicleImage = ({ src, alt, useImages = true, themeSettings }: { src: string; alt: string; useImages?: boolean; themeSettings:any }) => {
    const [hasError, setHasError] = useState(false);

    if (!useImages) {
        return <VehicleSilhouette themeSettings={themeSettings} />;
    }

    if (hasError) {
        return <VehiclePlaceholder themeSettings={themeSettings} />;
    }

    return (
        <img
            className="max-w-full max-h-full object-contain"
            alt={alt}
            src={src}
            onError={() => setHasError(true)}
        />
    );
};

const GarageMain = ({data, closeGarage, themeSettings}:{data:any, closeGarage:()=>void, themeSettings:any}) => {
    const locale = useLocale();
    const [selectedVehicle, setSelectedVehicle] = useState<Vehicle | null>(null);
    const [isTransferOpen, setIsTransferOpen] = useState(false);
    const [transferType, setTransferType] = useState<'garage' | 'player' | ''>('');
    const [selectedGarage, setSelectedGarage] = useState('');
    const [selectedPlayer, setSelectedPlayer] = useState('');
    const [isEditNameOpen, setIsEditNameOpen] = useState(false);
    const [editedName, setEditedName] = useState('');
    const [vehicles, setVehicles] = useState<Vehicle[]>(data?.vehicles || []);
    const [searchQuery, setSearchQuery] = useState('');
    const [isReturnConfirmOpen, setIsReturnConfirmOpen] = useState(false);
    const [isTransferConfirmOpen, setIsTransferConfirmOpen] = useState(false);
    const ImageLoc = './vehicleImages'
    const useVehicleImages = data.useVehicleImages !== false

    const filteredAndSortedVehicles = vehicles
        .filter(vehicle => {
            if (!searchQuery) return true;
            const query = searchQuery.toLowerCase();
            const name = String(vehicle.nickName || vehicle.vehicleName || '').toLowerCase();
            const plate = (vehicle.plate || '').toLowerCase();
            return name.includes(query) || plate.includes(query);
        })
        .sort((a, b) => {
            if (a.isFav && !b.isFav) return -1;
            if (!a.isFav && b.isFav) return 1;
            return 0;
        });

    const garage_id:string = data.currentGarage?.key || "unknown_garage"
    const isImpoundGarage:boolean = data.isImpoundGarage || false
    const isPolice:boolean = data.isPolice || false
    const uniqueGarages:boolean = data.uniqueGarages || false
    const fees = data.fees || { returnVehicle: 0, transferVehicle: 0 }
    const isJobGarage:boolean = data.isJobGarage || false
    const isGangGarage:boolean = data.isGangGarage || false
    const jobGarageLocation = data.location || null
    const jobTagColor:string = data.jobTagColor || '#3b82f6'
    const gangTagColor:string = data.gangTagColor || '#9333ea'

    const currentGarageType = data.currentGarage?.garageType || data.location?.garageType || 'car';
    const transferableGarages = (data.garages || [])
        .filter((g: { id: string; label: string; garageType?: string }) => {
            const gType = g.garageType || 'car';
            if (gType !== currentGarageType) return false;
            if (selectedVehicle && g.id === selectedVehicle.garageName) return false;
            return true;
        })
        .map((g: { id: string; label: string }) => ({ id: g.id, name: g.label }));

    const playerTransferEnabled = data.playerTransferEnabled || false;
    const [players, setPlayers] = useState<NearbyPlayer[]>([]);
    const [isLoadingPlayers, setIsLoadingPlayers] = useState(false);
    const [canTransferVehicle, setCanTransferVehicle] = useState(true);
    const [isPlayerTransferConfirmOpen, setIsPlayerTransferConfirmOpen] = useState(false);
    const [isInsuranceOpen, setIsInsuranceOpen] = useState(false);
    const [isInsuranceDetailsOpen, setIsInsuranceDetailsOpen] = useState(false);
    const [selectedInsuranceTier, setSelectedInsuranceTier] = useState<string>('');
    const [isInsuranceLoading, setIsInsuranceLoading] = useState(false);

    const insuranceEnabled = data.insuranceEnabled || false;
    const insuranceTiers: InsuranceTier[] = data.insuranceTiers || [];
    const isHouseGarage = data.isHouseGarage || false;
    const houseId = data.houseId || null;
    const houseSpawnCoords = data.spawnCoords || null;

    const fetchNearbyPlayers = () => {
        if (!playerTransferEnabled) return;
        setIsLoadingPlayers(true);
        fetchNui<{ players: NearbyPlayer[] }>('getNearbyPlayers', {}).then((response) => {
            setPlayers(response.players || []);
            setIsLoadingPlayers(false);
        }).catch(() => {
            setPlayers([]);
            setIsLoadingPlayers(false);
        });
    };

    const checkCanTransferVehicle = (plate: string, model: string) => {
        if (!playerTransferEnabled) return;
        fetchNui<{ canTransfer: boolean; reason?: string }>('canTransferVehicle', { plate, model }).then((response) => {
            setCanTransferVehicle(response.canTransfer);
        }).catch(() => {
            setCanTransferVehicle(true);
        });
    };

    useEffect(() => {
        if (transferType === 'player' && playerTransferEnabled) {
            fetchNearbyPlayers();
            if (selectedVehicle) {
                checkCanTransferVehicle(selectedVehicle.plate, selectedVehicle.model);
            }
        }
    }, [transferType]);

    const handleRetrieveImpoundedVehicle = () => {
        if (!selectedVehicle || !selectedVehicle.isImpounded) return;
        if (!isPolice && (!selectedVehicle.canRetrieve || !selectedVehicle.retrievable)) return;

        const plateToRemove = selectedVehicle.plate;

        fetchNui<{ success: boolean }>('retrieveImpoundedVehicle', {
            plate: plateToRemove,
            locationKey: garage_id
        }).then((response) => {
            if (response.success) {
                setVehicles(prev => prev.filter(v => v.plate !== plateToRemove));
                setSelectedVehicle(null);
                closeGarage();
            }
        });
    };

    const handleReturnImpoundedToGarage = () => {
        if (!selectedVehicle || !selectedVehicle.isImpounded) return;

        const plateToRemove = selectedVehicle.plate;

        fetchNui<{ success: boolean }>('returnImpoundedToGarage', {
            plate: plateToRemove
        }).then((response) => {
            if (response.success) {
                setVehicles(prev => prev.filter(v => v.plate !== plateToRemove));
                setSelectedVehicle(null);
            }
        });
    };

    const handleTransferClick = () => {
        if (transferType === 'garage' && selectedGarage && selectedVehicle) {
            if (fees.transferVehicle > 0) {
                setIsTransferConfirmOpen(true);
            } else {
                executeTransfer();
            }
        } else if (transferType === 'player' && selectedPlayer && selectedVehicle) {
            setIsPlayerTransferConfirmOpen(true);
        }
    };

    const executeTransfer = () => {
        if (transferType === 'garage' && selectedGarage && selectedVehicle) {
            fetchNui<{ success: boolean; plate?: string; newGarageName?: string }>('transferVehicleToGarage', {
                vehicle: selectedVehicle,
                targetGarageId: selectedGarage
            }).then((response) => {
                if (response.success && response.plate && response.newGarageName) {
                    setVehicles(prev => prev.map(v =>
                        v.plate === response.plate
                            ? { ...v, garageName: response.newGarageName! }
                            : v
                    ));
                    if (selectedVehicle?.plate === response.plate) {
                        setSelectedVehicle(prev => prev ? { ...prev, garageName: response.newGarageName! } : null);
                    }
                }
            });
        }
        setTransferType('');
        setSelectedGarage('');
        setSelectedPlayer('');
        setIsTransferOpen(false);
        setIsTransferConfirmOpen(false);
    };

    const executePlayerTransfer = () => {
        if (selectedPlayer && selectedVehicle) {
            const plateToRemove = selectedVehicle.plate;
            fetchNui<{ success: boolean; plate?: string }>('transferVehicleToPlayer', {
                plate: selectedVehicle.plate,
                targetPlayerId: selectedPlayer,
                model: selectedVehicle.model
            }).then((response) => {
                if (response.success) {
                    setVehicles(prev => prev.filter(v => v.plate !== plateToRemove));
                    setSelectedVehicle(null);
                }
            });
        }
        setTransferType('');
        setSelectedGarage('');
        setSelectedPlayer('');
        setIsTransferOpen(false);
        setIsPlayerTransferConfirmOpen(false);
    };

    const handleReturnClick = () => {
        if (selectedVehicle && !selectedVehicle.isStored) {
            if (fees.returnVehicle > 0) {
                setIsReturnConfirmOpen(true);
            } else {
                executeReturn();
            }
        }
    };

    const executeReturn = () => {
        if (selectedVehicle) {
            fetchNui<{ success: boolean; plate?: string }>('returnVehicle', {
                vehicle: selectedVehicle
            }).then((response) => {
                if (response.success && response.plate) {
                    setVehicles(prev => prev.map(v =>
                        v.plate === response.plate
                            ? { ...v, isStored: true }
                            : v
                    ));
                    if (selectedVehicle?.plate === response.plate) {
                        setSelectedVehicle(prev => prev ? { ...prev, isStored: true } : null);
                    }
                }
            });
        }
        setIsReturnConfirmOpen(false);
    };

    const getDisplayName = (vehicle: Vehicle | null) => {
        if (!vehicle) return '';
        if (vehicle.isJobVehicle && vehicle.label) return vehicle.label;
        return vehicle.nickName && vehicle.nickName !== '' ? vehicle.nickName : vehicle.vehicleName;
    };

    const handleEditName = () => {
        fetchNui<{ success: boolean; newName?: string; plate?: string }>('renameVehicle', {newName: editedName, vehicle: selectedVehicle}).then((response) => {
            if (response.success && response.newName && response.plate) {
                setVehicles(prev => prev.map(v =>
                    v.plate === response.plate
                        ? { ...v, nickName: response.newName! }
                        : v
                ));
                if (selectedVehicle?.plate === response.plate) {
                    setSelectedVehicle(prev => prev ? { ...prev, nickName: response.newName! } : null);
                }
            }
            closeEditName();
        });
    };

    const closeEditName = () => {
        setEditedName('');
        setIsEditNameOpen(false);
    };

    const ToggleFav = (vehicle: Vehicle) => {
        fetchNui<{ success: boolean; isFav?: boolean; plate?: string }>('toggleFav', {vehicle: vehicle}).then((response) => {
            if (response.success && response.isFav !== undefined && response.plate) {
                setVehicles(prev => prev.map(v =>
                    v.plate === response.plate
                        ? { ...v, isFav: response.isFav! }
                        : v
                ));
                if (selectedVehicle?.plate === response.plate) {
                    setSelectedVehicle(prev => prev ? { ...prev, isFav: response.isFav! } : null);
                }
            }
        });
    }

    const driveVehicle = (vehicle: Vehicle) => {
        const payload: any = { vehicle: vehicle, garageId: garage_id };
        if (isHouseGarage && houseId) {
            payload.isHouseGarage = true;
            payload.houseId = houseId;
            payload.spawnCoords = houseSpawnCoords;
        }
        fetchNui<{ success: boolean; plate?: string }>('driveVehicle', payload).then((response) => {
            if (response.success && response.plate) {
                setVehicles(prev => prev.map(v =>
                    v.plate === response.plate
                        ? { ...v, isStored: false }
                        : v
                ));
                setSelectedVehicle(null);
                closeGarage();
            }
        });
    }

    const spawnJobVehicle = (vehicle: Vehicle) => {
        if (!jobGarageLocation?.spawnCoords) return;

        fetchNui<{ success: boolean; plate?: string }>('spawnJobVehicle', {
            vehicle: vehicle,
            spawnCoords: jobGarageLocation.spawnCoords,
            garageKey: garage_id
        }).then((response) => {
            if (response.success) {
                if (vehicle.vehicleSource !== 'preset') {
                    setVehicles(prev => prev.map(v =>
                        v.plate === vehicle.plate
                            ? { ...v, isStored: false }
                            : v
                    ));
                }
                setSelectedVehicle(null);
                closeGarage();
            }
        });
    }

    const spawnGangVehicle = (vehicle: Vehicle) => {
        if (!jobGarageLocation?.spawnCoords) return;

        fetchNui<{ success: boolean; plate?: string }>('spawnGangVehicle', {
            vehicle: vehicle,
            spawnCoords: jobGarageLocation.spawnCoords,
            garageKey: garage_id
        }).then((response) => {
            if (response.success) {
                if (vehicle.vehicleSource !== 'preset') {
                    setVehicles(prev => prev.map(v =>
                        v.plate === vehicle.plate
                            ? { ...v, isStored: false }
                            : v
                    ));
                }
                setSelectedVehicle(null);
                closeGarage();
            }
        });
    }

    const handleCancel = () => {
        setTransferType('');
        setSelectedGarage('');
        setSelectedPlayer('');
        setIsTransferOpen(false);
    };

    const handlePurchaseInsurance = () => {
        if (!selectedVehicle || !selectedInsuranceTier) return;
        setIsInsuranceLoading(true);
        fetchNui<{ success: boolean; insurance?: Vehicle['insurance'] }>('purchaseInsurance', {
            plate: selectedVehicle.plate,
            tier: selectedInsuranceTier
        }).then((response) => {
            if (response.success && response.insurance) {
                setVehicles(prev => prev.map(v =>
                    v.plate === selectedVehicle.plate
                        ? { ...v, insurance: response.insurance }
                        : v
                ));
                setSelectedVehicle(prev => prev ? { ...prev, insurance: response.insurance } : null);
                setIsInsuranceOpen(false);
                setSelectedInsuranceTier('');
            }
            setIsInsuranceLoading(false);
        }).catch(() => {
            setIsInsuranceLoading(false);
        });
    };

    const handleCancelInsurance = () => {
        if (!selectedVehicle) return;
        fetchNui<{ success: boolean }>('cancelInsurance', {
            plate: selectedVehicle.plate
        }).then((response) => {
            if (response.success) {
                setVehicles(prev => prev.map(v =>
                    v.plate === selectedVehicle.plate
                        ? { ...v, insurance: undefined }
                        : v
                ));
                setSelectedVehicle(prev => prev ? { ...prev, insurance: undefined } : null);
            }
        });
    };

    return (
        <>
            <div className="fixed inset-0 w-screen h-screen overflow-hidden">
                <svg
                    className="w-full h-full"
                    viewBox="0 0 1920 1080"
                    preserveAspectRatio="xMidYMid slice"
                    fill="none"
                    xmlns="http://www.w3.org/2000/svg"
                >
                    <g opacity="0.6">
                        <rect width="1920" height="1080" fill="url(#paint0_radial_686_5028)" fill-opacity="0.9"/>
                        <rect width="1920" height="1080" transform="matrix(1 0 0 -1 0 1080)" fill="url(#paint1_radial_686_5028)" fill-opacity="0.9"/>
                        <rect width="1920" height="1080" fill="url(#paint2_radial_686_5028)"/>
                        <rect width="1920" height="1080" fill="url(#paint3_radial_686_5028)"/>
                        <rect opacity="0.4" width="1920" height="1080" fill="url(#paint4_radial_686_5028)"/>
                    </g>
                    <defs>
                        <radialGradient id="paint0_radial_686_5028" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(319.5 2147) rotate(-92.5585) scale(1534.53 2656.57)">
                            <stop stop-color={themeSettings?.primaryColor}/>
                            <stop offset="1" stop-color={themeSettings?.primaryColor} stop-opacity="0"/>
                        </radialGradient>
                        <radialGradient id="paint1_radial_686_5028" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(-166 839) rotate(-30.9807) scale(580.866 1005.59)">
                            <stop stop-color={themeSettings?.primaryColor}/>
                            <stop offset="1" stop-color={themeSettings?.primaryColor} stop-opacity="0"/>
                        </radialGradient>
                        <radialGradient id="paint2_radial_686_5028" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(-147.5 835) rotate(-22.9584) scale(1816.38 3144.51)">
                            <stop stop-color="#0E081D"/>
                            <stop offset="1" stop-color="#0E081D" stop-opacity="0"/>
                        </radialGradient>
                        <radialGradient id="paint3_radial_686_5028" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(-147.5 835) rotate(-22.9584) scale(1816.38 3144.51)">
                            <stop stop-color="#151419"/>
                            <stop offset="1" stop-color="#151419" stop-opacity="0"/>
                        </radialGradient>
                        <radialGradient id="paint4_radial_686_5028" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(-147.5 835) rotate(-22.9584) scale(1816.38 3144.51)">
                            <stop stop-color="#151419"/>
                            <stop offset="1" stop-color="#151419" stop-opacity="0"/>
                        </radialGradient>
                    </defs>
                </svg>
            </div>

            <motion.div
                initial={{ opacity: 0, y: -20 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ duration: 0.4, ease: "easeOut" }}
                className="absolute top-[2.188rem] left-1/2 -translate-x-1/2"
            >
                <img src="./logo.png" alt="serverlogo" className="w-[3.75rem] h-[3.75rem]" />
            </motion.div>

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
                    <div className="font-[300] text-[#F2F2F2] text-[1.125rem]" style={{
                        fontFamily: 'Gilroy-SemiBold'
                    }}>
                        {isJobGarage ? (jobGarageLocation?.label || locale.garage.jobGarage) : isGangGarage ? (jobGarageLocation?.label || locale.garage.gangGarage) : (data.currentGarage?.label || locale.garage.mainGarage)}
                    </div>

                    <div className="w-full flex flex-row gap-3">
                        <div className="flex relative gap-[10px] grow rounded-[0.188rem] h-[2rem] border border-solid border-[#FFFFFF1A] overflow-hidden">
                            <div className="bg-[#2D2B36CC] relative -top-[1px] rounded-l-[0.25rem] w-[2rem] h-[2rem] flex items-center justify-center">
                                <svg width="14" height="14" viewBox="0 0 14 14" fill="none" xmlns="http://www.w3.org/2000/svg">
                                    <path d="M13.2501 13.2501L10.1739 10.1739M10.1739 10.1739C10.7001 9.64764 11.1175 9.02294 11.4023 8.33541C11.687 7.64788 11.8336 6.91099 11.8336 6.16681C11.8336 5.42264 11.687 4.68575 11.4023 3.99822C11.1175 3.31069 10.7001 2.68598 10.1739 2.15977C9.64764 1.63356 9.02294 1.21614 8.33541 0.93136C7.64788 0.646576 6.91099 0.5 6.16681 0.5C5.42264 0.5 4.68575 0.646576 3.99822 0.93136C3.31069 1.21614 2.68598 1.63356 2.15977 2.15977C1.09704 3.2225 0.5 4.66388 0.5 6.16681C0.5 7.66974 1.09704 9.11112 2.15977 10.1739C3.2225 11.2366 4.66388 11.8336 6.16681 11.8336C7.66974 11.8336 9.11112 11.2366 10.1739 10.1739Z" stroke="#DDDDDD" stroke-opacity="0.4" stroke-linecap="round" stroke-linejoin="round"/>
                                </svg>
                            </div>
                            <Input
                                placeholder={locale.garage.searchPlaceholder}
                                value={searchQuery}
                                onChange={(e) => setSearchQuery(e.target.value)}
                                className="border-0 bg-transparent h-auto p-0 [font-family:'Gilroy-Medium'] font-[500] text-[#dddddd80] text-xs tracking-[-0.24px] focus-visible:ring-0 focus-visible:ring-offset-0"
                            />
                        </div>
                        {/* Go Inside button - only for car garages with shell support */}
                        {!isImpoundGarage && !isJobGarage && !isGangGarage && currentGarageType === 'car' && data.currentGarage?.shellType && (
                            <Button
                                className="w-[100px] h-[2rem] gap-[3px] rounded border border-solid shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_38.4px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-[400] text-[#1c1c1c] text-[13px]"
                                style={{
                                    backgroundColor: `${themeSettings?.primaryColor}cc`,
                                    borderColor: themeSettings?.primaryColor,
                                }}
                                onMouseEnter={(e) => e.currentTarget.style.backgroundColor = themeSettings?.primaryColor}
                                onMouseLeave={(e) => e.currentTarget.style.backgroundColor = `${themeSettings?.primaryColor}cc`}
                                onClick={() => {
                                    fetchNui('enterGarageShell', {
                                        garageKey: garage_id,
                                        vehicles: vehicles
                                    });
                                }}
                            >
                                <img
                                    className="w-[22px] h-[22px]"
                                    alt="Garage icon"
                                    src="./material-symbols-light-garage-door.svg"
                                />
                                {locale.garage.goInside}
                            </Button>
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
                                onClick={() => closeGarage()}
                            >
                                <svg className="group-hover:rotate-90 transition-transform duration-300" width="13" height="13" viewBox="0 0 13 13" fill="none" xmlns="http://www.w3.org/2000/svg">
                                    <path d="M12.3535 0.353577L6.35352 6.35358M0.353516 12.3536L6.35352 6.35358M6.35352 6.35358L0.353516 0.353577L12.3535 12.3536" stroke="white"/>
                                </svg>
                            </div>
                        </div>
                    </div>

                    <div className="w-[80rem] flex flex-row gap-3">
                        <div className="w-[23.125rem] h-[41.125rem] flex flex-col pb-[0.938rem] border border-solid border-[#FFFFFF1A] rounded-[0.188rem] relative">
                            {selectedVehicle ? (
                                <>
                                    <div className="w-full flex flex-row items-center h-[6.738rem] border-b border-solid border-[#FFFFFF1A]">
                                        <div className="w-[129px] h-[93px] flex-shrink-0 flex items-center justify-center pl-[10px] pr-5">
                                            <VehicleImage
                                                alt={selectedVehicle?.vehicleName}
                                                src={`${ImageLoc}/${String(selectedVehicle.vehicleName || '').toLowerCase()}.png`}
                                                useImages={useVehicleImages}
                                                themeSettings={themeSettings}
                                            />
                                        </div>

                                        <div className="flex flex-col items-start justify-center gap-1">
                                            <div className="relative font-[400] text-[#DDDDDDB2] [text-shadow:0px_4px_8px_#00000026] leading-none" style={{
                                                fontFamily: 'Gilroy-Regular'
                                            }}>
                                                {selectedVehicle?.garageType ? selectedVehicle?.garageType.charAt(0).toUpperCase() + selectedVehicle?.garageType.slice(1) : ''}
                                            </div>

                                            <div className="flex gap-2 flex-row">
                                                <div className="[text-shadow:0px_4px_8px_#00000026] text-[#F2F2F2] font-[400] leading-none" style={{
                                                    fontFamily: 'Gilroy-SemiBold'
                                                }}>
                                                    {getDisplayName(selectedVehicle)}
                                                </div>

                                                {!selectedVehicle?.isJobVehicle && !selectedVehicle?.isGangVehicle && (
                                                    <>
                                                        <svg
                                                            className="mt-[0.09rem] ml-[0.4rem] cursor-pointer"
                                                            width="15"
                                                            height="15"
                                                            viewBox="0 0 15 15"
                                                            fill="none"
                                                            xmlns="http://www.w3.org/2000/svg"
                                                            onClick={() => {
                                                                setEditedName(selectedVehicle?.nickName || selectedVehicle?.vehicleName || '');
                                                                setIsEditNameOpen(true);
                                                            }}
                                                            onMouseEnter={(e) => e.currentTarget.querySelector('path')?.setAttribute('fill', themeSettings?.primaryColor)}
                                                            onMouseLeave={(e) => e.currentTarget.querySelector('path')?.setAttribute('fill', '#CCCCCC')}
                                                        >
                                                            <path className="transition-colors" d="M12.2409 0.617487C12.0453 0.421734 11.8131 0.266441 11.5575 0.160489C11.302 0.0545355 11.028 0 10.7513 0C10.4746 0 10.2007 0.0545355 9.94507 0.160489C9.68948 0.266441 9.45728 0.421734 9.26175 0.617487L1.34068 8.53909C1.10497 8.77481 0.933538 9.06731 0.843538 9.38874L0.014788 12.3486C-0.00435998 12.4172 -0.00492283 12.4896 0.0131573 12.5585C0.0312375 12.6274 0.0673106 12.6903 0.11768 12.7407C0.16805 12.791 0.230905 12.8271 0.299806 12.8452C0.368707 12.8633 0.441176 12.8627 0.509788 12.8436L3.46907 12.0148C3.79072 11.9255 4.08366 11.7542 4.31925 11.5177L12.2409 3.59606C12.4365 3.40054 12.5918 3.16837 12.6977 2.91283C12.8036 2.65729 12.8581 2.38339 12.8581 2.10677C12.8581 1.83016 12.8036 1.55625 12.6977 1.30071C12.5918 1.04517 12.4365 0.813008 12.2409 0.617487ZM9.83014 1.18534C10.0745 0.941037 10.4059 0.803815 10.7515 0.803865C11.097 0.803915 11.4284 0.941233 11.6727 1.18561C11.917 1.42999 12.0543 1.76141 12.0542 2.10696C12.0542 2.45251 11.9168 2.78389 11.6725 3.0282L10.8475 3.85267L9.00514 2.00981L9.83014 1.18534ZM8.43729 2.5782L10.2801 4.42106L3.75086 10.9498C3.61296 11.0886 3.44123 11.1891 3.25264 11.2412L0.980681 11.8771L1.61657 9.6057C1.66942 9.4174 1.76977 9.24584 1.908 9.10749L8.43729 2.5782Z" fill="#CCCCCC" fillOpacity="0.7"/>
                                                        </svg>

                                                        <svg
                                                            onClick={() => ToggleFav(selectedVehicle)}
                                                            className="cursor-pointer"
                                                            width="17"
                                                            height="17"
                                                            viewBox="0 0 17 17"
                                                            fill="none"
                                                            xmlns="http://www.w3.org/2000/svg"
                                                            onMouseEnter={(e) => !selectedVehicle?.isFav && e.currentTarget.querySelector('path')?.setAttribute('fill', themeSettings?.primaryColor)}
                                                            onMouseLeave={(e) => !selectedVehicle?.isFav && e.currentTarget.querySelector('path')?.setAttribute('fill', '#CCCCCC')}
                                                        >
                                                            <path className="transition-colors" d="M7.72199 2.15513C8.04039 1.51055 8.95981 1.51055 9.2782 2.15513L10.9966 5.6373L14.8393 6.19582C15.5512 6.29923 15.8356 7.17403 15.3203 7.67588L12.5401 10.3863L13.1963 14.2138C13.3178 14.9221 12.5737 15.4629 11.9373 15.1283L8.5001 13.3213L5.06291 15.1283C4.42647 15.4629 3.68237 14.9225 3.80385 14.2134L4.46047 10.3863L1.67991 7.67588C1.1646 7.17403 1.44899 6.29923 2.16051 6.19582L6.00322 5.6373L7.72199 2.15513ZM8.5001 2.57942L6.79301 6.0375C6.73076 6.16361 6.63879 6.2727 6.52503 6.35537C6.41126 6.43805 6.2791 6.49183 6.13993 6.51209L2.32343 7.06707L5.08522 9.75909C5.18595 9.85732 5.26128 9.97858 5.30471 10.1124C5.34815 10.2462 5.35839 10.3886 5.33456 10.5273L4.68289 14.3282L8.09635 12.5336C8.22086 12.4682 8.35943 12.434 8.5001 12.434C8.64077 12.434 8.77933 12.4682 8.90385 12.5336L12.3173 14.3282L11.6656 10.5273C11.6418 10.3886 11.652 10.2462 11.6955 10.1124C11.7389 9.97858 11.8142 9.85732 11.915 9.75909L14.6768 7.06742L10.8603 6.5128C10.721 6.49259 10.5888 6.43883 10.475 6.35616C10.3611 6.27348 10.2691 6.16437 10.2068 6.03821L8.5001 2.57942Z" fill={selectedVehicle?.isFav ? themeSettings?.primaryColor : "#CCCCCC"} fillOpacity={selectedVehicle?.isFav ? 1 : 0.7}/>
                                                        </svg>
                                                    </>
                                                )}

                                                {selectedVehicle?.isJobVehicle && (
                                                    <div
                                                        className="flex items-center gap-1 ml-2 px-2 py-0.5 rounded bg-opacity-20 border border-opacity-40"
                                                        style={{
                                                            backgroundColor: `${jobTagColor}33`,
                                                            borderColor: `${jobTagColor}66`
                                                        }}
                                                    >
                                                        <span className="text-[10px] font-medium" style={{ fontFamily: 'Gilroy-Medium', color: jobTagColor }}>
                                                            JOB
                                                        </span>
                                                    </div>
                                                )}
                                                {selectedVehicle?.isGangVehicle && (
                                                    <div
                                                        className="flex items-center gap-1 ml-2 px-2 py-0.5 rounded bg-opacity-20 border border-opacity-40"
                                                        style={{
                                                            backgroundColor: `${gangTagColor}33`,
                                                            borderColor: `${gangTagColor}66`
                                                        }}
                                                    >
                                                        <span className="text-[10px] font-medium" style={{ fontFamily: 'Gilroy-Medium', color: gangTagColor }}>
                                                            GANG
                                                        </span>
                                                    </div>
                                                )}
                                            </div>

                                            <div className="w-[8.125rem] mt-[0.5rem] h-[1.625rem] flex items-center justify-center  border-t-[0.5px] border-[#99999933] rounded-[0.25rem] " style={{
                                                background: `radial-gradient(79.03% 79.03% at 50% 20.97%, rgba(255, 255, 255, 0.05) 0%, rgba(153, 153, 153, 0.0125) 100%),
                                                            linear-gradient(180deg, rgba(255, 255, 255, 0.11) -35.33%, rgba(255, 255, 255, 0) 50%)`,
                                                boxShadow: '0px 4px 8px 0px #0000002E'

                                            }}>
                                                <div className="font-[400] text-[#DDDDDD99] text-[0.875rem]" style={{
                                                    fontFamily: 'Gilroy-Medium'
                                                }}>
                                                    {selectedVehicle?.plate}
                                                </div>
                                            </div>
                                        </div>
                                    </div>

                                    <div className="inline-flex flex-col items-start gap-5 px-[15px] py-7 relative flex-[0_0_auto]">
                                        {selectedVehicle?.isImpounded ? (
                                            <>
                                                <div className="items-center gap-3 inline-flex relative flex-[0_0_auto]">
                                                    <svg width="18" height="18" viewBox="0 0 18 18" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M5.6428 10.6174V9.66148H12.3563V10.6174H5.6428ZM5.6428 13.5587V12.6028H12.3563V13.5587H5.6428ZM5.6428 16.5V15.5441H12.3563V16.5H5.6428ZM8.99954 1.5L17 8.63198H14.5709V16.5H13.6423V7.67703H4.35674V16.5H3.42818V8.63293H1L8.99954 1.5Z" fill="#DE3134" fillOpacity="0.9"/>
                                                    </svg>


                                                    <div className="flex-col items-start gap-px inline-flex relative flex-[0_0_auto]">
                                                        <div className="relative w-fit mt-[-1.00px] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Regular',Helvetica] font-normal text-[#dddddd99] text-[11px] tracking-[0] leading-[normal] whitespace-nowrap">
                                                            {locale.impound.impoundLocationLabel}
                                                        </div>
                                                        <div className="flex items-center gap-1">
                                                            <div className="[text-shadow:0px_4px_8px_#00000026] text-[#f2f2f2] text-sm tracking-[0.28px] relative w-fit [font-family:'Gilroy-SemiBold',Helvetica]  leading-[normal]">
                                                                {selectedVehicle?.impoundLocationLabel || selectedVehicle?.impoundLocation || locale.common.unknown}
                                                            </div>
                                                            <svg width="16" height="16" viewBox="0 0 16 16" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                                <path d="M8.62501 11C8.62501 11.1657 8.55917 11.3247 8.44196 11.4419C8.32475 11.5591 8.16577 11.625 8.00001 11.625C7.83425 11.625 7.67528 11.5591 7.55807 11.4419C7.44086 11.3247 7.37501 11.1657 7.37501 11C7.37501 10.8342 7.44086 10.6753 7.55807 10.558C7.67528 10.4408 7.83425 10.375 8.00001 10.375C8.16577 10.375 8.32475 10.4408 8.44196 10.558C8.55917 10.6753 8.62501 10.8342 8.62501 11ZM8.00001 4.49998C7.8674 4.49998 7.74023 4.55266 7.64646 4.64643C7.55269 4.7402 7.50001 4.86737 7.50001 4.99998V8.99998C7.50001 9.13259 7.55269 9.25977 7.64646 9.35354C7.74023 9.4473 7.8674 9.49998 8.00001 9.49998C8.13262 9.49998 8.2598 9.4473 8.35357 9.35354C8.44734 9.25977 8.50001 9.13259 8.50001 8.99998V4.99998C8.50001 4.86737 8.44734 4.7402 8.35357 4.64643C8.2598 4.55266 8.13262 4.49998 8.00001 4.49998ZM6.46801 1.90448C7.13401 0.699482 8.86601 0.699482 9.53201 1.90448L14.7785 11.404C15.423 12.57 14.579 14 13.247 14H2.75351C1.42101 14 0.577513 12.57 1.22151 11.404L6.46801 1.90448ZM8.65651 2.38798C8.59169 2.27064 8.4966 2.17281 8.38114 2.10468C8.26568 2.03656 8.13407 2.00062 8.00001 2.00062C7.86595 2.00062 7.73434 2.03656 7.61888 2.10468C7.50342 2.17281 7.40833 2.27064 7.34351 2.38798L2.09701 11.8875C2.03397 12.0017 2.0018 12.1303 2.00367 12.2607C2.00554 12.3911 2.04138 12.5188 2.10767 12.6311C2.17396 12.7435 2.26839 12.8366 2.38165 12.9013C2.49491 12.9659 2.62308 13 2.75351 13H13.247C13.3774 13 13.5056 12.9659 13.6189 12.9013C13.7321 12.8366 13.8266 12.7435 13.8929 12.6311C13.9591 12.5188 13.995 12.3911 13.9969 12.2607C13.9987 12.1303 13.9666 12.0017 13.9035 11.8875L8.65651 2.38798Z" fill="#DE3134" fillOpacity="0.9"/>
                                                            </svg>
                                                        </div>
                                                    </div>
                                                </div>
                                            </>
                                        ) : (
                                            <>
                                                <div className="items-center gap-3 inline-flex relative flex-[0_0_auto]">
                                                    <svg width="16" height="15" viewBox="0 0 16 15" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M4.6428 9.11738V8.16148H11.3563V9.11738H4.6428ZM4.6428 12.0587V11.1028H11.3563V12.0587H4.6428ZM4.6428 15V14.0441H11.3563V15H4.6428ZM7.99954 0L16 7.13198H13.5709V15H12.6423V6.17703H3.35674V15H2.42818V7.13293H0L7.99954 0Z" fill="url(#paint0_radial_686_4177)"/>
                                                        <defs>
                                                            <radialGradient id="paint0_radial_686_4177" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(8.03019) rotate(90) scale(17.2368 9.90177)">
                                                                <stop stop-color={themeSettings?.primaryColor}/>
                                                                <stop offset="1" stop-color={themeSettings?.secondaryColor}/>
                                                            </radialGradient>
                                                        </defs>
                                                    </svg>

                                                    <div className="flex-col items-start gap-px inline-flex relative flex-[0_0_auto]">
                                                        <div className="relative w-fit mt-[-1.00px] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Regular',Helvetica] font-normal text-[#dddddd99] text-[11px] tracking-[0] leading-[normal] whitespace-nowrap">
                                                            {locale.garage.garage}
                                                        </div>
                                                        <div className="[text-shadow:0px_4px_8px_#00000026] text-[#f2f2f2] text-sm tracking-[0.28px] relative w-fit [font-family:'Gilroy-SemiBold',Helvetica]  leading-[normal]">
                                                            {getGarageLabel(data.garages, selectedVehicle?.garageName, locale, selectedVehicle?.isJobVehicle)}
                                                        </div>
                                                    </div>
                                                </div>

                                                <div className="items-center gap-3 inline-flex relative flex-[0_0_auto]">
                                                    <svg width="18" height="18" viewBox="0 0 18 18" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M3.9375 2.95312V15.0469C3.9375 15.435 4.2525 15.75 4.64062 15.75H13.3594C13.7475 15.75 14.0625 15.435 14.0625 15.0469V7.3125H10.8281C10.3433 7.3125 9.87828 7.11989 9.53545 6.77705C9.19261 6.43421 9 5.96922 9 5.48438V2.25H4.64062C4.2525 2.25 3.9375 2.565 3.9375 2.95312ZM13.8296 6.1875L10.125 2.48287V5.48438C10.125 5.8725 10.44 6.1875 10.8281 6.1875H13.8296ZM15.1875 15.0469C15.1875 15.5317 14.9949 15.9967 14.6521 16.3396C14.3092 16.6824 13.8442 16.875 13.3594 16.875H4.64062C4.15578 16.875 3.69079 16.6824 3.34795 16.3396C3.00511 15.9967 2.8125 15.5317 2.8125 15.0469V2.95312C2.8125 2.46828 3.00511 2.00329 3.34795 1.66045C3.69079 1.31761 4.15578 1.125 4.64062 1.125H9.60075C10.0856 1.12503 10.5506 1.31765 10.8934 1.6605L14.652 5.41913C14.9951 5.76225 15.1875 6.22688 15.1875 6.71175V15.0469Z" fill="url(#paint0_radial_686_4182)"/>
                                                        <defs>
                                                            <radialGradient id="paint0_radial_686_4182" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(9.02335 1.125) rotate(90) scale(18.0987 7.6584)">
                                                                <stop stop-color={themeSettings?.primaryColor}/>
                                                                <stop offset="1" stop-color={themeSettings?.secondaryColor}/>
                                                            </radialGradient>
                                                        </defs>
                                                    </svg>

                                                    <div className="flex-col items-start gap-px inline-flex relative flex-[0_0_auto]">
                                                        <div className="relative w-fit mt-[-1.00px] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Regular',Helvetica] font-normal text-[#dddddd99] text-[11px] tracking-[0] leading-[normal] whitespace-nowrap">
                                                            {locale.garage.model}
                                                        </div>
                                                        <div className="relative w-fit [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-SemiBold',Helvetica] font-semibold text-[#f2f2f2] text-sm tracking-[0.28px] leading-[normal]">
                                                            {selectedVehicle?.vehicleName}
                                                        </div>
                                                    </div>
                                                </div>

                                                <div className="items-center gap-3 inline-flex relative flex-[0_0_auto]">
                                                    <svg width="18" height="18" viewBox="0 0 18 18" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                    <path d="M7.875 4.0498C8.12353 4.0498 8.3252 4.25147 8.3252 4.5C8.3252 4.74853 8.12353 4.9502 7.875 4.9502C7.13784 4.9502 6.62108 4.95017 6.2168 4.99414C5.82383 5.0369 5.57878 5.11752 5.37695 5.25195C5.17504 5.38658 5.00616 5.58224 4.81543 5.92871C4.61934 6.28495 4.41981 6.7622 4.13672 7.44238L3.61523 8.69043L4.25098 8.84961L4.26367 8.85254L4.41602 8.89062C4.46355 8.90091 4.51151 8.90943 4.55957 8.91699C4.61661 8.92377 4.67859 8.9248 4.86914 8.9248H13.1309C13.3246 8.9248 13.3855 8.92409 13.4434 8.91699C13.5008 8.90992 13.5593 8.89626 13.749 8.84863L14.8906 8.56348L14.96 8.55176C15.1222 8.53721 15.2827 8.61234 15.375 8.75098L15.8662 9.48926L16.1963 9.98633C16.4918 10.4402 16.6872 10.7806 16.8018 11.1582C16.9546 11.662 16.9502 12.1912 16.9502 13.0664V15.375C16.9502 15.5435 16.9499 15.6927 16.9414 15.8164C16.9326 15.9435 16.9124 16.0755 16.8574 16.208L16.8584 16.209C16.7369 16.5026 16.5034 16.7364 16.21 16.8584L16.209 16.8594C16.0764 16.9141 15.9437 16.9327 15.8164 16.9414C15.693 16.9498 15.5436 16.9502 15.375 16.9502C15.2065 16.9502 15.0573 16.9499 14.9336 16.9414C14.8063 16.9326 14.6738 16.9127 14.541 16.8574V16.8584C14.2474 16.7369 14.0136 16.5034 13.8916 16.21L13.8906 16.209C13.8359 16.0764 13.8173 15.9437 13.8086 15.8164C13.8002 15.6929 13.7998 15.5436 13.7998 15.375C13.7998 15.194 13.7998 15.0807 13.7939 14.9951C13.7884 14.9156 13.7795 14.892 13.7773 14.8867L13.7764 14.8848C13.746 14.8114 13.6876 14.7532 13.6143 14.7227V14.7217C13.6067 14.7188 13.5804 14.7112 13.5049 14.7061C13.4191 14.7002 13.3058 14.7002 13.125 14.7002H4.875C4.69407 14.7002 4.58065 14.7002 4.49512 14.7061C4.41569 14.7116 4.39196 14.7205 4.38672 14.7227L4.38477 14.7236C4.3114 14.754 4.25315 14.8124 4.22266 14.8857C4.21989 14.8929 4.21129 14.9183 4.20605 14.9951C4.20021 15.0809 4.2002 15.1941 4.2002 15.375C4.2002 15.5435 4.19994 15.6927 4.19141 15.8164C4.18264 15.9435 4.16242 16.0755 4.10742 16.208L4.1084 16.209C3.98689 16.5026 3.7534 16.7364 3.45996 16.8584L3.45898 16.8594C3.32642 16.9141 3.1937 16.9327 3.06641 16.9414C2.94296 16.9498 2.79357 16.9502 2.625 16.9502C2.4565 16.9502 2.30728 16.9499 2.18359 16.9414C2.0563 16.9326 1.92378 16.9127 1.79102 16.8574V16.8584C1.49737 16.7369 1.26364 16.5034 1.1416 16.21L1.14062 16.209C1.08591 16.0764 1.06729 15.9437 1.05859 15.8164C1.05019 15.6929 1.0498 15.5436 1.0498 15.375V13.0664C1.0498 12.1912 1.04542 11.662 1.19824 11.1582C1.35099 10.6548 1.64799 10.2176 2.13379 9.48926L2.38867 9.10449L1.23047 8.23535C1.03185 8.08635 0.990988 7.80425 1.13965 7.60547C1.28864 7.40682 1.57074 7.36599 1.76953 7.51465L2.80664 8.29297L3.30566 7.0957C3.58125 6.43355 3.80217 5.9042 4.02734 5.49512C4.25778 5.0765 4.51218 4.74724 4.87695 4.50391C5.24197 4.26056 5.64403 4.15133 6.11914 4.09961C6.5833 4.0491 7.15734 4.0498 7.875 4.0498ZM13.9678 9.72168C13.7994 9.76396 13.679 9.79512 13.5537 9.81055C13.4287 9.82591 13.3043 9.8252 13.1309 9.8252H4.86914C4.69574 9.8252 4.57132 9.82592 4.44629 9.81055L4.43359 9.80859C4.29823 9.78786 4.16416 9.75834 4.03223 9.72168V9.72266L3.19824 9.51367L2.88281 9.98828C2.36821 10.7598 2.16483 11.0729 2.05957 11.4199C1.95449 11.7665 1.9502 12.139 1.9502 13.0664V15.375C1.9502 15.5559 1.95021 15.6691 1.95605 15.7549C1.96129 15.8317 1.96989 15.8572 1.97266 15.8643L2 15.916C2.03272 15.965 2.07957 16.0035 2.13477 16.0264L2.13672 16.0273C2.14196 16.0295 2.16569 16.0384 2.24512 16.0439C2.33065 16.0498 2.44407 16.0498 2.625 16.0498C2.80584 16.0498 2.9191 16.0498 3.00488 16.0439C3.08154 16.0387 3.1071 16.0301 3.11426 16.0273C3.18759 15.9968 3.24598 15.9386 3.27637 15.8652L3.27734 15.8633C3.27951 15.858 3.28844 15.8344 3.29395 15.7549C3.29985 15.6693 3.2998 15.556 3.2998 15.375C3.2998 15.2064 3.30019 15.0571 3.30859 14.9336C3.31729 14.8063 3.33591 14.6736 3.39062 14.541L3.3916 14.54C3.49841 14.2832 3.69044 14.0724 3.93359 13.9424L4.04102 13.8916C4.17367 13.8365 4.30641 13.8174 4.43359 13.8086C4.55728 13.8001 4.7065 13.7998 4.875 13.7998H13.125C13.2936 13.7998 13.443 13.8002 13.5664 13.8086C13.6937 13.8173 13.8264 13.8359 13.959 13.8906L13.96 13.8916C14.2531 14.0135 14.4858 14.2468 14.6074 14.54C14.663 14.6731 14.6826 14.806 14.6914 14.9336C14.6999 15.0573 14.7002 15.2065 14.7002 15.375C14.7002 15.5559 14.7002 15.6691 14.7061 15.7549C14.7113 15.8317 14.7199 15.8571 14.7227 15.8643L14.75 15.916C14.7827 15.965 14.8296 16.0035 14.8848 16.0264L14.8867 16.0273C14.892 16.0295 14.9157 16.0384 14.9951 16.0439C15.0807 16.0498 15.1941 16.0498 15.375 16.0498C15.5558 16.0498 15.6691 16.0498 15.7549 16.0439C15.8315 16.0387 15.8571 16.0301 15.8643 16.0273C15.9376 15.9968 15.996 15.9386 16.0264 15.8652L16.0273 15.8633C16.0295 15.858 16.0384 15.8344 16.0439 15.7549C16.0498 15.6693 16.0498 15.556 16.0498 15.375V13.0664C16.0498 12.139 16.0455 11.7665 15.9404 11.4199C15.8615 11.1597 15.7272 10.9188 15.4482 10.4893L15.1172 9.98828L14.8008 9.5127L13.9678 9.72168ZM4.5 11.5C4.77614 11.5 5 11.7239 5 12V12.0078C4.99983 12.2838 4.77604 12.5078 4.5 12.5078C4.22399 12.5078 4.00017 12.2838 4 12.0078V12C4 11.7239 4.22389 11.5 4.5 11.5ZM13.5 11.5C13.7761 11.5 14 11.7239 14 12V12.0078C13.9998 12.2838 13.776 12.5078 13.5 12.5078C13.224 12.5078 13.0002 12.2838 13 12.0078V12C13 11.7239 13.2239 11.5 13.5 11.5ZM12.75 1.15039C14.6002 1.15039 16.0996 2.64985 16.0996 4.5C16.0996 6.35015 14.6002 7.84961 12.75 7.84961C10.8999 7.84957 9.40039 6.35013 9.40039 4.5C9.40039 2.64987 10.8999 1.15043 12.75 1.15039ZM12.75 1.84961C11.2865 1.84965 10.0996 3.03647 10.0996 4.5C10.0996 5.96353 11.2865 7.15035 12.75 7.15039C14.2136 7.15039 15.4004 5.96355 15.4004 4.5C15.4004 3.03645 14.2136 1.84961 12.75 1.84961ZM12.75 2.65039C12.9433 2.65039 13.0996 2.8067 13.0996 3V4.24707L13.9854 4.54297C14.1686 4.60406 14.268 4.80205 14.207 4.98535C14.1459 5.16862 13.9479 5.26795 13.7646 5.20703L12.6396 4.83203C12.4968 4.78437 12.4004 4.65063 12.4004 4.5V3C12.4004 2.80672 12.5567 2.65043 12.75 2.65039Z" fill="url(#paint0_radial_686_4188)"/>
                                                        <defs>
                                                            <radialGradient id="paint0_radial_686_4188" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(9.03001 1.15039) rotate(90) scale(18.1559 9.84014)">
                                                                <stop stop-color={themeSettings?.primaryColor}/>
                                                                <stop offset="1" stop-color={themeSettings?.secondaryColor}/>
                                                            </radialGradient>
                                                        </defs>
                                                    </svg>

                                                    <div className="flex-col items-start gap-px inline-flex relative flex-[0_0_auto]">
                                                        <div className="relative w-fit mt-[-1.00px] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Regular',Helvetica] font-normal text-[#dddddd99] text-[11px] tracking-[0] leading-[normal] whitespace-nowrap">
                                                            {selectedVehicle?.isJobVehicle ? locale.garage.type : locale.garage.lastUsed}
                                                        </div>
                                                        <div className="relative w-fit [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-SemiBold',Helvetica] text-[#f2f2f2] text-sm tracking-[0.28px] leading-[normal]">
                                                            {formatDate(selectedVehicle?.last_used || '', locale, selectedVehicle?.isJobVehicle)}
                                                        </div>
                                                    </div>
                                                </div>
                                            </>
                                        )}
                                    </div>

                                    <div className="flex flex-col items-start gap-5 px-[15px] py-0 relative self-stretch w-full flex-[0_0_auto]">
                                        <div className="flex flex-col items-start gap-3 relative self-stretch w-full flex-[0_0_auto]">
                                            <div className="relative w-fit mt-[-1.00px] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-SemiBold',Helvetica] font-semibold text-[#f2f2f2] text-[17px] tracking-[-0.34px] leading-[normal]">
                                                {locale.garage.vehicleStatus}
                                            </div>

                                            <div className="flex flex-col items-start gap-2.5 relative self-stretch w-full flex-[0_0_auto]">
                                                {[
                                                    { label: locale.garage.body, value: Math.max(0, selectedVehicle.body / 10) },
                                                    { label: locale.garage.engine, value: Math.max(0, selectedVehicle.engine / 10) },
                                                    { label: locale.garage.fuel, value: Math.max(0, selectedVehicle.fuel) },
                                                ].map((status, index) => (
                                                    <div
                                                        key={index}
                                                        className="flex items-center gap-2.5 relative self-stretch w-full flex-[0_0_auto]"
                                                    >
                                                        <div className="relative w-10 mt-[-1.00px] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#ddddddb2] text-xs tracking-[0] leading-[normal]">
                                                            {status.label}
                                                        </div>

                                                        <div className="gap-2 flex-1 grow flex items-center relative">
                                                            <div className="flex flex-col w-64 h-[5px] items-start gap-2.5 relative bg-[#2c2a35b2]">
                                                                <div
                                                                className="relative flex-1 grow shadow-[0px_0px_38.4px_#00000026]"
                                                                style={{
                                                                    width: `${status.value}%`,
                                                                    backgroundColor: getStatusColor(status.value),
                                                                }}
                                                                />
                                                            </div>
                                                            <div className="relative w-[26px] mt-[-1.00px] [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#dddddd] text-[11px] text-right tracking-[0] leading-[normal]">
                                                                {Math.round(status.value)}%
                                                            </div>
                                                        </div>
                                                    </div>
                                                ))}
                                            </div>
                                        </div>
                                    </div>

                                    {insuranceEnabled && !selectedVehicle.isJobVehicle && !selectedVehicle.isGangVehicle && !selectedVehicle.isImpounded && (
                                        <div className="flex flex-col items-start gap-3 px-[15px] py-0 mt-4 relative self-stretch w-full flex-[0_0_auto]">
                                            <div className="relative w-fit [text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-SemiBold',Helvetica] font-semibold text-[#f2f2f2] text-[17px] tracking-[-0.34px] leading-[normal]">
                                                {locale.insurance.title}
                                            </div>
                                            {selectedVehicle.insurance ? (
                                                <div
                                                    onClick={() => setIsInsuranceDetailsOpen(true)}
                                                    className="w-full p-3 rounded-[4px] border cursor-pointer transition-all duration-200 hover:opacity-80"
                                                    style={{
                                                        backgroundColor: `${selectedVehicle.insurance.color}15`,
                                                        borderColor: `${selectedVehicle.insurance.color}40`
                                                    }}
                                                >
                                                    <div className="flex items-center justify-between mb-2">
                                                        <div className="flex items-center gap-2">
                                                            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                                <path d="M12 22C12 22 20 18 20 12V5L12 2L4 5V12C4 18 12 22 12 22Z" stroke={selectedVehicle.insurance.color} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                                <path d="M9 12L11 14L15 10" stroke={selectedVehicle.insurance.color} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                            </svg>
                                                            <span className="text-[0.875rem] font-medium" style={{ fontFamily: 'Gilroy-SemiBold', color: selectedVehicle.insurance.color }}>
                                                                {selectedVehicle.insurance.label}
                                                            </span>
                                                        </div>
                                                        <span className="text-[0.75rem] px-2 py-0.5 rounded" style={{
                                                            fontFamily: 'Gilroy-Medium',
                                                            color: selectedVehicle.insurance.color,
                                                            backgroundColor: `${selectedVehicle.insurance.color}20`
                                                        }}>
                                                            {selectedVehicle.insurance.coverage}% {locale.insurance.coverage}
                                                        </span>
                                                    </div>
                                                    <div className="flex items-center justify-between">
                                                        <div className="text-[#DDDDDDB2] text-[0.75rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                                                            {locale.insurance.expires}: {selectedVehicle.insurance.expires}
                                                        </div>
                                                        <div className="text-[#DDDDDD66] text-[0.625rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                                                            {locale.insurance.clickForDetails}
                                                        </div>
                                                    </div>
                                                </div>
                                            ) : (
                                                <div className="w-full flex flex-col gap-2">
                                                    <div className="text-[#DDDDDDB2] text-[0.813rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                                                        {locale.insurance.noInsurance}
                                                    </div>
                                                    <Button
                                                        onClick={() => setIsInsuranceOpen(true)}
                                                        className="w-full h-9 gap-2 rounded border border-solid shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_38.4px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[14px] transition-all duration-200"
                                                        style={{
                                                            background: 'linear-gradient(152.92deg, #3b82f6 16.92%, #1d4ed8 163.82%)',
                                                            borderColor: '#3b82f6'
                                                        }}
                                                    >
                                                        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                            <path d="M12 22C12 22 20 18 20 12V5L12 2L4 5V12C4 18 12 22 12 22Z" stroke="black" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                        </svg>
                                                        {locale.insurance.getInsurance}
                                                    </Button>
                                                </div>
                                            )}
                                        </div>
                                    )}

                                    { selectedVehicle.garageType !== 'impound' && !selectedVehicle.isJobVehicle && !selectedVehicle.isGangVehicle && !selectedVehicle.isImpounded && !selectedVehicle.isParked && (
                                        <div className="flex flex-col items-center px-[15px] mt-5 gap-3 relative self-stretch w-full flex-[0_0_auto]">
                                            {((uniqueGarages && selectedVehicle.garageName !== garage_id) || (selectedVehicle.garageName?.startsWith('house_') && !isHouseGarage)) && selectedVehicle.isStored ? (
                                                <Button
                                                    disabled
                                                    className="w-full h-10 gap-2 bg-[#4a4a4a] rounded border border-solid border-[#5a5a5a] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#888888] text-[14px] cursor-not-allowed"
                                                >
                                                    <svg width="18" height="18" viewBox="0 0 18 18" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M9 1C7.61929 1 6.5 2.11929 6.5 3.5V5H5.5C4.67157 5 4 5.67157 4 6.5V14.5C4 15.3284 4.67157 16 5.5 16H12.5C13.3284 16 14 15.3284 14 14.5V6.5C14 5.67157 13.3284 5 12.5 5H11.5V3.5C11.5 2.11929 10.3807 1 9 1ZM10.5 5V3.5C10.5 2.67157 9.82843 2 9 2C8.17157 2 7.5 2.67157 7.5 3.5V5H10.5Z" fill="#888888"/>
                                                    </svg>
                                                    {locale.garage.transferFirstToDrive}
                                                </Button>
                                            ) : selectedVehicle.isStored ? (
                                                <Button
                                                    onClick={() => driveVehicle(selectedVehicle)}
                                                    className="w-full h-10 gap-2 rounded border border-solid shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_38.4px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#1c1c1c] text-[14px] transition-all duration-200"
                                                    style={{
                                                        backgroundColor: `${themeSettings?.primaryColor}cc`,
                                                        borderColor: themeSettings?.primaryColor,
                                                    }}
                                                    onMouseEnter={(e) => {
                                                        e.currentTarget.style.backgroundColor = themeSettings?.primaryColor;
                                                        e.currentTarget.style.boxShadow = `inset 0px 0px 13.87px #00000059, 0px 0px 50px rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.3)`;
                                                    }}
                                                    onMouseLeave={(e) => {
                                                        e.currentTarget.style.backgroundColor = `${themeSettings?.primaryColor}cc`;
                                                        e.currentTarget.style.boxShadow = 'inset 0px 0px 13.87px #00000059, 0px 0px 38.4px #00000026';
                                                    }}
                                                >
                                                    <svg width="22" height="22" viewBox="0 0 22 22" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M8.38435 12.0256C8.38715 12.105 8.37394 12.1841 8.34549 12.2583C8.31705 12.3325 8.27396 12.4001 8.2188 12.4573C8.16364 12.5144 8.09753 12.5599 8.02442 12.5909C7.95131 12.622 7.8727 12.6379 7.79327 12.6379C7.71385 12.6379 7.63523 12.622 7.56213 12.5909C7.48902 12.5599 7.42291 12.5144 7.36775 12.4573C7.31258 12.4001 7.2695 12.3325 7.24105 12.2583C7.21261 12.1841 7.1994 12.105 7.2022 12.0256L7.2022 7.5647C7.20229 7.40796 7.2646 7.25768 7.37543 7.14685C7.48625 7.03602 7.63654 6.97372 7.79327 6.97362L12.2542 6.97362C12.3336 6.97082 12.4127 6.98403 12.4869 7.01248C12.561 7.04092 12.6287 7.08401 12.6859 7.13917C12.743 7.19433 12.7884 7.26044 12.8195 7.33355C12.8505 7.40666 12.8665 7.48527 12.8665 7.5647C12.8665 7.64412 12.8505 7.72273 12.8195 7.79584C12.7884 7.86895 12.743 7.93506 12.6859 7.99022C12.6287 8.04539 12.561 8.08847 12.4869 8.11692C12.4127 8.14536 12.3336 8.15857 12.2542 8.15577L9.22077 8.15577L14.6241 13.5591C14.735 13.67 14.7973 13.8204 14.7973 13.9773C14.7973 14.1342 14.735 14.2846 14.6241 14.3955C14.5132 14.5064 14.3627 14.5687 14.2059 14.5687C14.049 14.5687 13.8986 14.5064 13.7877 14.3955L8.38435 8.9922L8.38435 12.0256Z" fill="#1C1C1C"/>
                                                    </svg>
                                                    {locale.garage.drive}
                                                </Button>
                                            ) : (
                                                <></>
                                            )}

                                            {!selectedVehicle.isStored && selectedVehicle.garageName === garage_id && (
                                                <Button
                                                    onClick={handleReturnClick}
                                                    className="w-full h-10 gap-2 bg-[#de3134cc] rounded border border-solid border-[#de3134] shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_38.4px_#00000026] hover:bg-[#de3134] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#ffffff] text-[14px] transition-all duration-200 hover:shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_50px_rgba(222,49,52,0.3)]"
                                                >
                                                    <svg width="22" height="22" viewBox="0 0 22 22" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M13.6154 9.51676C13.6126 9.43739 13.6258 9.35826 13.6543 9.2841C13.6827 9.20994 13.7258 9.14227 13.781 9.08513C13.8361 9.02798 13.9022 8.98254 13.9753 8.95149C14.0484 8.92045 14.1271 8.90446 14.2065 8.90446C14.2859 8.90446 14.3645 8.92045 14.4376 8.95149C14.5107 8.98254 14.5768 9.02798 14.632 9.08513C14.6872 9.14227 14.7303 9.20994 14.7587 9.2841C14.7871 9.35826 14.8004 9.43739 14.7976 9.51676L14.7976 13.9777C14.7975 14.1344 14.7352 14.2847 14.6243 14.3956C14.5135 14.5064 14.3632 14.5687 14.2065 14.5688L9.74554 14.5688C9.66616 14.5716 9.58704 14.5584 9.51288 14.5299C9.43872 14.5015 9.37105 14.4584 9.3139 14.4032C9.25676 14.3481 9.21131 14.282 9.18027 14.2089C9.14923 14.1357 9.13323 14.0571 9.13323 13.9777C9.13323 13.8983 9.14923 13.8197 9.18027 13.7466C9.21131 13.6735 9.25676 13.6073 9.3139 13.5522C9.37105 13.497 9.43872 13.4539 9.51288 13.4255C9.58703 13.397 9.66616 13.3838 9.74554 13.3866L12.7789 13.3866L7.37566 7.98332C7.26474 7.8724 7.20243 7.72196 7.20243 7.5651C7.20243 7.40824 7.26474 7.25781 7.37566 7.14689C7.48658 7.03597 7.63701 6.97366 7.79387 6.97366C7.95073 6.97366 8.10117 7.03597 8.21209 7.14689L13.6154 12.5502L13.6154 9.51676Z" fill="#ffffff"/>
                                                    </svg>
                                                    {locale.garage.returnToGarage}
                                                </Button>
                                            )}
                                        </div>
                                    )}

                                    {/* Job Vehicle Actions */}
                                    {selectedVehicle.isJobVehicle && (
                                        <div className="flex flex-col items-center px-[15px] mt-5 gap-3 relative self-stretch w-full flex-[0_0_auto]">
                                            {selectedVehicle.vehicleSource === 'preset' ? (
                                                <Button
                                                    onClick={() => spawnJobVehicle(selectedVehicle)}
                                                    className="w-full h-10 gap-2 bg-[#3b82f6cc] rounded border border-solid border-[#3b82f6] shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_38.4px_#00000026] hover:bg-[#3b82f6] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#ffffff] text-[14px] transition-all duration-200 hover:shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_50px_rgba(59,130,246,0.3)]"
                                                >
                                                    <svg width="22" height="22" viewBox="0 0 22 22" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M8.38435 12.0256C8.38715 12.105 8.37394 12.1841 8.34549 12.2583C8.31705 12.3325 8.27396 12.4001 8.2188 12.4573C8.16364 12.5144 8.09753 12.5599 8.02442 12.5909C7.95131 12.622 7.8727 12.6379 7.79327 12.6379C7.71385 12.6379 7.63523 12.622 7.56213 12.5909C7.48902 12.5599 7.42291 12.5144 7.36775 12.4573C7.31258 12.4001 7.2695 12.3325 7.24105 12.2583C7.21261 12.1841 7.1994 12.105 7.2022 12.0256L7.2022 7.5647C7.20229 7.40796 7.2646 7.25768 7.37543 7.14685C7.48625 7.03602 7.63654 6.97372 7.79327 6.97362L12.2542 6.97362C12.3336 6.97082 12.4127 6.98403 12.4869 7.01248C12.561 7.04092 12.6287 7.08401 12.6859 7.13917C12.743 7.19433 12.7884 7.26044 12.8195 7.33355C12.8505 7.40666 12.8665 7.48527 12.8665 7.5647C12.8665 7.64412 12.8505 7.72273 12.8195 7.79584C12.7884 7.86895 12.743 7.93506 12.6859 7.99022C12.6287 8.04539 12.561 8.08847 12.4869 8.11692C12.4127 8.14536 12.3336 8.15857 12.2542 8.15577L9.22077 8.15577L14.6241 13.5591C14.735 13.67 14.7973 13.8204 14.7973 13.9773C14.7973 14.1342 14.735 14.2846 14.6241 14.3955C14.5132 14.5064 14.3627 14.5687 14.2059 14.5687C14.049 14.5687 13.8986 14.5064 13.7877 14.3955L8.38435 8.9922L8.38435 12.0256Z" fill="#ffffff"/>
                                                    </svg>
                                                    {locale.garage.drive}
                                                </Button>
                                            ) : selectedVehicle.isStored ? (
                                                <Button
                                                    onClick={() => spawnJobVehicle(selectedVehicle)}
                                                    className="w-full h-10 gap-2 bg-[#3b82f6cc] rounded border border-solid border-[#3b82f6] shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_38.4px_#00000026] hover:bg-[#3b82f6] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#ffffff] text-[14px] transition-all duration-200 hover:shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_50px_rgba(59,130,246,0.3)]"
                                                >
                                                    <svg width="22" height="22" viewBox="0 0 22 22" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M8.38435 12.0256C8.38715 12.105 8.37394 12.1841 8.34549 12.2583C8.31705 12.3325 8.27396 12.4001 8.2188 12.4573C8.16364 12.5144 8.09753 12.5599 8.02442 12.5909C7.95131 12.622 7.8727 12.6379 7.79327 12.6379C7.71385 12.6379 7.63523 12.622 7.56213 12.5909C7.48902 12.5599 7.42291 12.5144 7.36775 12.4573C7.31258 12.4001 7.2695 12.3325 7.24105 12.2583C7.21261 12.1841 7.1994 12.105 7.2022 12.0256L7.2022 7.5647C7.20229 7.40796 7.2646 7.25768 7.37543 7.14685C7.48625 7.03602 7.63654 6.97372 7.79327 6.97362L12.2542 6.97362C12.3336 6.97082 12.4127 6.98403 12.4869 7.01248C12.561 7.04092 12.6287 7.08401 12.6859 7.13917C12.743 7.19433 12.7884 7.26044 12.8195 7.33355C12.8505 7.40666 12.8665 7.48527 12.8665 7.5647C12.8665 7.64412 12.8505 7.72273 12.8195 7.79584C12.7884 7.86895 12.743 7.93506 12.6859 7.99022C12.6287 8.04539 12.561 8.08847 12.4869 8.11692C12.4127 8.14536 12.3336 8.15857 12.2542 8.15577L9.22077 8.15577L14.6241 13.5591C14.735 13.67 14.7973 13.8204 14.7973 13.9773C14.7973 14.1342 14.735 14.2846 14.6241 14.3955C14.5132 14.5064 14.3627 14.5687 14.2059 14.5687C14.049 14.5687 13.8986 14.5064 13.7877 14.3955L8.38435 8.9922L8.38435 12.0256Z" fill="#ffffff"/>
                                                    </svg>
                                                    {locale.garage.drive}
                                                </Button>
                                            ) : (
                                                <Button
                                                    disabled
                                                    className="w-full h-10 gap-2 bg-[#4a4a4a] rounded border border-solid border-[#5a5a5a] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#888888] text-[14px] cursor-not-allowed"
                                                >
                                                    <svg width="22" height="22" viewBox="0 0 22 22" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M8.38435 12.0256C8.38715 12.105 8.37394 12.1841 8.34549 12.2583C8.31705 12.3325 8.27396 12.4001 8.2188 12.4573C8.16364 12.5144 8.09753 12.5599 8.02442 12.5909C7.95131 12.622 7.8727 12.6379 7.79327 12.6379C7.71385 12.6379 7.63523 12.622 7.56213 12.5909C7.48902 12.5599 7.42291 12.5144 7.36775 12.4573C7.31258 12.4001 7.2695 12.3325 7.24105 12.2583C7.21261 12.1841 7.1994 12.105 7.2022 12.0256L7.2022 7.5647C7.20229 7.40796 7.2646 7.25768 7.37543 7.14685C7.48625 7.03602 7.63654 6.97372 7.79327 6.97362L12.2542 6.97362C12.3336 6.97082 12.4127 6.98403 12.4869 7.01248C12.561 7.04092 12.6287 7.08401 12.6859 7.13917C12.743 7.19433 12.7884 7.26044 12.8195 7.33355C12.8505 7.40666 12.8665 7.48527 12.8665 7.5647C12.8665 7.64412 12.8505 7.72273 12.8195 7.79584C12.7884 7.86895 12.743 7.93506 12.6859 7.99022C12.6287 8.04539 12.561 8.08847 12.4869 8.11692C12.4127 8.14536 12.3336 8.15857 12.2542 8.15577L9.22077 8.15577L14.6241 13.5591C14.735 13.67 14.7973 13.8204 14.7973 13.9773C14.7973 14.1342 14.735 14.2846 14.6241 14.3955C14.5132 14.5064 14.3627 14.5687 14.2059 14.5687C14.049 14.5687 13.8986 14.5064 13.7877 14.3955L8.38435 8.9922L8.38435 12.0256Z" fill="#666666"/>
                                                    </svg>
                                                    {locale.garage.vehicleAlreadyOutside}
                                                </Button>
                                            )}
                                        </div>
                                    )}

                                    {/* Gang Vehicle Actions */}
                                    {selectedVehicle.isGangVehicle && (
                                        <div className="flex flex-col items-center px-[15px] mt-5 gap-3 relative self-stretch w-full flex-[0_0_auto]">
                                            {selectedVehicle.vehicleSource === 'preset' ? (
                                                <Button
                                                    onClick={() => spawnGangVehicle(selectedVehicle)}
                                                    className="w-full h-10 gap-2 rounded border border-solid shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_38.4px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#ffffff] text-[14px] transition-all duration-200"
                                                    style={{
                                                        backgroundColor: `${gangTagColor}cc`,
                                                        borderColor: gangTagColor
                                                    }}
                                                >
                                                    <svg width="22" height="22" viewBox="0 0 22 22" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M8.38435 12.0256C8.38715 12.105 8.37394 12.1841 8.34549 12.2583C8.31705 12.3325 8.27396 12.4001 8.2188 12.4573C8.16364 12.5144 8.09753 12.5599 8.02442 12.5909C7.95131 12.622 7.8727 12.6379 7.79327 12.6379C7.71385 12.6379 7.63523 12.622 7.56213 12.5909C7.48902 12.5599 7.42291 12.5144 7.36775 12.4573C7.31258 12.4001 7.2695 12.3325 7.24105 12.2583C7.21261 12.1841 7.1994 12.105 7.2022 12.0256L7.2022 7.5647C7.20229 7.40796 7.2646 7.25768 7.37543 7.14685C7.48625 7.03602 7.63654 6.97372 7.79327 6.97362L12.2542 6.97362C12.3336 6.97082 12.4127 6.98403 12.4869 7.01248C12.561 7.04092 12.6287 7.08401 12.6859 7.13917C12.743 7.19433 12.7884 7.26044 12.8195 7.33355C12.8505 7.40666 12.8665 7.48527 12.8665 7.5647C12.8665 7.64412 12.8505 7.72273 12.8195 7.79584C12.7884 7.86895 12.743 7.93506 12.6859 7.99022C12.6287 8.04539 12.561 8.08847 12.4869 8.11692C12.4127 8.14536 12.3336 8.15857 12.2542 8.15577L9.22077 8.15577L14.6241 13.5591C14.735 13.67 14.7973 13.8204 14.7973 13.9773C14.7973 14.1342 14.735 14.2846 14.6241 14.3955C14.5132 14.5064 14.3627 14.5687 14.2059 14.5687C14.049 14.5687 13.8986 14.5064 13.7877 14.3955L8.38435 8.9922L8.38435 12.0256Z" fill="#ffffff"/>
                                                    </svg>
                                                    {locale.garage.drive}
                                                </Button>
                                            ) : selectedVehicle.isStored ? (
                                                <Button
                                                    onClick={() => spawnGangVehicle(selectedVehicle)}
                                                    className="w-full h-10 gap-2 rounded border border-solid shadow-[inset_0px_0px_13.87px_#00000059,0px_0px_38.4px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#ffffff] text-[14px] transition-all duration-200"
                                                    style={{
                                                        backgroundColor: `${gangTagColor}cc`,
                                                        borderColor: gangTagColor
                                                    }}
                                                >
                                                    <svg width="22" height="22" viewBox="0 0 22 22" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M8.38435 12.0256C8.38715 12.105 8.37394 12.1841 8.34549 12.2583C8.31705 12.3325 8.27396 12.4001 8.2188 12.4573C8.16364 12.5144 8.09753 12.5599 8.02442 12.5909C7.95131 12.622 7.8727 12.6379 7.79327 12.6379C7.71385 12.6379 7.63523 12.622 7.56213 12.5909C7.48902 12.5599 7.42291 12.5144 7.36775 12.4573C7.31258 12.4001 7.2695 12.3325 7.24105 12.2583C7.21261 12.1841 7.1994 12.105 7.2022 12.0256L7.2022 7.5647C7.20229 7.40796 7.2646 7.25768 7.37543 7.14685C7.48625 7.03602 7.63654 6.97372 7.79327 6.97362L12.2542 6.97362C12.3336 6.97082 12.4127 6.98403 12.4869 7.01248C12.561 7.04092 12.6287 7.08401 12.6859 7.13917C12.743 7.19433 12.7884 7.26044 12.8195 7.33355C12.8505 7.40666 12.8665 7.48527 12.8665 7.5647C12.8665 7.64412 12.8505 7.72273 12.8195 7.79584C12.7884 7.86895 12.743 7.93506 12.6859 7.99022C12.6287 8.04539 12.561 8.08847 12.4869 8.11692C12.4127 8.14536 12.3336 8.15857 12.2542 8.15577L9.22077 8.15577L14.6241 13.5591C14.735 13.67 14.7973 13.8204 14.7973 13.9773C14.7973 14.1342 14.735 14.2846 14.6241 14.3955C14.5132 14.5064 14.3627 14.5687 14.2059 14.5687C14.049 14.5687 13.8986 14.5064 13.7877 14.3955L8.38435 8.9922L8.38435 12.0256Z" fill="#ffffff"/>
                                                    </svg>
                                                    {locale.garage.drive}
                                                </Button>
                                            ) : (
                                                <Button
                                                    disabled
                                                    className="w-full h-10 gap-2 bg-[#4a4a4a] rounded border border-solid border-[#5a5a5a] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#888888] text-[14px] cursor-not-allowed"
                                                >
                                                    <svg width="22" height="22" viewBox="0 0 22 22" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M8.38435 12.0256C8.38715 12.105 8.37394 12.1841 8.34549 12.2583C8.31705 12.3325 8.27396 12.4001 8.2188 12.4573C8.16364 12.5144 8.09753 12.5599 8.02442 12.5909C7.95131 12.622 7.8727 12.6379 7.79327 12.6379C7.71385 12.6379 7.63523 12.622 7.56213 12.5909C7.48902 12.5599 7.42291 12.5144 7.36775 12.4573C7.31258 12.4001 7.2695 12.3325 7.24105 12.2583C7.21261 12.1841 7.1994 12.105 7.2022 12.0256L7.2022 7.5647C7.20229 7.40796 7.2646 7.25768 7.37543 7.14685C7.48625 7.03602 7.63654 6.97372 7.79327 6.97362L12.2542 6.97362C12.3336 6.97082 12.4127 6.98403 12.4869 7.01248C12.561 7.04092 12.6287 7.08401 12.6859 7.13917C12.743 7.19433 12.7884 7.26044 12.8195 7.33355C12.8505 7.40666 12.8665 7.48527 12.8665 7.5647C12.8665 7.64412 12.8505 7.72273 12.8195 7.79584C12.7884 7.86895 12.743 7.93506 12.6859 7.99022C12.6287 8.04539 12.561 8.08847 12.4869 8.11692C12.4127 8.14536 12.3336 8.15857 12.2542 8.15577L9.22077 8.15577L14.6241 13.5591C14.735 13.67 14.7973 13.8204 14.7973 13.9773C14.7973 14.1342 14.735 14.2846 14.6241 14.3955C14.5132 14.5064 14.3627 14.5687 14.2059 14.5687C14.049 14.5687 13.8986 14.5064 13.7877 14.3955L8.38435 8.9922L8.38435 12.0256Z" fill="#666666"/>
                                                    </svg>
                                                    {locale.garage.vehicleAlreadyOutside}
                                                </Button>
                                            )}
                                        </div>
                                    )}

                                    {/* Parked Vehicle Info */}
                                    {selectedVehicle.isParked && (
                                        <div className="flex flex-col items-center px-[15px] mt-5 gap-3 relative self-stretch w-full flex-[0_0_auto]">
                                            <div className="w-full flex items-center gap-3 p-3 rounded-lg" style={{
                                                background: 'linear-gradient(135deg, rgba(59, 130, 246, 0.15) 0%, rgba(59, 130, 246, 0.05) 100%)',
                                                border: '1px solid rgba(59, 130, 246, 0.3)'
                                            }}>
                                                <svg width="24" height="24" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                    <path d="M6 19V5C6 4.44772 6.44772 4 7 4H17C17.5523 4 18 4.44772 18 5V19C18 19.5523 17.5523 20 17 20H7C6.44772 20 6 19.5523 6 19Z" stroke="#3b82f6" strokeWidth="1.5"/>
                                                    <path d="M9 8H15M9 12H15M9 16H12" stroke="#3b82f6" strokeWidth="1.5" strokeLinecap="round"/>
                                                </svg>
                                                <div className="flex flex-col">
                                                    <span className="text-[11px] text-[#dddddd99]" style={{ fontFamily: 'Gilroy-Regular' }}>
                                                        {locale.garage.garage}
                                                    </span>
                                                    <span className="text-[14px] text-[#3b82f6]" style={{ fontFamily: 'Gilroy-SemiBold' }}>
                                                        {locale.garage.parked}
                                                    </span>
                                                </div>
                                            </div>
                                            <Button
                                                disabled
                                                className="w-full h-10 gap-2 bg-[#4a4a4a] rounded border border-solid border-[#5a5a5a] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#888888] text-[14px] cursor-not-allowed"
                                            >
                                                <svg width="18" height="18" viewBox="0 0 18 18" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                    <path d="M9 1C7.61929 1 6.5 2.11929 6.5 3.5V5H5.5C4.67157 5 4 5.67157 4 6.5V14.5C4 15.3284 4.67157 16 5.5 16H12.5C13.3284 16 14 15.3284 14 14.5V6.5C14 5.67157 13.3284 5 12.5 5H11.5V3.5C11.5 2.11929 10.3807 1 9 1ZM10.5 5V3.5C10.5 2.67157 9.82843 2 9 2C8.17157 2 7.5 2.67157 7.5 3.5V5H10.5Z" fill="#888888"/>
                                                </svg>
                                                {locale.parking.retrieveVehicle}
                                            </Button>
                                        </div>
                                    )}

                                    {
                                        selectedVehicle.isImpounded && isImpoundGarage && (
                                            <>
                                                <div className="flex items-center mt-5 px-[15px] flex-row w-full gap-3">
                                                    <div className="font-[400] text-[14px] text-[#919191]" style={{
                                                        fontFamily: 'Gilroy-Medium'
                                                    }}>
                                                        {locale.impound.retrievableByOwner}:
                                                        <span className="font-[400] text-[14px] text-[#AFAFAF]" style={{
                                                            fontFamily: 'Gilroy-Medium'
                                                        }}>
                                                            {" " + (selectedVehicle.retrievable ? locale.common.yes : locale.common.no)}
                                                        </span>
                                                    </div>

                                                    {selectedVehicle.releaseTime && (
                                                        <div className={`flex items-center min-w-[6.563rem] h-[1.375rem] ${selectedVehicle.canRetrieve ? 'bg-[#2fc17a]' : 'bg-[#DE3134]'} rounded-[4px] p-[6px]`}>
                                                            <div className="text-[12px] font-[400] text-[#FFFFFFE5]"
                                                                style={{
                                                                    fontFamily: 'Gilroy-Medium'
                                                                }}
                                                            >
                                                                {selectedVehicle.canRetrieve ? locale.garage.availableNow : new Date(selectedVehicle.releaseTime).toLocaleString('en-US', { month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit', hour12: true })}
                                                            </div>
                                                        </div>
                                                    )}
                                                </div>

                                                <Card className="flex flex-col mt-5 ml-[15px] w-[21.25rem] border-[0.8px] border-[#dd3033] rounded-[5px] bg-transparent mb-5">
                                                    <div className="flex items-center gap-[5px] h-[30px] px-2.5 py-1.5 bg-[#dd3033] rounded-[4px_4px_0px_0px]">
                                                        <AlertTriangleIcon className="w-4 h-4 text-[#ffffffe6]" />

                                                        <div className="[font-family:'Gilroy-SemiBold',Helvetica] font-semibold text-[#ffffffe6] text-[13px] text-center tracking-[0] leading-[normal]">
                                                            {locale.garage.impound}
                                                        </div>
                                                    </div>

                                                    <CardContent className="flex flex-col gap-[10px] px-[13px] py-[10px] bg-transparent">
                                                        <div className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[13px] tracking-[-0.26px] leading-[normal]">
                                                            <span className="text-[#919191] tracking-[-0.03px]">{locale.impound.impoundLocationLabel}: </span>
                                                            <span className="text-[#afafaf] tracking-[-0.03px]">
                                                                {selectedVehicle.impoundLocationLabel || selectedVehicle.impoundLocation || locale.common.unknown}
                                                            </span>
                                                        </div>

                                                        {selectedVehicle.impoundedBy && (
                                                            <div className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[13px] tracking-[-0.26px] leading-[normal]">
                                                                <span className="text-[#919191] tracking-[-0.03px]">
                                                                    {locale.impound.impoundedBy}:{" "}
                                                                </span>
                                                                <span className="text-[#afafaf] tracking-[-0.03px]">
                                                                    {selectedVehicle.impoundedBy}
                                                                </span>
                                                            </div>
                                                        )}

                                                        {selectedVehicle.impoundReason && (
                                                            <div className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] text-[13px] tracking-[-0.26px] leading-[normal]">
                                                                <span className="font-medium text-[#919191] tracking-[-0.03px]">
                                                                    {locale.impound.impoundReason}:
                                                                </span>
                                                                <span className="[font-family:'Gilroy-Regular',Helvetica] text-[#919191] tracking-[-0.03px]">
                                                                    {" "}
                                                                </span>
                                                                <span className="[font-family:'Gilroy-Regular',Helvetica] font-normal text-[#afafaf] tracking-[-0.03px] break-words">
                                                                    {selectedVehicle.impoundReason.length > 50
                                                                        ? selectedVehicle.impoundReason.substring(0, 50) + '...'
                                                                        : selectedVehicle.impoundReason}
                                                                </span>
                                                            </div>
                                                        )}

                                                        {selectedVehicle.impoundCost !== undefined && selectedVehicle.impoundCost > 0 && (
                                                            <div className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[13px] tracking-[-0.26px] leading-[normal]">
                                                                <span className="text-[#919191] tracking-[-0.03px]">
                                                                    {locale.impound.impoundCost}:{" "}
                                                                </span>
                                                                <span className="text-[#afafaf] tracking-[-0.03px]">
                                                                    ${selectedVehicle.impoundCost.toLocaleString()}
                                                                </span>
                                                            </div>
                                                        )}

                                                        {selectedVehicle.canRetrieve && selectedVehicle.retrievable && (
                                                            <div className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#2fc17a] text-[13px] tracking-[-0.26px] leading-[normal]">
                                                                {locale.garage.availableNow}
                                                            </div>
                                                        )}

                                                        {!selectedVehicle.retrievable && (
                                                            <div className="[text-shadow:0px_4px_8px_#00000026] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[#dd3033] text-[13px] tracking-[-0.26px] leading-[normal]">
                                                                {locale.common.unavailable}
                                                            </div>
                                                        )}
                                                    </CardContent>
                                                </Card>

                                                </>
                                        )
                                    }

                                    {!selectedVehicle.isJobVehicle && (
                                    <div className="absolute bottom-[15px] left-0 right-0 ">
                                        <div className="w-[full] h-[1px] bg-[#D9D9D91A] mb-4"></div>
                                        <div className="flex flex-row px-[15px] w-full justify-between items-start gap-2.5">
                                        {(selectedVehicle.isImpounded && !isImpoundGarage) ? (
                                            <>
                                                <Button
                                                    disabled
                                                    className={`h-9 gap-px border border-[#ee111163] w-full rounded shadow-[0px_0px_42.67px_#00000026] [background:radial-gradient(50%_50%_at_50%_50%,rgba(238,17,17,0.17)_0%,rgba(238,17,17,0.08)_100%)] opacity-60 cursor-not-allowed [font-family:'Gilroy-Medium-Medium',Helvetica] font-medium text-[13px]`}
                                                >
                                                    <svg width="16" height="16" viewBox="0 0 16 16" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M8 1C6.61929 1 5.5 2.11929 5.5 3.5V5H4.5C3.67157 5 3 5.67157 3 6.5V13.5C3 14.3284 3.67157 15 4.5 15H11.5C12.3284 15 13 14.3284 13 13.5V6.5C13 5.67157 12.3284 5 11.5 5H10.5V3.5C10.5 2.11929 9.38071 1 8 1ZM9.5 5V3.5C9.5 2.67157 8.82843 2 8 2C7.17157 2 6.5 2.67157 6.5 3.5V5H9.5ZM8 8C8.41421 8 8.75 8.33579 8.75 8.75V11.25C8.75 11.6642 8.41421 12 8 12C7.58579 12 7.25 11.6642 7.25 11.25V8.75C7.25 8.33579 7.58579 8 8 8Z" fill="url(#paint0_radial_lock)" fillOpacity="0.9"/>
                                                        <defs>
                                                            <radialGradient id="paint0_radial_lock" cx="0" cy="0" r="1" gradientUnits="userSpaceOnUse" gradientTransform="translate(8 1) rotate(90) scale(14)">
                                                                <stop stopColor="#EE1111"/>
                                                                <stop offset="1" stopColor="#8C0A0A"/>
                                                            </radialGradient>
                                                        </defs>
                                                    </svg>
                                                    <span className="bg-[radial-gradient(50%_50%_at_50%_0%,rgba(238,17,17,1)_0%,rgba(140,10,10,1)_100%)] bg-clip-text text-transparent [-webkit-background-clip:text] [-webkit-text-fill-color:transparent]">
                                                        {locale.garage.impounded}: {selectedVehicle.impoundLocationLabel || locale.garage.impound}
                                                    </span>
                                                </Button>
                                            </>
                                        ) : selectedVehicle.isParked ? (
                                            <Button
                                                disabled
                                                className={`h-9 gap-px border border-[#3b82f663] w-full rounded shadow-[0px_0px_42.67px_#00000026] [background:radial-gradient(50%_50%_at_50%_50%,rgba(59,130,246,0.17)_0%,rgba(59,130,246,0.08)_100%)] opacity-60 cursor-not-allowed [font-family:'Gilroy-Medium-Medium',Helvetica] font-medium text-[13px]`}
                                            >
                                                <svg width="16" height="16" viewBox="0 0 16 16" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                    <path d="M8 1C6.61929 1 5.5 2.11929 5.5 3.5V5H4.5C3.67157 5 3 5.67157 3 6.5V13.5C3 14.3284 3.67157 15 4.5 15H11.5C12.3284 15 13 14.3284 13 13.5V6.5C13 5.67157 12.3284 5 11.5 5H10.5V3.5C10.5 2.11929 9.38071 1 8 1ZM9.5 5V3.5C9.5 2.67157 8.82843 2 8 2C7.17157 2 6.5 2.67157 6.5 3.5V5H9.5Z" fill="#3b82f6" fillOpacity="0.7"/>
                                                </svg>
                                                <span className="text-[#3b82f6] opacity-70">
                                                    {locale.parking.retrieveVehicle}
                                                </span>
                                            </Button>
                                        ) : (selectedVehicle.isImpounded && isImpoundGarage) ? (
                                            <div className="flex flex-col w-full gap-2">
                                                {/* Police: Return to Owner's Garage button */}
                                                {isPolice && (
                                                    <Button
                                                        onClick={() => handleReturnImpoundedToGarage()}
                                                        className="h-9 gap-2 w-full rounded border border-[#3b82f6] shadow-[0px_0px_42.67px_#00000026] [background:radial-gradient(50%_50%_at_50%_50%,rgba(59,130,246,0.17)_0%,rgba(59,130,246,0.08)_100%)] hover:[background:radial-gradient(50%_50%_at_50%_50%,rgba(59,130,246,0.25)_0%,rgba(59,130,246,0.12)_100%)] [font-family:'Gilroy-Medium',Helvetica] font-medium text-[13px]"
                                                    >
                                                        <svg width="16" height="16" viewBox="0 0 16 16" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                            <path d="M8 1L3 5V14H6V9H10V14H13V5L8 1Z" stroke="#3b82f6" strokeWidth="1.5" strokeLinecap="round" strokeLinejoin="round"/>
                                                        </svg>
                                                        <span className="text-[#3b82f6]">{locale.garage.returnToGarage}</span>
                                                    </Button>
                                                )}

                                                {/* Retrieve Vehicle button */}
                                                <Button
                                                    onClick={() => handleRetrieveImpoundedVehicle()}
                                                    disabled={!isPolice && (!selectedVehicle.canRetrieve || !selectedVehicle.retrievable)}
                                                    className={`h-9 text-black gap-px border w-full rounded [font-family:'Gilroy-Medium',Helvetica] font-medium text-[13px] ${(!isPolice && (!selectedVehicle.canRetrieve || !selectedVehicle.retrievable)) ? 'opacity-50 cursor-not-allowed' : ''}`}
                                                    style={{
                                                        background: `linear-gradient(152.92deg, ${themeSettings?.primaryColor} 16.92%, ${themeSettings?.secondaryColor} 163.82%)`,
                                                        borderColor: themeSettings?.primaryColor
                                                    }}
                                                    onMouseEnter={(e) => {
                                                        e.currentTarget.style.boxShadow = `0px 4px 8px rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.15)`;
                                                    }}
                                                    onMouseLeave={(e) => {
                                                        e.currentTarget.style.boxShadow = 'none';
                                                    }}
                                                >
                                                    <span className="text-[#1C1C1C] text-[13px] font-[400]" style={{
                                                        fontFamily: 'Gilroy-SemiBold'
                                                    }}>
                                                        {selectedVehicle.impoundCost && selectedVehicle.impoundCost > 0
                                                            ? `${locale.impound.payAndRetrieve} $${selectedVehicle.impoundCost.toLocaleString()}`
                                                            : locale.impound.retrieveVehicle}
                                                    </span>
                                                </Button>
                                            </div>
                                        ) : (
                                            <>
                                                <Button
                                                    onClick={() => setIsTransferOpen(true)}
                                                    className={`h-9 gap-px border w-full rounded shadow-[0px_0px_42.67px_#00000026] [font-family:'Gilroy-Medium-Medium',Helvetica] font-medium text-[13px]`}
                                                    style={{
                                                        borderColor: `rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.39)`,
                                                        background: `radial-gradient(50% 50% at 50% 50%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.17) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.08) 100%)`,
                                                    }}
                                                    onMouseEnter={(e) => {
                                                        e.currentTarget.style.background = `radial-gradient(50% 50% at 50% 50%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.25) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.12) 100%)`;
                                                    }}
                                                    onMouseLeave={(e) => {
                                                        e.currentTarget.style.background = `radial-gradient(50% 50% at 50% 50%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.17) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.08) 100%)`;
                                                    }}
                                                >
                                                    <span
                                                        style={{
                                                            background: `radial-gradient(50% 50% at 50% 0%, ${themeSettings?.primaryColor} 0%, ${themeSettings?.secondaryColor} 100%)`,
                                                            WebkitBackgroundClip: 'text',
                                                            WebkitTextFillColor: 'transparent',
                                                            backgroundClip: 'text',
                                                        }}
                                                    >
                                                        {locale.garage.transferVehicle}
                                                    </span>
                                                </Button>
                                            </>
                                        )}
                                        </div>
                                    </div>
                                    )}
                                </>
                            ) : (
                                <div className="w-full h-full flex flex-col items-center justify-center gap-8 px-8">
                                    <div className="flex flex-col items-center gap-4">
                                        <div className="w-24 h-24 rounded-full flex items-center justify-center relative" style={{
                                            background: `radial-gradient(50% 50% at 50% 50%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.1) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.03) 100%)`,
                                            border: `2px solid rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.2)`
                                        }}>
                                            <svg width="48" height="48" viewBox="0 0 48 48" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                <rect x="8" y="20" width="32" height="12" rx="2" stroke="url(#paint0_linear)" strokeWidth="2" opacity="0.4"/>
                                                <path d="M12 20L16 14H32L36 20" stroke="url(#paint1_linear)" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" opacity="0.4"/>
                                                <circle cx="15" cy="32" r="3" stroke="url(#paint2_linear)" strokeWidth="2" opacity="0.5"/>
                                                <circle cx="33" cy="32" r="3" stroke="url(#paint3_linear)" strokeWidth="2" opacity="0.5"/>
                                                <defs>
                                                    <linearGradient id="paint0_linear" x1="24" y1="20" x2="24" y2="32" gradientUnits="userSpaceOnUse">
                                                        <stop stopColor={themeSettings?.primaryColor}/>
                                                        <stop offset="1" stopColor={themeSettings?.secondaryColor}/>
                                                    </linearGradient>
                                                    <linearGradient id="paint1_linear" x1="24" y1="14" x2="24" y2="20" gradientUnits="userSpaceOnUse">
                                                        <stop stopColor={themeSettings?.primaryColor}/>
                                                        <stop offset="1" stopColor={themeSettings?.secondaryColor}/>
                                                    </linearGradient>
                                                    <linearGradient id="paint2_linear" x1="15" y1="29" x2="15" y2="35" gradientUnits="userSpaceOnUse">
                                                        <stop stopColor={themeSettings?.primaryColor}/>
                                                        <stop offset="1" stopColor={themeSettings?.secondaryColor}/>
                                                    </linearGradient>
                                                    <linearGradient id="paint3_linear" x1="33" y1="29" x2="33" y2="35" gradientUnits="userSpaceOnUse">
                                                        <stop stopColor={themeSettings?.primaryColor}/>
                                                        <stop offset="1" stopColor={themeSettings?.secondaryColor}/>
                                                    </linearGradient>
                                                </defs>
                                            </svg>
                                        </div>
                                        <div className="flex flex-col items-center gap-2">
                                            <div className="[text-shadow:0px_4px_8px_#00000026] text-[#F2F2F2] font-[400] text-[1.25rem]" style={{
                                                fontFamily: 'Gilroy-SemiBold'
                                            }}>
                                                {locale.garage.noVehicleSelected}
                                            </div>
                                            <div className="text-[#DDDDDDB2] font-[400] text-center text-[0.875rem] max-w-[20rem]" style={{
                                                fontFamily: 'Gilroy-Regular'
                                            }}>
                                                {locale.garage.selectVehicleHint}
                                            </div>
                                        </div>
                                    </div>
                                </div>
                            )}
                        </div>

                        
                        <style >
                            {`
                                .scroll-wrapper::-webkit-scrollbar {
                                    width: 1px;
                                }

                                .scroll-wrapper::-webkit-scrollbar-button {
                                    display: none;
                                    height: 0;
                                    width: 0;
                                }

                                .scroll-wrapper::-webkit-scrollbar-track {
                                    background: #FFFFFF1A;
                                }

                                .scroll-wrapper::-webkit-scrollbar-thumb {
                                    background: #FFFFFF38;
                                    border-radius: 1px;
                                }
                            `}
                        </style>

                        <div className="w-[57.125rem] grid grid-flow-row grid-cols-2 gap-3 h-[41.125rem] content-start overflow-y-auto overflow-x-hidden scroll-wrapper pr-2">
                            {filteredAndSortedVehicles.length === 0 && (
                                <div className="col-span-2 flex flex-col items-center justify-center h-[20rem] gap-4">
                                    <svg width="120" height="72" viewBox="0 0 100 60" fill="none" xmlns="http://www.w3.org/2000/svg" opacity="0.3">
                                        <path
                                            d="M10 38 L10 32 C10 30 11 28 13 28 L22 28 L28 18 C29 16 31 15 33 15 L52 15 C54 15 56 16 57 18 L65 28 L85 28 C88 28 90 30 90 33 L90 38"
                                            stroke="#DDDDDD"
                                            strokeWidth="2"
                                            strokeLinecap="round"
                                            strokeLinejoin="round"
                                            fill="none"
                                        />
                                        <path
                                            d="M32 17 L30.5 26 L42 26 L42 17 Z"
                                            stroke="#DDDDDD"
                                            strokeWidth="1.5"
                                            fill="#DDDDDD"
                                            fillOpacity="0.1"
                                            strokeLinejoin="round"
                                        />
                                        <path
                                            d="M44 17 L44 26 L58 26 L54 17 Z"
                                            stroke="#DDDDDD"
                                            strokeWidth="1.5"
                                            fill="#DDDDDD"
                                            fillOpacity="0.1"
                                            strokeLinejoin="round"
                                        />
                                        <circle cx="25" cy="42" r="6" stroke="#DDDDDD" strokeWidth="2" fill="none" />
                                        <circle cx="25" cy="42" r="2.5" fill="#DDDDDD" fillOpacity="0.3" />
                                        <circle cx="75" cy="42" r="6" stroke="#DDDDDD" strokeWidth="2" fill="none" />
                                        <circle cx="75" cy="42" r="2.5" fill="#DDDDDD" fillOpacity="0.3" />
                                        <path d="M10 38 L90 38" stroke="#DDDDDD" strokeWidth="2" strokeLinecap="round" />
                                    </svg>
                                    <div className="text-center">
                                        <div className="text-[#DDDDDD66] text-[1rem] font-medium" style={{ fontFamily: 'Gilroy-SemiBold' }}>
                                            {locale.garage.noVehicles}
                                        </div>
                                        <div className="text-[#DDDDDD44] text-[0.875rem] mt-1" style={{ fontFamily: 'Gilroy-Regular' }}>
                                            {searchQuery ? locale.garage.noVehiclesMatch : locale.garage.garageEmpty}
                                        </div>
                                    </div>
                                </div>
                            )}
                            {filteredAndSortedVehicles.map((vehicle, index) => (
                                <motion.div
                                    key={getVehicleKey(vehicle)}
                                    initial={{ opacity: 0, y: 20 }}
                                    animate={{ opacity: 1, y: 0 }}
                                    transition={{
                                        duration: 0.3,
                                        ease: [0.16, 1, 0.3, 1],
                                        delay: 0.3 + index * 0.05
                                    }}
                                    whileHover={{ opacity: 0.85 }}
                                    whileTap={{ opacity: 0.7 }}
                                    onClick={() => setSelectedVehicle(vehicle)}
                                    className="relative w-[27.5rem] cursor-pointer outline-none focus:outline-none h-[6.438rem] border border-solid rounded-[5px] flex flex-row items-center transition-all duration-300"
                                    style={{
                                        borderColor: selectedVehicle && getVehicleKey(selectedVehicle) === getVehicleKey(vehicle)
                                            ? `rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.39)`
                                            : 'rgba(255, 255, 255, 0.1)',
                                        background: selectedVehicle && getVehicleKey(selectedVehicle) === getVehicleKey(vehicle)
                                            ? `radial-gradient(79.03% 79.03% at 50% 20.97%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.25) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.0625) 100%), linear-gradient(0deg, rgba(21, 20, 25, 0.98), rgba(21, 20, 25, 0.98))`
                                            : undefined,
                                    }}
                                    onMouseEnter={(e) => {
                                        if (!(selectedVehicle && getVehicleKey(selectedVehicle) === getVehicleKey(vehicle))) {
                                            e.currentTarget.style.borderColor = `rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.39)`;
                                        }
                                    }}
                                    onMouseLeave={(e) => {
                                        if (!(selectedVehicle && getVehicleKey(selectedVehicle) === getVehicleKey(vehicle))) {
                                            e.currentTarget.style.borderColor = 'rgba(255, 255, 255, 0.1)';
                                        }
                                    }}
                                >
                                    <div className="w-[129px] h-[93px] flex-shrink-0 flex items-center justify-center pl-[10px] pr-5">
                                        <VehicleImage
                                            alt={vehicle.vehicleName}
                                            src={`${ImageLoc}/${String(vehicle.vehicleName || '').toLowerCase()}.png`}
                                            useImages={useVehicleImages}
                                            themeSettings={themeSettings}
                                        />
                                    </div>

                                    <div className="flex flex-col items-start justify-center gap-1">
                                        <div className="relative font-[400] text-[#DDDDDDB2] [text-shadow:0px_4px_8px_#00000026] leading-none" style={{
                                            fontFamily: 'Gilroy-Regular'
                                        }}>
                                            {vehicle.garageType ? vehicle.garageType.charAt(0).toUpperCase() + vehicle.garageType.slice(1) : ''}
                                        </div>

                                        <div className="flex gap-2 flex-row">
                                            <div className="[text-shadow:0px_4px_8px_#00000026] text-[#F2F2F2] font-[400] leading-none" style={{
                                                fontFamily: 'Gilroy-SemiBold'
                                            }}>
                                                {getDisplayName(vehicle)}
                                            </div>

                                            {!vehicle.isJobVehicle && (
                                                <svg className="" width="17" height="15" viewBox="0 0 17 17" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                    <path d="M7.72199 2.15513C8.04039 1.51055 8.95981 1.51055 9.2782 2.15513L10.9966 5.6373L14.8393 6.19582C15.5512 6.29923 15.8356 7.17403 15.3203 7.67588L12.5401 10.3863L13.1963 14.2138C13.3178 14.9221 12.5737 15.4629 11.9373 15.1283L8.5001 13.3213L5.06291 15.1283C4.42647 15.4629 3.68237 14.9225 3.80385 14.2134L4.46047 10.3863L1.67991 7.67588C1.1646 7.17403 1.44899 6.29923 2.16051 6.19582L6.00322 5.6373L7.72199 2.15513ZM8.5001 2.57942L6.79301 6.0375C6.73076 6.16361 6.63879 6.2727 6.52503 6.35537C6.41126 6.43805 6.2791 6.49183 6.13993 6.51209L2.32343 7.06707L5.08522 9.75909C5.18595 9.85732 5.26128 9.97858 5.30471 10.1124C5.34815 10.2462 5.35839 10.3886 5.33456 10.5273L4.68289 14.3282L8.09635 12.5336C8.22086 12.4682 8.35943 12.434 8.5001 12.434C8.64077 12.434 8.77933 12.4682 8.90385 12.5336L12.3173 14.3282L11.6656 10.5273C11.6418 10.3886 11.652 10.2462 11.6955 10.1124C11.7389 9.97858 11.8142 9.85732 11.915 9.75909L14.6768 7.06742L10.8603 6.5128C10.721 6.49259 10.5888 6.43883 10.475 6.35616C10.3611 6.27348 10.2691 6.16437 10.2068 6.03821L8.5001 2.57942Z" fill={vehicle.isFav ? themeSettings?.primaryColor : "#CCCCCC"} fillOpacity={vehicle.isFav ? 1 : 0.7}/>
                                                </svg>
                                            )}
                                        </div>

                                        <div className="flex items-center gap-2 mt-[0.5rem]">
                                            <div
                                                className="w-[8.125rem] h-[1.625rem] flex items-center justify-center rounded-[0.25rem] transition-all duration-300"
                                                style={{
                                                    background: selectedVehicle && getVehicleKey(selectedVehicle) === getVehicleKey(vehicle)
                                                        ? `radial-gradient(111.25% 111.25% at 50% 100%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.7) 0%, rgba(${hexToRgb(themeSettings?.secondaryColor)}, 0) 100%)`
                                                        : `radial-gradient(79.03% 79.03% at 50% 20.97%, rgba(255, 255, 255, 0.05) 0%, rgba(153, 153, 153, 0.0125) 100%),
                                                        linear-gradient(180deg, rgba(255, 255, 255, 0.11) -35.33%, rgba(255, 255, 255, 0) 50%)`,
                                                    border: selectedVehicle && getVehicleKey(selectedVehicle) === getVehicleKey(vehicle)
                                                        ? `0.7px solid rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.7)`
                                                        : '0.5px solid #99999933',
                                                    borderTop: selectedVehicle && getVehicleKey(selectedVehicle) === getVehicleKey(vehicle)
                                                        ? `0.7px solid rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.7)`
                                                        : '0.5px solid #99999933',
                                                    boxShadow: selectedVehicle && getVehicleKey(selectedVehicle) === getVehicleKey(vehicle)
                                                        ? `0px 4px 8px 0px rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.15)`
                                                        : '0px 4px 8px 0px #0000002E'
                                                }}
                                            >
                                                <div className="font-[400] text-[0.875rem]" style={{
                                                    fontFamily: 'Gilroy-Medium',
                                                    color: selectedVehicle && getVehicleKey(selectedVehicle) === getVehicleKey(vehicle) ? '#DDDDDD' : '#DDDDDD99'
                                                }}>
                                                    {vehicle.plate}
                                                </div>
                                            </div>
                                            {vehicle.insurance && (
                                                <div
                                                    className="h-[1.625rem] px-2 flex items-center justify-center rounded-[0.25rem] border-[0.5px]"
                                                    style={{
                                                        backgroundColor: `${vehicle.insurance.color}20`,
                                                        borderColor: `${vehicle.insurance.color}66`
                                                    }}
                                                    title={`${vehicle.insurance.label} ${locale.insurance.title} - ${vehicle.insurance.coverage}% ${locale.insurance.coverage.toLowerCase()}`}
                                                >
                                                    <svg width="12" height="12" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M12 22C12 22 20 18 20 12V5L12 2L4 5V12C4 18 12 22 12 22Z" stroke={vehicle.insurance.color} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                        <path d="M9 12L11 14L15 10" stroke={vehicle.insurance.color} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                    </svg>
                                                </div>
                                            )}
                                        </div>
                                    </div>

                                    <div className="absolute top-1/2 -translate-y-1/2 right-4">
                                        {vehicle.isImpounded ? (
                                            <div className="flex w-[5rem] gap-[4px] h-[1.375rem] rounded-[0.25rem] border-[0.8px] pt-[6px] pb-[6px] border-[#DE3134] items-center justify-center flex-row">
                                                <svg width="16" height="16" viewBox="0 0 16 16" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                    <path d="M8.62501 11C8.62501 11.1657 8.55917 11.3247 8.44196 11.4419C8.32475 11.5591 8.16577 11.625 8.00001 11.625C7.83425 11.625 7.67528 11.5591 7.55807 11.4419C7.44086 11.3247 7.37501 11.1657 7.37501 11C7.37501 10.8342 7.44086 10.6753 7.55807 10.558C7.67528 10.4408 7.83425 10.375 8.00001 10.375C8.16577 10.375 8.32475 10.4408 8.44196 10.558C8.55917 10.6753 8.62501 10.8342 8.62501 11ZM8.00001 4.49998C7.8674 4.49998 7.74023 4.55266 7.64646 4.64643C7.55269 4.7402 7.50001 4.86737 7.50001 4.99998V8.99998C7.50001 9.13259 7.55269 9.25977 7.64646 9.35354C7.74023 9.4473 7.8674 9.49998 8.00001 9.49998C8.13262 9.49998 8.2598 9.4473 8.35357 9.35354C8.44734 9.25977 8.50001 9.13259 8.50001 8.99998V4.99998C8.50001 4.86737 8.44734 4.7402 8.35357 4.64643C8.2598 4.55266 8.13262 4.49998 8.00001 4.49998ZM6.46801 1.90448C7.13401 0.699482 8.86601 0.699482 9.53201 1.90448L14.7785 11.404C15.423 12.57 14.579 14 13.247 14H2.75351C1.42101 14 0.577513 12.57 1.22151 11.404L6.46801 1.90448ZM8.65651 2.38798C8.59169 2.27064 8.4966 2.17281 8.38114 2.10468C8.26568 2.03656 8.13407 2.00062 8.00001 2.00062C7.86595 2.00062 7.73434 2.03656 7.61888 2.10468C7.50342 2.17281 7.40833 2.27064 7.34351 2.38798L2.09701 11.8875C2.03397 12.0017 2.0018 12.1303 2.00367 12.2607C2.00554 12.3911 2.04138 12.5188 2.10767 12.6311C2.17396 12.7435 2.26839 12.8366 2.38165 12.9013C2.49491 12.9659 2.62308 13 2.75351 13H13.247C13.3774 13 13.5056 12.9659 13.6189 12.9013C13.7321 12.8366 13.8266 12.7435 13.8929 12.6311C13.9591 12.5188 13.995 12.3911 13.9969 12.2607C13.9987 12.1303 13.9666 12.0017 13.9035 11.8875L8.65651 2.38798Z" fill="#DE3134"/>
                                                </svg>
                                                <div className="font-[400] text-[12px] text-[#DE3134] " style={{
                                                    fontFamily: 'Gilroy-Medium'
                                                }}>
                                                    Impound
                                                </div>
                                            </div>
                                        ) : vehicle.isJobVehicle ? (
                                            <div
                                                className="flex items-center gap-1 px-2 py-1 rounded bg-opacity-20 border border-opacity-40"
                                                style={{
                                                    backgroundColor: `${jobTagColor}33`,
                                                    borderColor: `${jobTagColor}66`
                                                }}
                                            >
                                                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                    <path d="M20 7H4C2.89543 7 2 7.89543 2 9V19C2 20.1046 2.89543 21 4 21H20C21.1046 21 22 20.1046 22 19V9C22 7.89543 21.1046 7 20 7Z" stroke={jobTagColor} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                    <path d="M16 21V5C16 4.46957 15.7893 3.96086 15.4142 3.58579C15.0391 3.21071 14.5304 3 14 3H10C9.46957 3 8.96086 3.21071 8.58579 3.58579C8.21071 3.96086 8 4.46957 8 5V21" stroke={jobTagColor} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                </svg>
                                                <span className="text-[11px] font-medium" style={{ fontFamily: 'Gilroy-Medium', color: jobTagColor }}>
                                                    {locale.garage.job}
                                                </span>
                                            </div>
                                        ) : vehicle.isParked ? (
                                            <div className="flex w-[5rem] gap-[4px] h-[1.375rem] rounded-[0.25rem] border-[0.8px] pt-[6px] pb-[6px] border-[#3b82f6] items-center justify-center flex-row">
                                                <svg width="14" height="14" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                    <path d="M6 19V5C6 4.44772 6.44772 4 7 4H17C17.5523 4 18 4.44772 18 5V19C18 19.5523 17.5523 20 17 20H7C6.44772 20 6 19.5523 6 19Z" stroke="#3b82f6" strokeWidth="1.5"/>
                                                    <path d="M9 8H15M9 12H15M9 16H12" stroke="#3b82f6" strokeWidth="1.5" strokeLinecap="round"/>
                                                </svg>
                                                <div className="font-[400] text-[12px] text-[#3b82f6]" style={{
                                                    fontFamily: 'Gilroy-Medium'
                                                }}>
                                                    {locale.garage.parked}
                                                </div>
                                            </div>
                                        ) : (vehicle.garageType === 'car' || vehicle.garageType === 'air' || vehicle.garageType === 'boat') ? (
                                                <div className="flex items-center justify-center gap-1 flex-row">
                                                    <svg width="16" height="16" viewBox="0 0 16 16" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                        <path d="M4.04003 3.24081C4.56004 2.72074 5.17741 2.30819 5.85687 2.02673C6.53633 1.74527 7.26458 1.6004 8.00003 1.6004C8.73548 1.6004 9.46373 1.74527 10.1432 2.02673C10.8226 2.30819 11.44 2.72074 11.96 3.24081C13.0104 4.29168 13.6004 5.71664 13.6004 7.20241C13.6004 8.68818 13.0104 10.1131 11.96 11.164L11.0576 12.0552L9.10883 13.9512C8.82897 14.2221 8.45965 14.3811 8.07057 14.3984C7.68149 14.4156 7.29955 14.2898 6.99683 14.0448L6.89123 13.9512L5.25683 12.3632L4.04083 11.1632C2.99075 10.1124 2.40088 8.68758 2.40088 7.20201C2.40088 5.71643 2.98995 4.29164 4.04003 3.24081ZM11.3968 3.80481C10.951 3.35852 10.4217 3.00448 9.83894 2.76292C9.25623 2.52136 8.63162 2.39703 8.00083 2.39703C7.37003 2.39703 6.74542 2.52136 6.16271 2.76292C5.58 3.00448 5.05062 3.35852 4.60483 3.80481C3.72929 4.68151 3.226 5.86236 3.19992 7.1011C3.17384 8.33984 3.62697 9.54083 4.46483 10.4536L4.60483 10.6L5.06083 11.0536L7.44643 13.3776L7.52083 13.4416C7.6593 13.5455 7.82773 13.6016 8.00083 13.6016C8.17392 13.6016 8.34235 13.5455 8.48083 13.4416L8.55523 13.3776L10.3392 11.6432L11.3968 10.6L11.5376 10.4536C12.3751 9.54077 12.828 8.33989 12.8018 7.10134C12.7755 5.86279 12.2722 4.68136 11.3968 3.80481ZM8.00003 5.00001C8.28893 5.00006 8.575 5.05702 8.8419 5.16763C9.1088 5.27823 9.35129 5.44033 9.55554 5.64465C9.7598 5.84898 9.9218 6.09154 10.0323 6.35847C10.1428 6.62541 10.1997 6.9115 10.1996 7.20041C10.1996 7.48932 10.1426 7.77538 10.032 8.04228C9.9214 8.30918 9.7593 8.55167 9.55498 8.75593C9.35065 8.96018 9.1081 9.12218 8.84116 9.2327C8.57422 9.34321 8.28813 9.40006 7.99923 9.40001C7.41575 9.40001 6.85617 9.16822 6.44359 8.75564C6.03101 8.34306 5.79923 7.78348 5.79923 7.20001C5.79923 6.61653 6.03101 6.05695 6.44359 5.64437C6.85617 5.23179 7.41575 5.00001 7.99923 5.00001M7.99923 5.80001C7.62792 5.80001 7.27183 5.94751 7.00928 6.21006C6.74673 6.47261 6.59923 6.8287 6.59923 7.20001C6.59923 7.57131 6.74673 7.92741 7.00928 8.18996C7.27183 8.45251 7.62792 8.60001 7.99923 8.60001C8.37053 8.60001 8.72662 8.45251 8.98918 8.18996C9.25173 7.92741 9.39923 7.57131 9.39923 7.20001C9.39923 6.8287 9.25173 6.47261 8.98918 6.21006C8.72662 5.94751 8.37053 5.80001 7.99923 5.80001Z" fill={themeSettings?.primaryColor}/>
                                                    </svg>

                                                    <div className="font-[400] text-[0.875rem]" style={{
                                                        fontFamily: 'Gilroy-SemiBold',
                                                        color: themeSettings?.primaryColor
                                                    }}>
                                                        {getGarageLabel(data.garages, vehicle.garageName, locale, vehicle.isJobVehicle)}
                                                    </div>
                                                </div>
                                            ) : vehicle.garageType === 'depot' ? (
                                                <>
                                                    <div className="flex items-center justify-center gap-1 flex-row">
                                                        <svg width="16" height="16" viewBox="0 0 16 16" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                            <path d="M4.04003 3.24081C4.56004 2.72074 5.17741 2.30819 5.85687 2.02673C6.53633 1.74527 7.26458 1.6004 8.00003 1.6004C8.73548 1.6004 9.46373 1.74527 10.1432 2.02673C10.8226 2.30819 11.44 2.72074 11.96 3.24081C13.0104 4.29168 13.6004 5.71664 13.6004 7.20241C13.6004 8.68818 13.0104 10.1131 11.96 11.164L11.0576 12.0552L9.10883 13.9512C8.82897 14.2221 8.45965 14.3811 8.07057 14.3984C7.68149 14.4156 7.29955 14.2898 6.99683 14.0448L6.89123 13.9512L5.25683 12.3632L4.04083 11.1632C2.99075 10.1124 2.40088 8.68758 2.40088 7.20201C2.40088 5.71643 2.98995 4.29164 4.04003 3.24081ZM11.3968 3.80481C10.951 3.35852 10.4217 3.00448 9.83894 2.76292C9.25623 2.52136 8.63162 2.39703 8.00083 2.39703C7.37003 2.39703 6.74542 2.52136 6.16271 2.76292C5.58 3.00448 5.05062 3.35852 4.60483 3.80481C3.72929 4.68151 3.226 5.86236 3.19992 7.1011C3.17384 8.33984 3.62697 9.54083 4.46483 10.4536L4.60483 10.6L5.06083 11.0536L7.44643 13.3776L7.52083 13.4416C7.6593 13.5455 7.82773 13.6016 8.00083 13.6016C8.17392 13.6016 8.34235 13.5455 8.48083 13.4416L8.55523 13.3776L10.3392 11.6432L11.3968 10.6L11.5376 10.4536C12.3751 9.54077 12.828 8.33989 12.8018 7.10134C12.7755 5.86279 12.2722 4.68136 11.3968 3.80481ZM8.00003 5.00001C8.28893 5.00006 8.575 5.05702 8.8419 5.16763C9.1088 5.27823 9.35129 5.44033 9.55554 5.64465C9.7598 5.84898 9.9218 6.09154 10.0323 6.35847C10.1428 6.62541 10.1997 6.9115 10.1996 7.20041C10.1996 7.48932 10.1426 7.77538 10.032 8.04228C9.9214 8.30918 9.7593 8.55167 9.55498 8.75593C9.35065 8.96018 9.1081 9.12218 8.84116 9.2327C8.57422 9.34321 8.28813 9.40006 7.99923 9.40001C7.41575 9.40001 6.85617 9.16822 6.44359 8.75564C6.03101 8.34306 5.79923 7.78348 5.79923 7.20001C5.79923 6.61653 6.03101 6.05695 6.44359 5.64437C6.85617 5.23179 7.41575 5.00001 7.99923 5.00001M7.99923 5.80001C7.62792 5.80001 7.27183 5.94751 7.00928 6.21006C6.74673 6.47261 6.59923 6.8287 6.59923 7.20001C6.59923 7.57131 6.74673 7.92741 7.00928 8.18996C7.27183 8.45251 7.62792 8.60001 7.99923 8.60001C8.37053 8.60001 8.72662 8.45251 8.98918 8.18996C9.25173 7.92741 9.39923 7.57131 9.39923 7.20001C9.39923 6.8287 9.25173 6.47261 8.98918 6.21006C8.72662 5.94751 8.37053 5.80001 7.99923 5.80001Z" fill="#E87946"/>
                                                        </svg>


                                                        <div className="font-[400] text-[#E87946] text-[0.875rem]" style={{
                                                            fontFamily: 'Gilroy-SemiBold'
                                                        }}>
                                                            {vehicle.garageName}
                                                        </div>
                                                    </div>
                                                </>
                                            ) : (
                                                <>

                                                </>
                                            )
                                        }
                                    </div>
                                </motion.div>
                            ))}
                        </div>
                    </div>
                </motion.div>
            </div>

            <Dialog open={isTransferOpen} onOpenChange={setIsTransferOpen} >
                <DialogContent
                    aria-describedby={undefined}
                    className="max-w-[22.5rem] p-0 gap-0 rounded-[5px]"
                    style={{
                        backdropFilter: 'blur(4px)',
                        background: `
                                    linear-gradient(0deg, rgba(37, 33, 48, 0.6), rgba(37, 33, 48, 0.6)),
                                    linear-gradient(0deg, rgba(45, 43, 54, 0.2), rgba(45, 43, 54, 0.2)),
                                    linear-gradient(0deg, rgba(0, 0, 0, 0.8), rgba(0, 0, 0, 0.8))`,

                        border: '0.6px solid #DDDDDD1A'
                    }}
                >
                    <div className="flex items-center justify-between px-6 pt-6 pb-2">
                        <div className="text-[#F2F2F2] text-[17px] font-[300]" style={{
                            fontFamily: 'Gilroy-SemiBold',
                            textShadow: '0px 4px 8px rgba(0, 0, 0, 0.15)'
                        }}>
                            Transfer
                        </div>
                        <button
                            onClick={handleCancel}
                            className="text-[#DDDDDD66] hover:text-[#DDDDDD] transition-colors"
                        >
                            <X className="w-5 h-5" />
                        </button>
                    </div>

                    <div className="flex flex-col gap-5 px-6 pb-4">
                        <div className="text-[#F84935] text-[0.813rem] font-[400]" style={{
                            fontFamily: 'Gilroy-Regular'
                        }}>
                            {locale.garage.selectTransferType}
                        </div>
                    </div>

                    <div className="flex items-center flex-col gap-2">
                        <Select value={transferType} onValueChange={(value: 'garage' | 'player') => {
                            setTransferType(value);
                            setSelectedGarage('');
                            setSelectedPlayer('');
                        }}>
                            <SelectTrigger
                                className="h-[2.188rem] w-[310px] px-4 border-[0.5px] border-[#FFFFFF1B] bg-transparent rounded-[0.188rem] text-white text-[0.813rem] font-[400] focus:outline-none focus:ring-0 focus:ring-offset-0"
                                style={{
                                    fontFamily: 'Gilroy-Regular',
                                    background: 'transparent'
                                }}
                            >
                                <SelectValue style={{fontFamily: 'Gilroy-Regular'}} placeholder={locale.garage.selectTransferType} />
                            </SelectTrigger>

                            <SelectContent
                                className="bg-[#252130] border-[#FFFFFF1B] rounded-[0.188rem]"
                                style={{
                                    backdropFilter: 'blur(2px)'
                                }}
                            >
                                <SelectItem
                                    value="garage"
                                    className="text-white hover:bg-[#2D2B36] hover:text-white focus:bg-[#2D2B36] focus:text-white text-[0.813rem]"
                                    style={{ fontFamily: 'Gilroy-Regular' }}
                                >
                                    Garage Transfer
                                </SelectItem>
                                {playerTransferEnabled && (
                                    <SelectItem
                                        value="player"
                                        className="text-white hover:bg-[#2D2B36] hover:text-white focus:bg-[#2D2B36] focus:text-white text-[0.813rem]"
                                        style={{ fontFamily: 'Gilroy-Regular' }}
                                    >
                                        Player Transfer
                                    </SelectItem>
                                )}
                            </SelectContent>
                        </Select>
                    </div>

                    {transferType === 'garage' && (
                        <div className="flex items-center flex-col gap-2  mt-5">
                            <Select value={selectedGarage} onValueChange={setSelectedGarage}>
                                <SelectTrigger
                                    className="h-[2.188rem] px-4 w-[310px] border-[0.5px] border-[#FFFFFF1B] bg-transparent rounded-[0.188rem] text-white text-[0.813rem] font-[400] focus:outline-none focus:ring-0 focus:ring-offset-0"
                                    style={{
                                        fontFamily: 'Gilroy-Regular',
                                        background: 'transparent'
                                    }}
                                >
                                    <SelectValue placeholder={locale.garage.selectGarage} />
                                </SelectTrigger>
                                <SelectContent
                                    className="bg-[#252130] border-[#FFFFFF1B] rounded-[0.188rem]"
                                    style={{
                                        backdropFilter: 'blur(2px)'
                                    }}
                                >
                                    {transferableGarages.map((garage: { id: string; name: string }) => (
                                        <SelectItem
                                            key={garage.id}
                                            value={garage.id}
                                            className="text-white hover:bg-[#2D2B36] hover:text-white focus:bg-[#2D2B36] focus:text-white text-[0.813rem]"
                                            style={{ fontFamily: 'Gilroy-Regular' }}
                                        >
                                            {garage.name}
                                        </SelectItem>
                                    ))}
                                </SelectContent>
                            </Select>
                        </div>
                    )}

                    {transferType === 'player' && (
                        <div className="flex items-center flex-col gap-2 mt-5">
                            {!canTransferVehicle && (
                                <div className="text-[#F84935] text-[0.75rem] font-[400] mb-2" style={{ fontFamily: 'Gilroy-Regular' }}>
                                    This vehicle cannot be transferred (blacklisted)
                                </div>
                            )}
                            <Select value={selectedPlayer} onValueChange={setSelectedPlayer} disabled={!canTransferVehicle}>
                                <SelectTrigger
                                    className="h-[2.188rem] w-[310px] px-4 border-[0.5px] border-[#FFFFFF1B] bg-transparent rounded-[0.188rem] text-white text-[0.813rem] font-[400] focus:outline-none focus:ring-0 focus:ring-offset-0 disabled:opacity-50"
                                    style={{
                                        fontFamily: 'Gilroy-Regular',
                                        background: 'transparent'
                                    }}
                                >
                                    <SelectValue placeholder={isLoadingPlayers ? `${locale.common.loading}` : (players.length === 0 ? locale.garage.noPlayersAvailable : locale.garage.selectPlayer)} />
                                </SelectTrigger>
                                <SelectContent
                                    className="bg-[#252130] border-[#FFFFFF1B] rounded-[0.188rem]"
                                    style={{
                                        backdropFilter: 'blur(2px)'
                                    }}
                                >
                                    {players.map((player) => (
                                        <SelectItem
                                            key={player.id}
                                            value={player.id.toString()}
                                            className="text-white hover:bg-[#2D2B36] hover:text-white focus:bg-[#2D2B36] focus:text-white text-[0.813rem]"
                                            style={{ fontFamily: 'Gilroy-Regular' }}
                                        >
                                            {player.name} ({player.distance}m)
                                        </SelectItem>
                                    ))}
                                </SelectContent>
                            </Select>
                            <Button
                                onClick={fetchNearbyPlayers}
                                disabled={isLoadingPlayers}
                                className="h-[1.5rem] w-[310px] rounded border text-[0.7rem] font-[400] mt-1"
                                style={{
                                    fontFamily: 'Gilroy-Regular',
                                    background: 'transparent',
                                    border: '1px solid #FFFFFF1B',
                                    color: themeSettings?.primaryColor
                                }}
                            >
                                {isLoadingPlayers ? `${locale.common.loading}` : locale.garage.refreshPlayerList}
                            </Button>
                        </div>
                    )}

                    <div className="flex flex-row-reverse gap-3 mr-6  pb-6 pt-5">
                        <Button
                            onClick={handleTransferClick}
                            disabled={!transferType || (transferType === 'garage' && !selectedGarage) || (transferType === 'player' && (!selectedPlayer || !canTransferVehicle))}
                            className="h-[1.875rem] w-[100px] rounded border text-[0.813rem] font-[400] disabled:opacity-50 disabled:cursor-not-allowed"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: `linear-gradient(152.92deg, ${themeSettings?.primaryColor} 16.92%, ${themeSettings?.secondaryColor} 163.82%)`,
                                border: `1px solid ${themeSettings?.primaryColor}`,
                                color: '#1C1C1C',
                            }}
                            onMouseEnter={(e) => {
                                e.currentTarget.style.boxShadow = `0px 4px 8px rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.15)`;
                            }}
                            onMouseLeave={(e) => {
                                e.currentTarget.style.boxShadow = 'none';
                            }}
                        >
                            Transfer
                        </Button>
                        <Button
                            onClick={handleCancel}
                            className="flex h-[1.875rem] w-[100px] rounded border text-[12px] font-[400] [font-family:'Gilroy-Medium-Medium',Helvetica]"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                border: '1px solid #D9D9D90F',
                                color: themeSettings?.primaryColor,
                                background: `radial-gradient(50% 50% at 50% 50%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.17) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.08) 100%)`,
                            }}
                            onMouseEnter={(e) => {
                                e.currentTarget.style.background = `radial-gradient(50% 50% at 50% 50%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.25) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.12) 100%)`;
                            }}
                            onMouseLeave={(e) => {
                                e.currentTarget.style.background = `radial-gradient(50% 50% at 50% 50%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.17) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.08) 100%)`;
                            }}
                        >
                            Cancel
                        </Button>
                    </div>
                </DialogContent>
            </Dialog>

            {/* Edit Name Modal */}
            <Dialog open={isEditNameOpen} onOpenChange={setIsEditNameOpen}>
                <DialogContent
                    aria-describedby={undefined}
                    className="w-[340px] p-0 gap-0 rounded-[5px]"
                    style={{
                        backdropFilter: 'blur(4px)',
                        background: `
                                    linear-gradient(0deg, rgba(37, 33, 48, 0.6), rgba(37, 33, 48, 0.6)),
                                    linear-gradient(0deg, rgba(45, 43, 54, 0.2), rgba(45, 43, 54, 0.2)),
                                    linear-gradient(0deg, rgba(0, 0, 0, 0.8), rgba(0, 0, 0, 0.8))`,

                        border: '0.6px solid #DDDDDD1A'
                    }}
                >
                    <div className="flex items-center justify-between px-6 pt-6 pb-2">
                        <div className="text-[#F2F2F2] text-[17px] font-[300]" style={{
                            fontFamily: 'Gilroy-SemiBold',
                            textShadow: '0px 4px 8px rgba(0, 0, 0, 0.15)'
                        }}
                        
                        >
                            {locale.garage.editName}
                        </div>
                        <button
                            onClick={closeEditName}
                            className="text-[#DDDDDD66] hover:text-[#DDDDDD] outline-none focus:outline-none transition-colors"
                        >
                            <X className="w-5 h-5" />
                        </button>
                    </div>

                    <div className="flex flex-col gap-5 px-6">
                        <div className="text-[#F84935] text-[0.813rem] font-[400]" style={{
                            fontFamily: 'Gilroy-Regular'
                        }}>
                            {locale.garage.enterNewName}
                        </div>
                    </div>

                    <div className="flex flex-col gap-4 pt-1">
                        <div className="px-6">
                            <Input
                                value={editedName}
                                onChange={(e) => setEditedName(e.target.value)}
                                placeholder={locale.garage.vehicleName}
                                className="h-[30px] w-[290px] px-4 border-[0.5px] border-[#FFFFFF1B] bg-transparent rounded-[3px] text-white text-[13px] font-[400] focus:outline-none focus:ring-0 focus:ring-offset-0 focus-visible:ring-0 focus-visible:ring-offset-0"
                                style={{
                                    fontFamily: 'Gilroy-Regular',
                                    background: 'transparent'
                                }}
                            />
                        </div>

                        <div className="flex flex-row-reverse gap-3 px-6 mb-5 pt-2">
                            <Button
                                onClick={handleEditName}
                                disabled={!editedName}
                                className="h-[30px] w-[105px] rounded border text-[13px] font-[600] disabled:opacity-50 disabled:cursor-not-allowed"
                                style={{
                                    fontFamily: 'Gilroy-SemiBold',
                                    background: `linear-gradient(152.92deg, ${themeSettings?.primaryColor} 16.92%, ${themeSettings?.secondaryColor} 163.82%)`,
                                    border: `1px solid ${themeSettings?.primaryColor}`,
                                    color: '#1C1C1C',
                                }}
                            >
                                {locale.garage.editName}
                            </Button>
                            <Button
                                onClick={closeEditName}
                                className="h-[30px] w-[100px] rounded border text-[13px] font-[400]"
                                style={{
                                    fontFamily: 'Gilroy-SemiBold',
                                    background: `radial-gradient(50% 50% at 50% 50%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.17) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.08) 100%)`,
                                    border: '1px solid rgba(217, 217, 217, 0.06)',
                                    color: themeSettings?.primaryColor
                                }}
                            >
                                {locale.common.cancel}
                            </Button>
                        </div>
                    </div>
                </DialogContent>
            </Dialog>

            {/* Return Vehicle Confirmation Modal */}
            <Dialog open={isReturnConfirmOpen} onOpenChange={setIsReturnConfirmOpen}>
                <DialogContent
                    aria-describedby={undefined}
                    className="w-[340px] p-0 gap-0 rounded-[5px]"
                    style={{
                        backdropFilter: 'blur(4px)',
                        background: `
                                    linear-gradient(0deg, rgba(37, 33, 48, 0.6), rgba(37, 33, 48, 0.6)),
                                    linear-gradient(0deg, rgba(45, 43, 54, 0.2), rgba(45, 43, 54, 0.2)),
                                    linear-gradient(0deg, rgba(0, 0, 0, 0.8), rgba(0, 0, 0, 0.8))`,

                        border: '0.6px solid #DDDDDD1A'
                    }}
                >
                    <DialogHeader className="px-6 pt-6 pb-2">
                        <div className="flex items-center justify-between">
                            <DialogTitle className="text-[#F2F2F2] text-[17px] font-[300]" style={{
                                fontFamily: 'Gilroy-SemiBold',
                                textShadow: '0px 4px 8px rgba(0, 0, 0, 0.15)'
                            }}>
                                {locale.garage.returnVehicleTitle}
                            </DialogTitle>
                            <button
                                onClick={() => setIsReturnConfirmOpen(false)}
                                className="text-[#DDDDDD66] hover:text-[#DDDDDD] outline-none focus:outline-none transition-colors"
                            >
                                <X className="w-5 h-5" />
                            </button>
                        </div>
                    </DialogHeader>

                    <div className="flex flex-col gap-4 px-6 py-4">
                        <div className="text-[#DDDDDDB2] text-[0.875rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                            {locale.garage.returnVehicleDesc}
                        </div>

                        <div className="flex items-center justify-between p-3 rounded-[4px] border border-[#FFFFFF1A]" style={{
                            background: 'radial-gradient(79.03% 79.03% at 50% 20.97%, rgba(222, 49, 52, 0.1) 0%, rgba(222, 49, 52, 0.03) 100%)'
                        }}>
                            <span className="text-[#DDDDDDB2] text-[0.875rem]" style={{ fontFamily: 'Gilroy-Medium' }}>
                                {locale.garage.returnFee}:
                            </span>
                            <span className="text-[#DE3134] text-[1rem] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold' }}>
                                ${fees.returnVehicle.toLocaleString()}
                            </span>
                        </div>
                    </div>

                    <DialogFooter className="flex flex-row-reverse gap-3 px-6 pb-6">
                        <Button
                            onClick={executeReturn}
                            className="h-[30px] w-[105px] rounded border text-[13px] font-[600]"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: 'linear-gradient(152.92deg, #DE3134 16.92%, #8C0A0A 163.82%)',
                                border: '1px solid #DE3134',
                                color: '#FFFFFF',
                            }}
                        >
                            {locale.common.confirm}
                        </Button>
                        <Button
                            onClick={() => setIsReturnConfirmOpen(false)}
                            className="h-[30px] w-[100px] rounded border text-[13px] font-[400]"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: 'radial-gradient(50% 50% at 50% 50%, rgba(222, 49, 52, 0.17) 0%, rgba(222, 49, 52, 0.08) 100%)',
                                border: '1px solid rgba(217, 217, 217, 0.06)',
                                color: '#DE3134'
                            }}
                        >
                            {locale.common.cancel}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            {/* Transfer Vehicle Confirmation Modal */}
            <Dialog open={isTransferConfirmOpen} onOpenChange={setIsTransferConfirmOpen}>
                <DialogContent
                    aria-describedby={undefined}
                    className="w-[340px] p-0 gap-0 rounded-[5px]"
                    style={{
                        backdropFilter: 'blur(4px)',
                        background: `
                                    linear-gradient(0deg, rgba(37, 33, 48, 0.6), rgba(37, 33, 48, 0.6)),
                                    linear-gradient(0deg, rgba(45, 43, 54, 0.2), rgba(45, 43, 54, 0.2)),
                                    linear-gradient(0deg, rgba(0, 0, 0, 0.8), rgba(0, 0, 0, 0.8))`,

                        border: '0.6px solid #DDDDDD1A'
                    }}
                >
                    <DialogHeader className="px-6 pt-6 pb-2">
                        <div className="flex items-center justify-between">
                            <DialogTitle className="text-[#F2F2F2] text-[17px] font-[300]" style={{
                                fontFamily: 'Gilroy-SemiBold',
                                textShadow: '0px 4px 8px rgba(0, 0, 0, 0.15)'
                            }}>
                                {locale.garage.transferTitle}
                            </DialogTitle>
                            <button
                                onClick={() => setIsTransferConfirmOpen(false)}
                                className="text-[#DDDDDD66] hover:text-[#DDDDDD] outline-none focus:outline-none transition-colors"
                            >
                                <X className="w-5 h-5" />
                            </button>
                        </div>
                    </DialogHeader>

                    <div className="flex flex-col gap-4 px-6 py-4">
                        <div className="text-[#DDDDDDB2] text-[0.875rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                            {locale.garage.returnVehicleDesc}
                        </div>

                        <div className="flex items-center justify-between p-3 rounded-[4px] border border-[#FFFFFF1A]" style={{
                            background: `radial-gradient(79.03% 79.03% at 50% 20.97%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.1) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.03) 100%)`
                        }}>
                            <span className="text-[#DDDDDDB2] text-[0.875rem]" style={{ fontFamily: 'Gilroy-Medium' }}>
                                {locale.garage.transferFee}:
                            </span>
                            <span className="text-[1rem] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold', color: themeSettings?.primaryColor }}>
                                ${fees.transferVehicle.toLocaleString()}
                            </span>
                        </div>
                    </div>

                    <DialogFooter className="flex flex-row-reverse gap-3 px-6 pb-6">
                        <Button
                            onClick={executeTransfer}
                            className="h-[30px] w-[105px] rounded border text-[13px] font-[600]"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: `linear-gradient(152.92deg, ${themeSettings?.primaryColor} 16.92%, ${themeSettings?.secondaryColor} 163.82%)`,
                                border: `1px solid ${themeSettings?.primaryColor}`,
                                color: '#1C1C1C',
                            }}
                        >
                            {locale.common.confirm}
                        </Button>
                        <Button
                            onClick={() => setIsTransferConfirmOpen(false)}
                            className="h-[30px] w-[100px] rounded border text-[13px] font-[400]"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: `radial-gradient(50% 50% at 50% 50%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.17) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.08) 100%)`,
                                border: '1px solid rgba(217, 217, 217, 0.06)',
                                color: themeSettings?.primaryColor
                            }}
                        >
                            {locale.common.cancel}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            {/* Player Transfer Confirmation Modal */}
            <Dialog open={isPlayerTransferConfirmOpen} onOpenChange={setIsPlayerTransferConfirmOpen}>
                <DialogContent
                    aria-describedby={undefined}
                    className="w-[340px] p-0 gap-0 rounded-[5px]"
                    style={{
                        backdropFilter: 'blur(4px)',
                        background: `
                                    linear-gradient(0deg, rgba(37, 33, 48, 0.6), rgba(37, 33, 48, 0.6)),
                                    linear-gradient(0deg, rgba(45, 43, 54, 0.2), rgba(45, 43, 54, 0.2)),
                                    linear-gradient(0deg, rgba(0, 0, 0, 0.8), rgba(0, 0, 0, 0.8))`,

                        border: '0.6px solid #DDDDDD1A'
                    }}
                >
                    <DialogHeader className="px-6 pt-6 pb-2">
                        <div className="flex items-center justify-between">
                            <DialogTitle className="text-[#F2F2F2] text-[17px] font-[300]" style={{
                                fontFamily: 'Gilroy-SemiBold',
                                textShadow: '0px 4px 8px rgba(0, 0, 0, 0.15)'
                            }}>
                                {locale.garage.transferVehicle}
                            </DialogTitle>
                            <button
                                onClick={() => setIsPlayerTransferConfirmOpen(false)}
                                className="text-[#DDDDDD66] hover:text-[#DDDDDD] outline-none focus:outline-none transition-colors"
                            >
                                <X className="w-5 h-5" />
                            </button>
                        </div>
                    </DialogHeader>

                    <div className="flex flex-col gap-4 px-6 py-4">
                        <div className="flex items-center gap-2 text-[#F84935]">
                            <AlertTriangleIcon className="w-5 h-5" />
                            <span className="text-[0.875rem] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold' }}>
                                {locale.garage.feeWarning}
                            </span>
                        </div>

                        <div className="text-[#DDDDDDB2] text-[0.875rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                            {locale.garage.transferWarning} <span className="text-white font-semibold">{selectedVehicle?.nickName || selectedVehicle?.vehicleName}</span> ({selectedVehicle?.plate}) {locale.garage.transferTo} <span className="text-[#BEEE11] font-semibold">{players.find(p => p.id.toString() === selectedPlayer)?.name}</span>.
                        </div>

                        <div className="text-[#DDDDDDB2] text-[0.813rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                            {locale.garage.returnVehicleDesc}
                        </div>

                        {fees.transferToPlayer > 0 && (
                            <div className="flex items-center justify-between p-3 rounded-[4px] border border-[#FFFFFF1A]" style={{
                                background: `radial-gradient(79.03% 79.03% at 50% 20.97%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.1) 0%, rgba(${hexToRgb(themeSettings?.primaryColor)}, 0.03) 100%)`
                            }}>
                                <span className="text-[#DDDDDDB2] text-[0.875rem]" style={{ fontFamily: 'Gilroy-Medium' }}>
                                    {locale.garage.transferFee}:
                                </span>
                                <span className="text-[1rem] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold', color: themeSettings?.primaryColor }}>
                                    ${fees.transferToPlayer.toLocaleString()}
                                </span>
                            </div>
                        )}
                    </div>

                    <DialogFooter className="flex flex-row-reverse gap-3 px-6 pb-6">
                        <Button
                            onClick={executePlayerTransfer}
                            className="h-[30px] w-[105px] rounded border text-[13px] font-[600]"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: 'linear-gradient(152.92deg, #F84935 16.92%, #B33326 163.82%)',
                                border: '1px solid #F84935',
                                color: '#FFFFFF',
                            }}
                        >
                            {locale.common.confirm}
                        </Button>
                        <Button
                            onClick={() => setIsPlayerTransferConfirmOpen(false)}
                            className="h-[30px] w-[100px] rounded border text-[13px] font-[400]"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: 'radial-gradient(50% 50% at 50% 50%, rgba(190, 238, 17, 0.17) 0%, rgba(190, 238, 17, 0.08) 100%)',
                                border: '1px solid rgba(217, 217, 217, 0.06)',
                                color: '#BEEE11'
                            }}
                        >
                            {locale.common.cancel}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            <Dialog open={isInsuranceOpen} onOpenChange={setIsInsuranceOpen}>
                <DialogContent
                    aria-describedby={undefined}
                    className="w-[400px] p-0 gap-0 rounded-[5px]"
                    style={{
                        backdropFilter: 'blur(4px)',
                        background: `
                                    linear-gradient(0deg, rgba(37, 33, 48, 0.6), rgba(37, 33, 48, 0.6)),
                                    linear-gradient(0deg, rgba(45, 43, 54, 0.2), rgba(45, 43, 54, 0.2)),
                                    linear-gradient(0deg, rgba(0, 0, 0, 0.8), rgba(0, 0, 0, 0.8))`,
                        border: '0.6px solid #DDDDDD1A'
                    }}
                >
                    <DialogHeader className="px-6 pt-6 pb-2">
                        <div className="flex items-center justify-between">
                            <DialogTitle className="text-[#F2F2F2] text-[17px] font-[300] flex items-center gap-2" style={{
                                fontFamily: 'Gilroy-SemiBold',
                                textShadow: '0px 4px 8px rgba(0, 0, 0, 0.15)'
                            }}>
                                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                    <path d="M12 22C12 22 20 18 20 12V5L12 2L4 5V12C4 18 12 22 12 22Z" stroke="#3b82f6" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                </svg>
                                {locale.insurance.purchaseInsurance}
                            </DialogTitle>
                            <button
                                onClick={() => { setIsInsuranceOpen(false); setSelectedInsuranceTier(''); }}
                                className="text-[#DDDDDD66] hover:text-[#DDDDDD] outline-none focus:outline-none transition-colors"
                            >
                                <X className="w-5 h-5" />
                            </button>
                        </div>
                    </DialogHeader>

                    <div className="flex flex-col gap-4 px-6 py-4">
                        <div className="text-[#DDDDDDB2] text-[0.875rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                            {locale.insurance.selectTier}: <span className="text-white font-semibold">{selectedVehicle?.nickName || selectedVehicle?.vehicleName}</span>
                        </div>

                        <div className="flex flex-col gap-2">
                            {insuranceTiers.map((tier) => (
                                <div
                                    key={tier.name}
                                    onClick={() => setSelectedInsuranceTier(tier.name)}
                                    className={`p-3 rounded-[4px] border cursor-pointer transition-all duration-200 ${
                                        selectedInsuranceTier === tier.name
                                            ? 'border-opacity-100'
                                            : 'border-opacity-30 hover:border-opacity-60'
                                    }`}
                                    style={{
                                        backgroundColor: selectedInsuranceTier === tier.name ? `${tier.color}15` : 'transparent',
                                        borderColor: tier.color
                                    }}
                                >
                                    <div className="flex items-center justify-between mb-1">
                                        <div className="flex items-center gap-2">
                                            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                                <path d="M12 22C12 22 20 18 20 12V5L12 2L4 5V12C4 18 12 22 12 22Z" stroke={tier.color} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                {selectedInsuranceTier === tier.name && (
                                                    <path d="M9 12L11 14L15 10" stroke={tier.color} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                                )}
                                            </svg>
                                            <span className="text-[0.875rem] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold', color: tier.color }}>
                                                {tier.label}
                                            </span>
                                        </div>
                                        <span className="text-[0.875rem] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold', color: themeSettings?.primaryColor }}>
                                            ${tier.price.toLocaleString()}
                                        </span>
                                    </div>
                                    <div className="text-[#DDDDDDB2] text-[0.75rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                                        {tier.impoundCoverage}% {locale.insurance.impoundDiscount}
                                    </div>
                                </div>
                            ))}
                        </div>

                        <div className="text-[#DDDDDD80] text-[0.75rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                            {locale.insurance.clickForDetails}
                        </div>
                    </div>

                    <DialogFooter className="flex flex-row-reverse gap-3 px-6 pb-6">
                        <Button
                            onClick={handlePurchaseInsurance}
                            disabled={!selectedInsuranceTier || isInsuranceLoading}
                            className="h-[30px] w-[120px] rounded border text-[13px] font-[600] disabled:opacity-50 disabled:cursor-not-allowed"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: selectedInsuranceTier ? 'linear-gradient(152.92deg, #3b82f6 16.92%, #1d4ed8 163.82%)' : '#4a4a4a',
                                border: selectedInsuranceTier ? '1px solid #3b82f6' : '1px solid #5a5a5a',
                                color: '#FFFFFF',
                            }}
                        >
                            {isInsuranceLoading ? locale.insurance.processing : locale.insurance.purchase}
                        </Button>
                        <Button
                            onClick={() => { setIsInsuranceOpen(false); setSelectedInsuranceTier(''); }}
                            className="h-[30px] w-[100px] rounded border text-[13px] font-[400]"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: 'radial-gradient(50% 50% at 50% 50%, rgba(59, 130, 246, 0.17) 0%, rgba(59, 130, 246, 0.08) 100%)',
                                border: '1px solid rgba(217, 217, 217, 0.06)',
                                color: '#3b82f6'
                            }}
                        >
                            {locale.common.cancel}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>

            <Dialog open={isInsuranceDetailsOpen} onOpenChange={setIsInsuranceDetailsOpen}>
                <DialogContent
                    aria-describedby={undefined}
                    className="w-[360px] p-0 gap-0 rounded-[5px]"
                    style={{
                        backdropFilter: 'blur(4px)',
                        background: `
                                    linear-gradient(0deg, rgba(37, 33, 48, 0.6), rgba(37, 33, 48, 0.6)),
                                    linear-gradient(0deg, rgba(45, 43, 54, 0.2), rgba(45, 43, 54, 0.2)),
                                    linear-gradient(0deg, rgba(0, 0, 0, 0.8), rgba(0, 0, 0, 0.8))`,
                        border: '0.6px solid #DDDDDD1A'
                    }}
                >
                    <DialogHeader className="px-6 pt-6 pb-2">
                        <div className="flex items-center justify-between">
                            <DialogTitle className="text-[#F2F2F2] text-[17px] font-[300] flex items-center gap-2" style={{
                                fontFamily: 'Gilroy-SemiBold',
                                textShadow: '0px 4px 8px rgba(0, 0, 0, 0.15)'
                            }}>
                                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" xmlns="http://www.w3.org/2000/svg">
                                    <path d="M12 22C12 22 20 18 20 12V5L12 2L4 5V12C4 18 12 22 12 22Z" stroke={selectedVehicle?.insurance?.color || '#3b82f6'} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                    <path d="M9 12L11 14L15 10" stroke={selectedVehicle?.insurance?.color || '#3b82f6'} strokeWidth="2" strokeLinecap="round" strokeLinejoin="round"/>
                                </svg>
                                {locale.insurance.insuranceDetails}
                            </DialogTitle>
                            <button
                                onClick={() => setIsInsuranceDetailsOpen(false)}
                                className="text-[#DDDDDD66] hover:text-[#DDDDDD] outline-none focus:outline-none transition-colors"
                            >
                                <X className="w-5 h-5" />
                            </button>
                        </div>
                    </DialogHeader>

                    {selectedVehicle?.insurance && (
                        <div className="flex flex-col gap-4 px-6 py-4">
                            <div
                                className="w-full p-4 rounded-[4px] border"
                                style={{
                                    backgroundColor: `${selectedVehicle.insurance.color}15`,
                                    borderColor: `${selectedVehicle.insurance.color}40`
                                }}
                            >
                                <div className="flex items-center justify-between mb-3">
                                    <span className="text-[1rem] font-semibold" style={{ fontFamily: 'Gilroy-SemiBold', color: selectedVehicle.insurance.color }}>
                                        {selectedVehicle.insurance.label} {locale.insurance.title}
                                    </span>
                                    <span className="text-[0.875rem] px-2 py-1 rounded" style={{
                                        fontFamily: 'Gilroy-Medium',
                                        color: selectedVehicle.insurance.color,
                                        backgroundColor: `${selectedVehicle.insurance.color}20`
                                    }}>
                                        {selectedVehicle.insurance.coverage}% {locale.insurance.coverage}
                                    </span>
                                </div>

                                <div className="flex flex-col gap-2">
                                    <div className="flex items-center justify-between">
                                        <span className="text-[#DDDDDDB2] text-[0.813rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                                            {locale.parking.vehicle}
                                        </span>
                                        <span className="text-[#DDDDDD] text-[0.813rem]" style={{ fontFamily: 'Gilroy-Medium' }}>
                                            {selectedVehicle.nickName || selectedVehicle.vehicleName}
                                        </span>
                                    </div>
                                    <div className="flex items-center justify-between">
                                        <span className="text-[#DDDDDDB2] text-[0.813rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                                            {locale.garage.plate}
                                        </span>
                                        <span className="text-[#DDDDDD] text-[0.813rem]" style={{ fontFamily: 'Gilroy-Medium' }}>
                                            {selectedVehicle.plate}
                                        </span>
                                    </div>
                                    <div className="flex items-center justify-between">
                                        <span className="text-[#DDDDDDB2] text-[0.813rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                                            {locale.insurance.expires}
                                        </span>
                                        <span className="text-[#DDDDDD] text-[0.813rem]" style={{ fontFamily: 'Gilroy-Medium' }}>
                                            {selectedVehicle.insurance.expires}
                                        </span>
                                    </div>
                                </div>
                            </div>

                            <div className="text-[#DDDDDD80] text-[0.75rem]" style={{ fontFamily: 'Gilroy-Regular' }}>
                                {selectedVehicle.insurance.coverage}% {locale.insurance.impoundDiscount}
                            </div>
                        </div>
                    )}

                    <DialogFooter className="flex flex-row-reverse gap-3 px-6 pb-6">
                        <Button
                            onClick={() => {
                                handleCancelInsurance();
                                setIsInsuranceDetailsOpen(false);
                            }}
                            className="h-[30px] w-[140px] rounded border text-[13px] font-[600]"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: 'linear-gradient(152.92deg, #DE3134 16.92%, #8C0A0A 163.82%)',
                                border: '1px solid #DE3134',
                                color: '#FFFFFF',
                            }}
                        >
                            {locale.common.cancel} {locale.insurance.title}
                        </Button>
                        <Button
                            onClick={() => setIsInsuranceDetailsOpen(false)}
                            className="h-[30px] w-[80px] rounded border text-[13px] font-[400]"
                            style={{
                                fontFamily: 'Gilroy-SemiBold',
                                background: 'radial-gradient(50% 50% at 50% 50%, rgba(190, 238, 17, 0.17) 0%, rgba(190, 238, 17, 0.08) 100%)',
                                border: '1px solid rgba(217, 217, 217, 0.06)',
                                color: '#BEEE11'
                            }}
                        >
                            {locale.common.close}
                        </Button>
                    </DialogFooter>
                </DialogContent>
            </Dialog>
        </>
    )
}

export default GarageMain