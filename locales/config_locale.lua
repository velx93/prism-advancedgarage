Locales = {}

Locales.Client = {
    OpenGarage = '[E] Open Garage',
    SaveVehicle = '[G] Save Vehicle',
}

Locales.target = {
    openGarage = 'Open Garage',
    saveVehicle = 'Save Vehicle',
}

Locales.notify = {
    garageTitle = 'Garage',
    vehicleSaved = 'Vehicle saved successfully!',
    notOwner = 'You are not the owner of this vehicle!',
    saveFailed = 'Failed to save vehicle!',
    pleaseWait = 'Please wait before saving again!',
    vehicleRenamed = 'Vehicle renamed successfully!',
    renameFailed = 'Failed to rename vehicle!',
    spawnFailed = 'Failed to spawn vehicle!',
    vehicleNotStored = 'Vehicle is not stored in garage!',
    noSpawnPoint = 'All spawn points are currently occupied!',
    vehicleSpawned = 'Vehicle spawned successfully!',
    cannotSaveJobVehicle = 'You cannot save job vehicles in this garage!',
    wrongVehicleType = 'This vehicle type cannot be stored in this garage!',
    wrongGarage = 'Vehicle is stored in a different garage!',
    vehicleTransferred = 'Vehicle transferred successfully!',
    transferFailed = 'Failed to transfer vehicle!',
    invalidGarage = 'Invalid garage!',
    notEnoughMoney = 'You do not have enough money!',
    vehicleReturned = 'Vehicle returned to garage successfully!',
    returnFailed = 'Failed to return vehicle!',
    vehicleFoundOnMap = 'Vehicle found! Waypoint set to location.',

    -- Impound
    notAuthorizedImpound = 'You are not authorized to impound vehicles!',
    vehicleImpounded = 'Vehicle has been impounded successfully!',
    noImpoundedVehicles = 'You have no impounded vehicles here.',
    vehicleRetrieved = 'Vehicle retrieved for $%s',
    retrieveFailed = 'Failed to retrieve vehicle!',
    impound_not_authorized = 'You are not authorized to do this!',
    impound_invalid_data = 'Invalid impound data!',
    impound_invalid_location = 'Invalid impound location!',
    impound_not_found = 'Impounded vehicle not found!',
    impound_not_retrievable = 'This vehicle cannot be retrieved by the owner!',
    impound_time_not_passed = 'The impound time has not passed yet!',
    impound_not_enough_money = 'You do not have enough money to retrieve this vehicle!',
    impound_spawn_failed = 'Failed to spawn vehicle!',
    noVehicleNearby = 'You must be near a vehicle to use this command!',
    unownedVehicleDeleted = 'Unowned vehicle has been removed.',
    deleteFailed = 'Failed to remove vehicle!',
    impoundingVehicle = 'Impounding vehicle...',
    impoundCancelled = 'Impound cancelled.',
    vehicleReturnedToGarage = 'Vehicle returned to owner\'s garage.',
}

Locales.impound = {
    openImpound = '[E] Open Impound',
    pressToOpenImpound = '[E] - Open Impound',
}

-- Garage Shell System
Locales.shell = {
    exitGarage = 'Exit Garage',
    pressToExit = '[E] - Exit Garage',
    driveVehicle = 'Drive',
    vehicleInfo = 'Vehicle Info',
    vehiclePrompt = '[E] - Drive %s | [G] - Info',
    enteredGarage = 'Welcome to your garage',
    exitedGarage = 'You left the garage',
    noVehiclesInGarage = 'No vehicles stored in this garage',
}

-- Parking Garage System
Locales.parking = {
    openParking = 'Open Parking',
    pressToOpenParking = '[E] - Open Parking',
    vehicleParked = 'Vehicle parked successfully!',
    vehicleRetrieved = 'Vehicle retrieved successfully!',
    parkFailed = 'Failed to park vehicle!',
    retrieveFailed = 'Failed to retrieve vehicle!',
    spotOccupied = 'This spot is already occupied!',
    spotReserved = 'This spot is reserved for another player!',
    spotRented = 'Spot rented successfully!',
    rentFailed = 'Failed to rent spot!',
    spotTaken = 'This spot is already rented!',
    vipPurchased = 'VIP spot purchased!',
    purchaseFailed = 'Failed to purchase spot!',
    spotAlreadyOwned = 'This spot is already owned!',
    vehicleAlreadyParked = 'This vehicle is already parked!',
    vehicleNotFound = 'Vehicle not found!',
    parkingExpired = 'Parking has expired!',
    vehicleProtected = 'This vehicle is protected!',
    cannotSteal = 'This vehicle cannot be stolen!',
}

-- UI Translations (sent to NUI)
Locales.ui = {

    common = {
        cancel = 'Cancel',
        confirm = 'Confirm',
        close = 'Close',
        save = 'Save',
        delete = 'Delete',
        search = 'Search',
        loading = 'Loading...',
        noResults = 'No results found',
        unknown = 'Unknown',
        yes = 'Yes',
        no = 'No',
        free = 'Free',
        available = 'Available',
        unavailable = 'Unavailable',
        occupied = 'Occupied',
        reserved = 'Reserved',
        expired = 'Expired',
        all = 'All',
        filter = 'Filter',
        spots = 'spots',
    },

    garage = {
        title = 'Garage',
        searchPlaceholder = 'Search vehicle...',
        noVehicles = 'No vehicles found',
        vehicleStatus = 'Vehicle Status',
        body = 'Body',
        engine = 'Engine',
        fuel = 'Fuel',
        garage = 'Garage',
        model = 'Model',
        lastUsed = 'Last Used',
        type = 'Type',
        plate = 'Plate',


        car = 'Car',
        air = 'Air',
        boat = 'Boat',
        impound = 'Impound',
        depot = 'Depot',

        jobVehicle = 'Job Vehicle',
        gangVehicle = 'Gang Vehicle',
        jobGarage = 'Job Garage',
        gangGarage = 'Gang Garage',
        houseGarage = 'House Garage',
        unknownGarage = 'Unknown Garage',
        job = 'JOB',
        gang = 'GANG',

        goInside = 'Go Inside',
        drive = 'Drive',
        driveOut = 'Drive Out',
        transferVehicle = 'Transfer Vehicle',
        editName = 'Edit Name',
        returnToGarage = 'Return to Garage',
        findOnMap = 'Find on Map',

        stored = 'Stored',
        out = 'Out',
        parked = 'Parked',
        impounded = 'Impounded',
        availableNow = 'Available Now',

        editVehicleName = 'Edit Vehicle Name',
        vehicleName = 'Vehicle Name',
        enterNewName = 'Enter new name for your vehicle',

        transferTitle = 'Transfer Vehicle',
        selectPlayer = 'Select Player',
        noPlayersAvailable = 'No players available',
        refreshPlayerList = 'Refresh Player List',
        transferWarning = 'You are about to transfer ownership of',
        transferTo = 'to',
        transferFee = 'Transfer Fee',


        returnVehicleTitle = 'Return Vehicle to Garage',
        returnVehicleDesc = 'Return this vehicle to the garage?',
        returnFee = 'Return Fee',


        feeWarning = 'A fee will be charged for this action',
        noVehicleSelected = 'No Vehicle Selected',
        selectVehicleHint = 'Select a vehicle from the list to view details and manage it',
        noVehiclesMatch = 'No vehicles match your search',
        garageEmpty = 'Your garage is empty',
        selectTransferType = 'Select a transfer type',
        bringVehicle = 'Bring a vehicle to park here',
        mainGarage = 'Main Garage',
        transferFirstToDrive = 'Transfer first to drive',
        vehicleAlreadyOutside = 'Vehicle is already outside',
        selectGarage = 'Select Garage',
        notAvailable = 'N/A',
    },


    impound = {
        title = 'Impound Vehicle',
        vehiclePlate = 'Vehicle Plate',
        impoundLocation = 'Impound Location',
        selectLocation = 'Select impound location',
        reason = 'Reason (Optional)',
        reasonPlaceholder = 'Write your reason here...',
        retrievableByOwner = 'Retrievable by owner',
        impoundTime = 'Impound Time',
        cost = 'Cost',
        impoundVehicle = 'Impound Vehicle',


        availableImmediately = 'Available Immediately',
        oneDay = '1 day',
        twoDays = '2 days',
        threeDays = '3 days',
        fourDays = '4 days',
        fiveDays = '5 days',
        sixDays = '6 days',
        sevenDays = '7 days',
        customDate = 'Custom Date',
        pickDate = 'Pick a date',


        impoundLocationLabel = 'Impound Location',
        retrievable = 'Retrievable',
        releaseTime = 'Release Time',
        impoundCost = 'Impound Cost',
        impoundReason = 'Reason',
        impoundedBy = 'Impounded By',
        payAndRetrieve = 'Pay & Retrieve',
        retrieveVehicle = 'Retrieve Vehicle',
        retrieving = 'Retrieving...',
    },

    parking = {
        title = 'Parking',
        public = 'Public',
        reserved = 'Reserved',
        vip = 'VIP',
        yourVehicle = 'Your Vehicle',
        yourSpot = 'Your Spot',
        rented = 'Rented',

        protection = 'Protection',
        enabled = 'Enabled',
        parkedVehicle = 'Parked Vehicle',
        expiresIn = 'Expires In',
        coordinates = 'Coordinates',
        noSpotsFound = 'No spots found',

        parkVehicle = 'Park Vehicle',
        retrieveVehicle = 'Retrieve Vehicle',
        rentThisSpot = 'Rent This Spot',
        purchaseVipSpot = 'Purchase VIP Spot',
        sellTransferSpot = 'Sell / Transfer Spot',

        parkTitle = 'Park Vehicle',
        vehicle = 'Vehicle',
        spot = 'Spot',
        parkingDuration = 'Parking Duration',
        protectionMessage = 'Your vehicle will be protected from damage and theft while parked.',
        parking = 'Parking...',
        park = 'Park',

        oneHour = '1 Hour',
        oneDay = '1 Day',
        oneWeek = '1 Week',
        oneMonth = '1 Month',

        retrieveTitle = 'Retrieve Vehicle',

        parkingExpired = 'Parking Expired',
        overstayMessage = 'Your parking has expired. You must pay an overstay fine to retrieve your vehicle.',
        overstayFine = 'Overstay Fine',
        payFineAndRetrieve = 'Pay Fine & Retrieve',

        rentTitle = 'Rent Reserved Spot',
        spotReservedForYou = 'This spot will be reserved exclusively for you.',
        rentalDuration = 'Rental Duration',
        renting = 'Renting...',
        rent = 'Rent',

        vipTitle = 'Purchase VIP Spot',
        spotYoursPermanently = 'This spot will be yours permanently.',
        oneTimePurchase = 'One-time Purchase',
        vipNeverExpire = 'VIP spots never expire - this spot will be yours forever!',
        purchasing = 'Purchasing...',
        purchase = 'Purchase',

        transferSpotTitle = 'Transfer/Sell VIP Spot',
        transferSpotDesc = 'Transfer or sell this VIP spot to another player.',
        salePrice = 'Sale Price (0 for free)',
        selectPlayerToTransfer = 'Select player to transfer to',
        searchPlayers = 'Search players...',
        noPlayersNearby = 'No players nearby',
        transferSpot = 'Transfer Spot',
        sellFor = 'Sell for',
        transferFree = 'Transfer Free',
        selectSpot = 'Select a parking spot',
        perHour = '/hr',
        perWeek = '/wk',
    },

    shell = {
        pressToExit = '[E] - Exit Garage',
        pressToDrive = 'Press to drive',
        pressKey = '[E]',
    },


    insurance = {
        title = 'Insurance',
        coverage = 'Coverage',
        expires = 'Expires',
        clickForDetails = 'Click for details',
        noInsurance = 'No active insurance. Get coverage for impound fee discounts.',
        getInsurance = 'Get Insurance',
        purchaseInsurance = 'Purchase Insurance',
        selectTier = 'Select Insurance Tier',
        processing = 'Processing...',
        purchase = 'Purchase',

        insuranceDetails = 'Insurance Details',
        currentPlan = 'Current Plan',
        impoundDiscount = 'Impound Fee Discount',
        expirationDate = 'Expiration Date',
        renewInsurance = 'Renew Insurance',
    },

    filters = {
        all = 'All',
        favorites = 'Favorites',
        stored = 'Stored',
        out = 'Out',
        parked = 'Parked',
        impounded = 'Impounded',
    },

    time = {
        never = 'Never',
        now = 'Now',
        expired = 'Expired',
        hours = 'hours',
        days = 'days',
        weeks = 'weeks',
        months = 'months',
    },

    hotwire = {
        title = 'Hotwire',
        lockInZone = 'to lock in zone',
        success = 'Success',
        failed = 'Failed',
    },

    lockpick = {
        title = 'Lockpick',
        movePin = 'Move',
        setPin = 'Lock',
        success = 'Unlocked!',
        failed = 'Lock Jammed!',
    },
}