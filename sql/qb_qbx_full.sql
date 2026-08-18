-- =============================================
-- PRISM ADVANCED GARAGE - QB-CORE / QBX
-- Complete SQL Setup
-- =============================================
-- Run this file ONCE on your database
-- Table: player_vehicles
-- =============================================


-- =============================================
-- STEP 1: ADD REQUIRED COLUMNS
-- =============================================

-- Nickname column for vehicle renaming
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `nickname` VARCHAR(50) DEFAULT NULL;

-- Favorite column
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `fav` TINYINT(1) DEFAULT 0;

-- Stored status column (1 = in garage, 0 = out)
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `stored` TINYINT(1) DEFAULT 1;

-- Garage type column (car, air, boat)
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `garage_type` VARCHAR(20) DEFAULT 'car';

-- Garage name column (which garage the vehicle is stored in)
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `garage_name` VARCHAR(50) DEFAULT NULL;

-- Last used timestamp
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `last_used` DATE DEFAULT NULL;

-- Fuel level (quick access without JSON parsing)
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `fuel` FLOAT DEFAULT 100;

-- Engine health (quick access without JSON parsing)
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `engine` FLOAT DEFAULT 1000;

-- Body health (quick access without JSON parsing)
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `body` FLOAT DEFAULT 1000;

-- Vehicle deformation data
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `deformation` LONGTEXT DEFAULT NULL;


-- =============================================
-- STEP 2: IMPOUND SYSTEM COLUMNS
-- =============================================

-- Impound location key (matches Config.Impound.Locations key)
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `impound_location` VARCHAR(50) DEFAULT NULL;

-- Reason for impound
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `impound_reason` VARCHAR(255) DEFAULT NULL;

-- Whether the vehicle can be retrieved (1 = yes, 0 = no)
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `impound_retrievable` TINYINT(1) DEFAULT 1;

-- Unix timestamp (milliseconds) when vehicle can be retrieved
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `impound_release_time` BIGINT DEFAULT 0;

-- Cost to retrieve from impound
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `impound_cost` INT DEFAULT 0;

-- Who impounded the vehicle (citizenid)
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `impounded_by` VARCHAR(100) DEFAULT NULL;

-- When the vehicle was impounded
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `impounded_at` DATETIME DEFAULT NULL;


-- =============================================
-- STEP 3: OPTIMIZE COLUMN TYPES FOR INDEXING
-- =============================================

ALTER TABLE `player_vehicles` MODIFY `citizenid` VARCHAR(50) NOT NULL;
ALTER TABLE `player_vehicles` MODIFY `plate` VARCHAR(15) NOT NULL;
ALTER TABLE `player_vehicles` MODIFY `garage_type` VARCHAR(20) DEFAULT 'car';


-- =============================================
-- STEP 4: CREATE INDEXES FOR PERFORMANCE
-- =============================================

-- Index for owner lookups (most common query)
CREATE INDEX IF NOT EXISTS idx_pv_citizenid
ON player_vehicles (citizenid);

-- Index for plate lookups
CREATE INDEX IF NOT EXISTS idx_pv_plate
ON player_vehicles (plate);

-- Composite index for owner + garage type (used when opening garage)
CREATE INDEX IF NOT EXISTS idx_pv_citizenid_garagetype
ON player_vehicles (citizenid, garage_type);

-- Composite index for owner + plate (used for vehicle operations)
CREATE INDEX IF NOT EXISTS idx_pv_citizenid_plate
ON player_vehicles (citizenid, plate);

-- Index for impound lookups
CREATE INDEX IF NOT EXISTS idx_pv_impound_location
ON player_vehicles (impound_location);

-- Composite index for impound + owner (used when viewing impounded vehicles)
CREATE INDEX IF NOT EXISTS idx_pv_impound_citizenid
ON player_vehicles (impound_location, citizenid);

-- Index for stored status (used for filtering)
CREATE INDEX IF NOT EXISTS idx_pv_stored
ON player_vehicles (stored);


-- =============================================
-- STEP 5: PARKING GARAGE TABLES
-- =============================================

-- Table for parked vehicles
CREATE TABLE IF NOT EXISTS `parking_vehicles` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `plate` VARCHAR(15) NOT NULL,
    `owner` VARCHAR(50) NOT NULL,
    `location_key` VARCHAR(50) NOT NULL,
    `spot_id` INT NOT NULL,
    `model` VARCHAR(50) DEFAULT NULL,
    `mods` LONGTEXT DEFAULT NULL,
    `parked_at` DATETIME DEFAULT CURRENT_TIMESTAMP,
    `expires_at` DATETIME DEFAULT NULL,
    UNIQUE KEY `uk_plate` (`plate`),
    INDEX `idx_pv_owner` (`owner`),
    INDEX `idx_pv_location` (`location_key`),
    INDEX `idx_pv_location_spot` (`location_key`, `spot_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Add columns if table already exists (for existing installations)
ALTER TABLE `parking_vehicles` ADD COLUMN IF NOT EXISTS `model` VARCHAR(50) DEFAULT NULL;
ALTER TABLE `parking_vehicles` ADD COLUMN IF NOT EXISTS `mods` LONGTEXT DEFAULT NULL;

-- Table for spot ownership (reserved and VIP)
CREATE TABLE IF NOT EXISTS `parking_spots` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `location_key` VARCHAR(50) NOT NULL,
    `spot_id` INT NOT NULL,
    `spot_type` ENUM('reserved', 'vip') NOT NULL,
    `owner` VARCHAR(50) NOT NULL,
    `purchased_at` DATETIME DEFAULT CURRENT_TIMESTAMP,
    `expires_at` DATETIME DEFAULT NULL,
    UNIQUE KEY `uk_location_spot` (`location_key`, `spot_id`),
    INDEX `idx_ps_owner` (`owner`),
    INDEX `idx_ps_expires` (`expires_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- =============================================
-- STEP 6: SHELL RECOVERY TABLE
-- =============================================

-- Table for recovering players stuck in garage shells after crash/restart
CREATE TABLE IF NOT EXISTS `garage_shell_recovery` (
    `identifier` VARCHAR(50) PRIMARY KEY,
    `x` FLOAT NOT NULL,
    `y` FLOAT NOT NULL,
    `z` FLOAT NOT NULL,
    `bucket` INT DEFAULT 0,
    `created_at` DATETIME DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;


-- =============================================
-- STEP 7: ANALYZE TABLES
-- =============================================
-- Helps MySQL optimize query execution plans

ANALYZE TABLE player_vehicles;
ANALYZE TABLE parking_vehicles;
ANALYZE TABLE parking_spots;
ANALYZE TABLE garage_shell_recovery;


-- =============================================
-- STEP 8: VEHICLE INSURANCE SYSTEM
-- =============================================

-- Insurance type on vehicle (NULL = no insurance, 'basic', 'standard', 'premium')
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `insurance_type` VARCHAR(20) DEFAULT NULL;

-- Insurance expiration date
ALTER TABLE `player_vehicles`
ADD COLUMN IF NOT EXISTS `insurance_expires` DATETIME DEFAULT NULL;

-- Table for tracking insurance claims (limit per week)
CREATE TABLE IF NOT EXISTS `vehicle_insurance_claims` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `plate` VARCHAR(15) NOT NULL,
    `owner` VARCHAR(50) NOT NULL,
    `insurance_type` VARCHAR(20) NOT NULL,
    `claim_type` ENUM('impound', 'repair', 'destroyed') NOT NULL,
    `amount_covered` INT DEFAULT 0,
    `claimed_at` DATETIME DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_vic_plate` (`plate`),
    INDEX `idx_vic_owner` (`owner`),
    INDEX `idx_vic_claimed_at` (`claimed_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- Index for insurance lookups
CREATE INDEX IF NOT EXISTS idx_pv_insurance
ON player_vehicles (insurance_type, insurance_expires);

ANALYZE TABLE vehicle_insurance_claims;


-- =============================================
-- VERIFICATION (Optional - Run manually)
-- =============================================
-- Check columns: DESCRIBE player_vehicles;
-- Check indexes: SHOW INDEX FROM player_vehicles;
-- Check parking tables: DESCRIBE parking_vehicles; DESCRIBE parking_spots;
