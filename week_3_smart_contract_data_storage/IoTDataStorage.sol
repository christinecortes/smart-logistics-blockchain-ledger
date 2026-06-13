// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

// On-chain storage for Metro Manila smart logistics vehicle tracking.
//
// Float scaling convention (applied in Python before calling storeRecord):
//   speed_kmh          → multiply × 10,  store as uint16  e.g. 84.6   → 846
//   cargo_temp_c       → multiply × 100, store as int16   e.g. 5.14   → 514 (int supports negatives)
//   fuel_level_pct     → multiply × 10,  store as uint16  e.g. 99.3   → 993
//   cargo_humidity_pct → multiply × 10,  store as uint16  e.g. 35.1   → 351
//   latitude           → multiply × 1e6, store as uint32  e.g. 14.567639  → 14567639
//   longitude          → multiply × 1e6, store as uint32  e.g. 120.945657 → 120945657
//
// Vehicle index map:
//   Tracked vehicles: TRK001–TRK020 across Route_A, Route_B, Route_C
//   Status values: "In Transit" | "Delayed" | "At Hub" | "Out for Delivery" | "Picked Up"

contract IoTDataStorage {

    struct VehicleRecord {
        // Numerics packed to minimize storage slots
        uint32 event_timestamp;     // Unix epoch of the actual sensor reading
        uint32 latitude;            // degrees × 1e6   e.g. 14567639
        uint32 longitude;           // degrees × 1e6   e.g. 120945657
        uint16 speed_kmh;           // km/h × 10       e.g. 846
        uint16 fuel_level_pct;      // % × 10          e.g. 993
        uint16 cargo_humidity_pct;  // % × 10          e.g. 351
        int16  cargo_temp_c;        // °C × 100        e.g. 514 (negative-safe)
        // Strings — each ≤ 31 bytes so each fits in exactly one slot
        string vehicle_id;          // e.g. "TRK018"
        string route;               // e.g. "Route_A"
        string status;              // e.g. "Out for Delivery"
    }

    uint256 public constant MAX_ENTRIES = 100;
    VehicleRecord[] public dataRecords;
    address public owner;

    event DataStored(
        uint256 indexed index,
        string  vehicle_id,
        string  status,
        int16   cargo_temp_c,
        uint32  event_timestamp
    );

    modifier onlyOwner() {
        require(msg.sender == owner, "Not authorized");
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    // Store one vehicle record on-chain.
    // All float values must be pre-scaled in Python before calling (see convention above).
    // event_timestamp must be passed explicitly as a Unix epoch integer —
    // it represents when the sensor reading occurred, not when the transaction was mined.
    function storeRecord(
        uint32 _event_timestamp,
        string memory _vehicle_id,
        string memory _route,
        string memory _status,
        uint32 _latitude,
        uint32 _longitude,
        uint16 _speed_kmh,
        int16  _cargo_temp_c,
        uint16 _fuel_level_pct,
        uint16 _cargo_humidity_pct
    ) public onlyOwner {
        require(dataRecords.length < MAX_ENTRIES, "Storage limit reached (100)");

        dataRecords.push(VehicleRecord({
            event_timestamp:    _event_timestamp,
            latitude:           _latitude,
            longitude:          _longitude,
            speed_kmh:          _speed_kmh,
            fuel_level_pct:     _fuel_level_pct,
            cargo_humidity_pct: _cargo_humidity_pct,
            cargo_temp_c:       _cargo_temp_c,
            vehicle_id:         _vehicle_id,
            route:              _route,
            status:             _status
        }));

        emit DataStored(
            dataRecords.length - 1,
            _vehicle_id,
            _status,
            _cargo_temp_c,
            _event_timestamp
        );
    }

    function getTotalRecords() public view returns (uint256) {
        return dataRecords.length;
    }

    // Returns all fields for a single record.
    // Divide scaled values by their factor off-chain to recover original floats.
    function getRecord(uint256 index) public view returns (
        uint32 event_timestamp,
        string memory vehicle_id,
        string memory route,
        string memory status,
        uint32 latitude,
        uint32 longitude,
        uint16 speed_kmh,
        int16  cargo_temp_c,
        uint16 fuel_level_pct,
        uint16 cargo_humidity_pct
    ) {
        require(index < dataRecords.length, "Index out of bounds");
        VehicleRecord storage r = dataRecords[index];
        return (
            r.event_timestamp,
            r.vehicle_id,
            r.route,
            r.status,
            r.latitude,
            r.longitude,
            r.speed_kmh,
            r.cargo_temp_c,
            r.fuel_level_pct,
            r.cargo_humidity_pct
        );
    }
}