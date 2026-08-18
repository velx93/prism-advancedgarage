import { createContext, useContext } from 'react';
import type { ReactNode } from 'react';

// Type definitions for locale structure
export interface LocaleCommon {
    cancel: string;
    confirm: string;
    close: string;
    save: string;
    delete: string;
    search: string;
    loading: string;
    noResults: string;
    unknown: string;
    yes: string;
    no: string;
    free: string;
    available: string;
    unavailable: string;
    occupied: string;
    reserved: string;
    expired: string;
    all: string;
    filter: string;
    spots: string;
}

export interface LocaleGarage {
    title: string;
    searchPlaceholder: string;
    noVehicles: string;
    vehicleStatus: string;
    body: string;
    engine: string;
    fuel: string;
    garage: string;
    model: string;
    lastUsed: string;
    type: string;
    plate: string;
    car: string;
    air: string;
    boat: string;
    impound: string;
    depot: string;
    jobVehicle: string;
    gangVehicle: string;
    jobGarage: string;
    gangGarage: string;
    unknownGarage: string;
    job: string;
    gang: string;
    goInside: string;
    drive: string;
    driveOut: string;
    transferVehicle: string;
    editName: string;
    returnToGarage: string;
    findOnMap: string;
    stored: string;
    out: string;
    parked: string;
    impounded: string;
    availableNow: string;
    editVehicleName: string;
    vehicleName: string;
    enterNewName: string;
    transferTitle: string;
    selectPlayer: string;
    noPlayersAvailable: string;
    refreshPlayerList: string;
    transferWarning: string;
    transferTo: string;
    transferFee: string;
    returnVehicleTitle: string;
    returnVehicleDesc: string;
    returnFee: string;
    feeWarning: string;
    noVehicleSelected: string;
    selectVehicleHint: string;
    noVehiclesMatch: string;
    garageEmpty: string;
    selectTransferType: string;
    bringVehicle: string;
    mainGarage: string;
    transferFirstToDrive: string;
    vehicleAlreadyOutside: string;
    selectGarage: string;
    notAvailable: string;
}

export interface LocaleImpound {
    title: string;
    vehiclePlate: string;
    impoundLocation: string;
    selectLocation: string;
    reason: string;
    reasonPlaceholder: string;
    retrievableByOwner: string;
    impoundTime: string;
    cost: string;
    impoundVehicle: string;
    availableImmediately: string;
    oneDay: string;
    twoDays: string;
    threeDays: string;
    fourDays: string;
    fiveDays: string;
    sixDays: string;
    sevenDays: string;
    customDate: string;
    pickDate: string;
    impoundLocationLabel: string;
    retrievable: string;
    releaseTime: string;
    impoundCost: string;
    impoundReason: string;
    impoundedBy: string;
    payAndRetrieve: string;
    retrieveVehicle: string;
    retrieving: string;
}

export interface LocaleParking {
    title: string;
    public: string;
    reserved: string;
    vip: string;
    yourVehicle: string;
    yourSpot: string;
    rented: string;
    protection: string;
    enabled: string;
    parkedVehicle: string;
    expiresIn: string;
    coordinates: string;
    noSpotsFound: string;
    parkVehicle: string;
    retrieveVehicle: string;
    rentThisSpot: string;
    purchaseVipSpot: string;
    sellTransferSpot: string;
    parkTitle: string;
    vehicle: string;
    spot: string;
    parkingDuration: string;
    protectionMessage: string;
    parking: string;
    park: string;
    oneHour: string;
    oneDay: string;
    oneWeek: string;
    oneMonth: string;
    retrieveTitle: string;
    parkingExpired: string;
    overstayMessage: string;
    overstayFine: string;
    payFineAndRetrieve: string;
    rentTitle: string;
    spotReservedForYou: string;
    rentalDuration: string;
    renting: string;
    rent: string;
    vipTitle: string;
    spotYoursPermanently: string;
    oneTimePurchase: string;
    vipNeverExpire: string;
    purchasing: string;
    purchase: string;
    transferSpotTitle: string;
    transferSpotDesc: string;
    salePrice: string;
    selectPlayerToTransfer: string;
    searchPlayers: string;
    noPlayersNearby: string;
    transferSpot: string;
    sellFor: string;
    transferFree: string;
    selectSpot: string;
    perHour: string;
    perWeek: string;
}

export interface LocaleShell {
    pressToExit: string;
    pressToDrive: string;
    pressKey: string;
}

export interface LocaleInsurance {
    title: string;
    coverage: string;
    expires: string;
    clickForDetails: string;
    noInsurance: string;
    getInsurance: string;
    purchaseInsurance: string;
    selectTier: string;
    processing: string;
    purchase: string;
    insuranceDetails: string;
    currentPlan: string;
    impoundDiscount: string;
    expirationDate: string;
    renewInsurance: string;
}

export interface LocaleFilters {
    all: string;
    favorites: string;
    stored: string;
    out: string;
    parked: string;
    impounded: string;
}

export interface LocaleTime {
    never: string;
    now: string;
    expired: string;
    hours: string;
    days: string;
    weeks: string;
    months: string;
}

export interface LocaleHotwire {
    title: string;
    lockInZone: string;
    success: string;
    failed: string;
}

export interface LocaleLockpick {
    title: string;
    movePin: string;
    setPin: string;
    success: string;
    failed: string;
}

export interface Locale {
    common: LocaleCommon;
    garage: LocaleGarage;
    impound: LocaleImpound;
    parking: LocaleParking;
    shell: LocaleShell;
    insurance: LocaleInsurance;
    filters: LocaleFilters;
    time: LocaleTime;
    hotwire: LocaleHotwire;
    lockpick: LocaleLockpick;
}

// Default English locale (fallback)
export const defaultLocale: Locale = {
    common: {
        cancel: 'Cancel',
        confirm: 'Confirm',
        close: 'Close',
        save: 'Save',
        delete: 'Delete',
        search: 'Search',
        loading: 'Loading...',
        noResults: 'No results found',
        unknown: 'Unknown',
        yes: 'Yes',
        no: 'No',
        free: 'Free',
        available: 'Available',
        unavailable: 'Unavailable',
        occupied: 'Occupied',
        reserved: 'Reserved',
        expired: 'Expired',
        all: 'All',
        filter: 'Filter',
        spots: 'spots',
    },
    garage: {
        title: 'Garage',
        searchPlaceholder: 'Search vehicle...',
        noVehicles: 'No vehicles found',
        vehicleStatus: 'Vehicle Status',
        body: 'Body',
        engine: 'Engine',
        fuel: 'Fuel',
        garage: 'Garage',
        model: 'Model',
        lastUsed: 'Last Used',
        type: 'Type',
        plate: 'Plate',
        car: 'Car',
        air: 'Air',
        boat: 'Boat',
        impound: 'Impound',
        depot: 'Depot',
        jobVehicle: 'Job Vehicle',
        gangVehicle: 'Gang Vehicle',
        jobGarage: 'Job Garage',
        gangGarage: 'Gang Garage',
        unknownGarage: 'Unknown Garage',
        job: 'JOB',
        gang: 'GANG',
        goInside: 'Go Inside',
        drive: 'Drive',
        driveOut: 'Drive Out',
        transferVehicle: 'Transfer Vehicle',
        editName: 'Edit Name',
        returnToGarage: 'Return to Garage',
        findOnMap: 'Find on Map',
        stored: 'Stored',
        out: 'Out',
        parked: 'Parked',
        impounded: 'Impounded',
        availableNow: 'Available Now',
        editVehicleName: 'Edit Vehicle Name',
        vehicleName: 'Vehicle Name',
        enterNewName: 'Enter new name for your vehicle',
        transferTitle: 'Transfer Vehicle',
        selectPlayer: 'Select Player',
        noPlayersAvailable: 'No players available',
        refreshPlayerList: 'Refresh Player List',
        transferWarning: 'You are about to transfer ownership of',
        transferTo: 'to',
        transferFee: 'Transfer Fee',
        returnVehicleTitle: 'Return Vehicle to Garage',
        returnVehicleDesc: 'Return this vehicle to the garage?',
        returnFee: 'Return Fee',
        feeWarning: 'A fee will be charged for this action',
        noVehicleSelected: 'No Vehicle Selected',
        selectVehicleHint: 'Select a vehicle from the list to view details and manage it',
        noVehiclesMatch: 'No vehicles match your search',
        garageEmpty: 'Your garage is empty',
        selectTransferType: 'Select a transfer type',
        bringVehicle: 'Bring a vehicle to park here',
        mainGarage: 'Main Garage',
        transferFirstToDrive: 'Transfer first to drive',
        vehicleAlreadyOutside: 'Vehicle is already outside',
        selectGarage: 'Select Garage',
        notAvailable: 'N/A',
    },
    impound: {
        title: 'Impound Vehicle',
        vehiclePlate: 'Vehicle Plate',
        impoundLocation: 'Impound Location',
        selectLocation: 'Select impound location',
        reason: 'Reason (Optional)',
        reasonPlaceholder: 'Write your reason here...',
        retrievableByOwner: 'Retrievable by owner',
        impoundTime: 'Impound Time',
        cost: 'Cost',
        impoundVehicle: 'Impound Vehicle',
        availableImmediately: 'Available Immediately',
        oneDay: '1 day',
        twoDays: '2 days',
        threeDays: '3 days',
        fourDays: '4 days',
        fiveDays: '5 days',
        sixDays: '6 days',
        sevenDays: '7 days',
        customDate: 'Custom Date',
        pickDate: 'Pick a date',
        impoundLocationLabel: 'Impound Location',
        retrievable: 'Retrievable',
        releaseTime: 'Release Time',
        impoundCost: 'Impound Cost',
        impoundReason: 'Reason',
        impoundedBy: 'Impounded By',
        payAndRetrieve: 'Pay & Retrieve',
        retrieveVehicle: 'Retrieve Vehicle',
        retrieving: 'Retrieving...',
    },
    parking: {
        title: 'Parking',
        public: 'Public',
        reserved: 'Reserved',
        vip: 'VIP',
        yourVehicle: 'Your Vehicle',
        yourSpot: 'Your Spot',
        rented: 'Rented',
        protection: 'Protection',
        enabled: 'Enabled',
        parkedVehicle: 'Parked Vehicle',
        expiresIn: 'Expires In',
        coordinates: 'Coordinates',
        noSpotsFound: 'No spots found',
        parkVehicle: 'Park Vehicle',
        retrieveVehicle: 'Retrieve Vehicle',
        rentThisSpot: 'Rent This Spot',
        purchaseVipSpot: 'Purchase VIP Spot',
        sellTransferSpot: 'Sell / Transfer Spot',
        parkTitle: 'Park Vehicle',
        vehicle: 'Vehicle',
        spot: 'Spot',
        parkingDuration: 'Parking Duration',
        protectionMessage: 'Your vehicle will be protected from damage and theft while parked.',
        parking: 'Parking...',
        park: 'Park',
        oneHour: '1 Hour',
        oneDay: '1 Day',
        oneWeek: '1 Week',
        oneMonth: '1 Month',
        retrieveTitle: 'Retrieve Vehicle',
        parkingExpired: 'Parking Expired',
        overstayMessage: 'Your parking has expired. You must pay an overstay fine to retrieve your vehicle.',
        overstayFine: 'Overstay Fine',
        payFineAndRetrieve: 'Pay Fine & Retrieve',
        rentTitle: 'Rent Reserved Spot',
        spotReservedForYou: 'This spot will be reserved exclusively for you.',
        rentalDuration: 'Rental Duration',
        renting: 'Renting...',
        rent: 'Rent',
        vipTitle: 'Purchase VIP Spot',
        spotYoursPermanently: 'This spot will be yours permanently.',
        oneTimePurchase: 'One-time Purchase',
        vipNeverExpire: 'VIP spots never expire - this spot will be yours forever!',
        purchasing: 'Purchasing...',
        purchase: 'Purchase',
        transferSpotTitle: 'Transfer/Sell VIP Spot',
        transferSpotDesc: 'Transfer or sell this VIP spot to another player.',
        salePrice: 'Sale Price (0 for free)',
        selectPlayerToTransfer: 'Select player to transfer to',
        searchPlayers: 'Search players...',
        noPlayersNearby: 'No players nearby',
        transferSpot: 'Transfer Spot',
        sellFor: 'Sell for',
        transferFree: 'Transfer Free',
        selectSpot: 'Select a parking spot',
        perHour: '/hr',
        perWeek: '/wk',
    },
    shell: {
        pressToExit: '[E] - Exit Garage',
        pressToDrive: 'Press to drive',
        pressKey: '[E]',
    },
    insurance: {
        title: 'Insurance',
        coverage: 'Coverage',
        expires: 'Expires',
        clickForDetails: 'Click for details',
        noInsurance: 'No active insurance. Get coverage for impound fee discounts.',
        getInsurance: 'Get Insurance',
        purchaseInsurance: 'Purchase Insurance',
        selectTier: 'Select Insurance Tier',
        processing: 'Processing...',
        purchase: 'Purchase',
        insuranceDetails: 'Insurance Details',
        currentPlan: 'Current Plan',
        impoundDiscount: 'Impound Fee Discount',
        expirationDate: 'Expiration Date',
        renewInsurance: 'Renew Insurance',
    },
    filters: {
        all: 'All',
        favorites: 'Favorites',
        stored: 'Stored',
        out: 'Out',
        parked: 'Parked',
        impounded: 'Impounded',
    },
    time: {
        never: 'Never',
        now: 'Now',
        expired: 'Expired',
        hours: 'hours',
        days: 'days',
        weeks: 'weeks',
        months: 'months',
    },
    hotwire: {
        title: 'Hotwire',
        lockInZone: 'to lock in zone',
        success: 'Success',
        failed: 'Failed',
    },
    lockpick: {
        title: 'Lockpick',
        movePin: 'Move',
        setPin: 'Lock',
        success: 'Unlocked!',
        failed: 'Lock Jammed!',
    },
};

// Deep merge function to merge locale objects
const deepMerge = (target: any, source: any): any => {
    const result = { ...target };
    for (const key in source) {
        if (source[key] && typeof source[key] === 'object' && !Array.isArray(source[key])) {
            result[key] = deepMerge(target[key] || {}, source[key]);
        } else if (source[key] !== undefined) {
            result[key] = source[key];
        }
    }
    return result;
};

// Create context with default locale
const LocaleContext = createContext<Locale>(defaultLocale);

// Provider component
interface LocaleProviderProps {
    children: ReactNode;
    locale?: Partial<Locale>;
}

export const LocaleProvider = ({ children, locale }: LocaleProviderProps) => {
    // Merge provided locale with defaults (fallback for missing keys)
    const mergedLocale = locale ? deepMerge(defaultLocale, locale) : defaultLocale;

    return (
        <LocaleContext.Provider value={mergedLocale}>
            {children}
        </LocaleContext.Provider>
    );
};

// Hook to use locale
export const useLocale = () => {
    const context = useContext(LocaleContext);
    if (!context) {
        throw new Error('useLocale must be used within a LocaleProvider');
    }
    return context;
};

// Export context for edge cases
export { LocaleContext };
