import json
from pathlib import Path

BASELINE = json.loads(Path(__file__).with_name('first_review.json').read_text())
CLOSED = {'In_Soldier_Monument', 'In_Star_Memorial', 'In_Old_Soviet_Apartment_Building', 'In_Merchant_Neo_4'}
def budget(name, category):
    if name.startswith(('GasStation_', 'Depot_', 'Vokzal_', 'Center_Mall', 'In_Old_Mint', 'Factory_Workshop', 'Night_hangar','In_Soviet_Electrical_Substation_Old')):
        return 120000
    if category == 'transport':
        return 60000 if any(x in name for x in ('Zarya','Tatran','Lira','Lug','Kosulya','Bus','Tram')) else 40000
    if category == 'street' and not any(x in name.lower() for x in ('road_', 'bridge','environment','gate','bus_stop','busstop')):
        return 5000
    return 80000
