"""pydcs types for community mods that pydcs does not know.

Only what tools/make_mission.py needs: the DCS type name, size (parking), fuel
and the default radio. Every server and player needs the mod installed:
    A-4E-C  - Community A-4E Skyhawk  (https://github.com/Community-A-4E/community-a4e-c)
    UH-60L  - UH-60L Black Hawk by Kinkkujuustovoileipa
            (https://github.com/Kinkkujuustovoileipa/uh-60l)
"""
from dcs import task
from dcs.helicopters import HelicopterType
from dcs.planes import PlaneType


class A_4E_C(PlaneType):
    id = "A-4E-C"
    flyable = True
    height = 4.57
    width = 8.38
    length = 12.22
    fuel_max = 2467
    max_speed = 1083.6
    chaff = 30
    flare = 30
    charge_total = 60
    chaff_charge_size = 1
    flare_charge_size = 1
    radio_frequency = 251
    pylons = set()
    tasks = [task.CAS, task.CAP, task.GroundAttack]
    task_default = task.CAS
    name = "A-4E-C"


class UH_60L(HelicopterType):
    id = "UH-60L"
    flyable = True
    height = 5.13
    width = 16.36
    length = 19.76
    fuel_max = 1362
    max_speed = 296
    radio_frequency = 251
    pylons = set()
    tasks = [task.Transport]
    task_default = task.Transport
    name = "UH-60L"


MOD_TYPES = [A_4E_C, UH_60L]


# v0.78: official DCS modules newer than pydcs (not mods: always in the mission).
# v0.79: the F-104G does not show in DCS's dynamic spawn list (early access - the module has no dynamic spawn yet), so
# it gets fixed client slots. Values as the DCS Mission Editor writes them for an F-104G (team's test mission, 9 Dec):
# fuel 2709 kg, no chaff/flares, two radios (UHF presets 225-285 MHz; 242/244), group frequency 127.5 MHz.
class F_104G(PlaneType):
    id = "F-104G"                # Aerges F-104G Starfighter, early access 9 Dec 2026
    flyable = True
    height = 4.09
    width = 6.68
    length = 16.66
    fuel_max = 2709
    max_speed = 2330
    chaff = 0
    flare = 0
    charge_total = 0
    chaff_charge_size = 0
    flare_charge_size = 0
    radio_frequency = 127.5
    livery_name = "default bare metal skin"
    panel_radio = {
        1: {"channels": {1: 225, 2: 226, 3: 227, 4: 229.5, 5: 230, 6: 232, 7: 235, 8: 237, 9: 240, 10: 245.5,
                         11: 247, 12: 250, 13: 251, 14: 255, 15: 257, 16: 261, 17: 262, 18: 263, 19: 267,
                         20: 270, 21: 272, 22: 275, 23: 276, 24: 280, 25: 281, 26: 283, 27: 285}},
        2: {"channels": {1: 242, 2: 244}},
    }
    pylons = set()
    tasks = [task.CAP, task.Intercept, task.GroundAttack]
    task_default = task.CAP
    name = "F-104G"


NEW_TYPES = [F_104G]
