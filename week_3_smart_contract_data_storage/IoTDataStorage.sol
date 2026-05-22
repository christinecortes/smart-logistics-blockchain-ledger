// SPDX-License-Identifier: MIT
pragma solidity 0.8.19;

// On-chain storage for Metro Manila smart logistics vehicle tracking.
//
// Float scaling convention (applied in Python before calling storeRecord):
//   speed_kmh   → multiply × 10, store as uint16   e.g. 84.6  → 846
//   cargo_temp_c → multiply × 100, store as int16   e.g. 5.14 → 514 (int supports negatives)
//   latitude    → multiply × 1e6, store as uint32   e.g. 14.567639  → 14567639
//   longitude   → multiply × 1e6, store as uint32   e.g. 120.945657 → 120945657
//
// Vehicle index map:
//   Tracked vehicles: TRK001–TRK020 across Route_A, Route_B, Route_C
//   Status values: "In Transit" | "Delayed" | "At Hub" | "Out for Delivery" | "Picked Up"

contract IoTDataStorage {

    struct VehicleRecord {
        // All numerics packed into ONE 32-byte storage slot (16 bytes used)
        uint32 latitude;      // degrees × 1e6   e.g. 14567639
        uint32 longitude;     // degrees × 1e6   e.g. 120945657
        uint32 timestamp;     // Unix epoch (block.timestamp)
        uint16 speed_kmh;     // km/h × 10       e.g. 846
        int16  cargo_temp_c;  // °C × 100        e.g. 514 (negative-safe)
        // 3 short strings — each ≤ 31 bytes so each fits in exactly one slot
        string vehicle_id;    // e.g. "TRK018"       (6 chars)
        string route;         // e.g. "Route_A"       (7 chars)
        string status;        // e.g. "Out for Delivery" (16 chars max)
    }

    uint256 public constant MAX_ENTRIES = 100;
    VehicleRecord[] public dataRecords;
    address public owner;

    // On-chain route registry
    string[3] public routes = [
        "Route_A",
        "Route_B",
        "Route_C"
    ];

    event DataStored(
        uint256 indexed index,
        string  vehicle_id,
        string  status,
        int16   cargo_temp_c,
        uint32  timestamp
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
    function storeRecord(
        string memory _vehicle_id,
        string memory _route,
        string memory _status,
        uint32 _latitude,
        uint32 _longitude,
        uint16 _speed_kmh,
        int16  _cargo_temp_c
    ) public onlyOwner {
        require(dataRecords.length < MAX_ENTRIES, "Storage limit reached (100)");

        dataRecords.push(VehicleRecord({
            timestamp:    uint32(block.timestamp),
            latitude:     _latitude,
            longitude:    _longitude,
            speed_kmh:    _speed_kmh,
            cargo_temp_c: _cargo_temp_c,
            vehicle_id:   _vehicle_id,
            route:        _route,
            status:       _status
        }));

        emit DataStored(
            dataRecords.length - 1,
            _vehicle_id,
            _status,
            _cargo_temp_c,
            uint32(block.timestamp)
        );
    }

    function getTotalRecords() public view returns (uint256) {
        return dataRecords.length;
    }

    // Returns all fields for a single record.
    // Divide scaled values by their factor off-chain to recover original floats.
    function getRecord(uint256 index) public view returns (
        uint32 timestamp,
        string memory vehicle_id,
        string memory route,
        string memory status,
        uint32 latitude,
        uint32 longitude,
        uint16 speed_kmh,
        int16  cargo_temp_c
    ) {
        require(index < dataRecords.length, "Index out of bounds");
        VehicleRecord storage r = dataRecords[index];
        return (
            r.timestamp,
            r.vehicle_id,
            r.route,
            r.status,
            r.latitude,
            r.longitude,
            r.speed_kmh,
            r.cargo_temp_c
        );
    }

    // Convenience: get a route label by index (0=Route_A, 1=Route_B, 2=Route_C)
    function getRoute(uint8 _routeIndex) public view returns (string memory) {
        require(_routeIndex < 3, "Invalid route index");
        return routes[_routeIndex];
    }
}
