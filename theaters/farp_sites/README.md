# FARP sites

`farp_sites_<Map>.json` files from the server (`Saved Games\DCS\DCC\`), written by the in-DCS FARP survey
(v0.74). `tools/make_mission.py` builds each town's FARP pads at the spot given here when its `source` is
`mark` (a pilot's F10 marker "FARP <town>") or `survey` (a clear, flat spot DCS found); otherwise 1.5 km
east (BLUE) / west (RED) of the town as before. Copy the file in, rebuild the .miz files, commit.
