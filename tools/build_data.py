#!/usr/bin/env python3
"""Build Data.lua for Bracket.

The client has a level for each sub-area (AreaTable.ExplorationLevel), and the
Group Finder has a level range for each dungeon, raid, and zone
(GroupFinderActivity). This script reads them and writes, as Lua:

- the level of each sub-area, by its area ID;
- for each zone: the level range of its sub-areas, and the sub-areas whose
  level is far from that range. A zone with no sub-area levels, such as Mount
  Hyjal, gets its Group Finder range;
- each dungeon and raid: its level range, and its zone or its position on the
  continent.

The Group Finder range of a zone is wide (Tirisfal Glades is 1-14), so it is
only the fallback.

Usage:
    python3 tools/build_data.py [--build 1.60.1.71139] [--cache tools/.cache]

Input comes from wago.tools (client tables as CSV) and is kept in the cache
directory. Only the standard library is necessary. Run it again after a game
patch, then run the tests.
"""
import argparse, csv, os, sys, time, urllib.request
from collections import defaultdict

TABLES = ['UiMap', 'UiMapAssignment', 'AreaTable', 'WorldMapOverlay', 'GroupFinderActivity', 'Map']
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

GAP = 5         # a sub-area this many levels from its neighbour can be an outlier
MAX_SHARE = 4   # at most 1 in this many sub-areas of a zone, at each end, are outliers

ZONE, CONTINENT = '3', '2'          # UiMap.Type
INSTANCES, ZONES = ('2', '114'), '116'  # GroupFinderActivity.GroupFinderCategoryID: dungeons and raids, zones

# The sub-area that holds the entrance of an instance, where the tables give
# no entrance and the sub-area does not have the name of the instance.
ENTRANCE_AREA = {
    'Alcaz Prison': 'Alcaz Island',
}


def fetch(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 100:
        return True
    for attempt in range(4):
        try:
            request = urllib.request.Request(url, headers={'User-Agent': 'bracket-build'})
            body = urllib.request.urlopen(request, timeout=60).read()
            with open(path, 'wb') as f:
                f.write(body)
            return True
        except OSError:
            time.sleep(2 + 3 * attempt)
    return False


def split(entries):
    """Splits the (level, name) list of a zone into its range and its outliers.

    An outlier group is at one end of the sorted list, is at least GAP levels
    from the next sub-area, and is the smallest such group that is not more
    than 1 in MAX_SHARE of the list. Returns (min, max, outliers).
    """
    entries = sorted(entries)
    levels = [level for level, _ in entries]
    low, high = 0, len(entries)
    for k in range(1, len(entries) // MAX_SHARE + 1):
        if levels[k] - levels[k - 1] >= GAP:
            low = k
            break
    for k in range(1, len(entries) // MAX_SHARE + 1):
        if levels[-k] - levels[-k - 1] >= GAP:
            high = len(entries) - k
            break
    return levels[low], levels[high - 1], entries[:low] + entries[high:]


def lua_string(text):
    return '"' + text.replace('\\', '\\\\').replace('"', '\\"') + '"'


def build(tables):
    ui_maps = {row['ID']: row for row in tables['UiMap']}
    areas = {row['ID']: row for row in tables['AreaTable']}
    children = defaultdict(list)
    for row in tables['AreaTable']:
        children[row['ParentAreaID']].append(row)

    # A sub-area with map art is a place a player can go. The table has others.
    on_map = {value for row in tables['WorldMapOverlay']
              for key, value in row.items() if key.startswith('AreaID') and value != '0'}

    zone_maps = defaultdict(list)   # zone area ID -> UiMap IDs
    continents = {}                 # world map ID -> (UiMap ID, assignment row)
    for row in tables['UiMapAssignment']:
        ui_map = ui_maps[row['UiMapID']]
        if ui_map['Type'] == ZONE and row['AreaID'] != '0':
            zone_maps[row['AreaID']].append(int(row['UiMapID']))
        elif ui_map['Type'] == CONTINENT and ui_map['ParentUiMapID'] != '0':
            continents[row['MapID']] = (int(row['UiMapID']), row)

    zones, area_levels = {}, {}     # area_levels: zone name -> {area ID: level}
    for area_id, map_ids in zone_maps.items():
        placed = [row for row in children[area_id]
                  if int(row['ExplorationLevel']) > 0 and row['ID'] in on_map]
        entries = [(int(row['ExplorationLevel']), row['AreaName_lang']) for row in placed]
        if entries:
            area_levels[areas[area_id]['AreaName_lang']] = {
                int(row['ID']): int(row['ExplorationLevel']) for row in placed}
            for map_id in map_ids:
                zones[map_id] = split(entries)

    # A zone with no sub-area levels gets its Group Finder range.
    zone_names = {areas[area_id]['AreaName_lang']: map_ids for area_id, map_ids in zone_maps.items()}
    for row in tables['GroupFinderActivity']:
        if row['GroupFinderCategoryID'] == ZONES:
            for map_id in zone_names.get(row['FullName_lang'], []):
                zones.setdefault(map_id, (int(row['MinLevel']), int(row['MaxLevelSuggestion']), []))

    # Dungeons and raids: the Group Finder has the levels, the map the place.
    # A map with more than one activity, such as the wings of Scarlet
    # Monastery, gets one range for all of them.
    instances = {row['ID']: row for row in tables['Map']}
    levels = {}
    for row in tables['GroupFinderActivity']:
        if row['GroupFinderCategoryID'] in INSTANCES:
            name = instances[row['MapID']]['MapName_lang']
            low, high = int(row['MinLevel']), int(row['MaxLevelSuggestion'])
            known = levels.get(name, (low, high, None))
            levels[name] = (min(low, known[0]), max(high, known[1]), instances[row['MapID']])

    # A sub-area with the name of a dungeon is its entrance. The dungeon has
    # the correct level, so the sub-area is not an outlier of its own.
    for map_id, (low, high, outliers) in zones.items():
        zones[map_id] = (low, high, [entry for entry in outliers if entry[1] not in levels])

    dungeons, unplaced = [], []
    for name, (low, high, instance) in levels.items():
        entrance = ENTRANCE_AREA.get(name, name)
        in_zone = [min(zone_maps[row['ParentAreaID']]) for row in tables['AreaTable']
                   if row['AreaName_lang'] == entrance and row['ParentAreaID'] in zone_maps]
        if in_zone:
            dungeons.append((low, high, name, f'zone = {in_zone[0]}'))
        elif instance['CorpseMapID'] in continents and float(instance['Corpse_0']) != 0:
            # The corpse position is the entrance, in world coordinates: x is
            # north, y is west. A map position is 0 to 1 from the top left.
            map_id, rect = continents[instance['CorpseMapID']]
            x0, y0, x1, y1 = (float(rect[key]) for key in ('Region_0', 'Region_1', 'Region_3', 'Region_4'))
            x = (y1 - float(instance['Corpse_1'])) / (y1 - y0)
            y = (x1 - float(instance['Corpse_0'])) / (x1 - x0)
            dungeons.append((low, high, name, f'map = {map_id}, x = {x:.4f}, y = {y:.4f}'))
        else:
            unplaced.append(f'{name} ({low}-{high})')
    return zones, area_levels, sorted(dungeons), sorted(unplaced)


def write(zones, area_levels, dungeons, ui_maps, build_id, path):
    out = ['-- Generated by tools/build_data.py. Do not edit.',
           f'-- Client build {build_id}.',
           '--',
           '-- zones: UiMap ID -> { min, max, outliers }. An outlier is a sub-area',
           '-- { name, min, max } with a level far from the range.',
           '-- areas: AreaTable ID of a sub-area -> its level.',
           '-- dungeons: { name, min, max } with `zone` (a UiMap ID), or with `map`,',
           '-- `x`, and `y`: a position on a continent map, for the game to find the',
           '-- zone. Raids are in this list too.',
           '',
           'local _, ns = ...',
           '',
           'ns.Data = {',
           '  zones = {']
    for map_id in sorted(zones):
        low, high, outliers = zones[map_id]
        extra = ''.join(f' {{ {lua_string(name)}, {level}, {level} }},' for level, name in outliers)
        out.append(f'    [{map_id}] = {{ min = {low}, max = {high},{extra} }}, -- {ui_maps[str(map_id)]["Name_lang"]}')
    out += ['  },', '  areas = {']
    for zone in sorted(area_levels):
        levels = ' '.join(f'[{area_id}] = {level},' for area_id, level in sorted(area_levels[zone].items()))
        out.append(f'    {levels} -- {zone}')
    out += ['  },', '  dungeons = {']
    for low, high, name, place in dungeons:
        out.append(f'    {{ {lua_string(name)}, {low}, {high}, {place} }},')
    out += ['  },', '}', '']
    with open(path, 'w', newline='\n') as f:
        f.write('\n'.join(out))


def main():
    parser = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    parser.add_argument('--build', default='1.60.1.71139', help='client build on wago.tools')
    parser.add_argument('--cache', default=os.path.join(ROOT, 'tools', '.cache'))
    args = parser.parse_args()

    os.makedirs(args.cache, exist_ok=True)
    tables = {}
    for name in TABLES:
        path = os.path.join(args.cache, f'{name}.csv')
        if not fetch(f'https://wago.tools/db2/{name}/csv?build={args.build}', path):
            sys.exit(f'Cannot download the table {name} for build {args.build}.')
        with open(path, newline='') as f:
            tables[name] = list(csv.DictReader(f))

    zones, area_levels, dungeons, unplaced = build(tables)
    write(zones, area_levels, dungeons, {row['ID']: row for row in tables['UiMap']}, args.build, os.path.join(ROOT, 'Data.lua'))
    print(f'Data.lua: {len(zones)} zones, {sum(map(len, area_levels.values()))} sub-areas, {len(dungeons)} dungeons and raids.')
    if unplaced:
        print('No entrance in the client tables, left out: ' + ', '.join(unplaced))


if __name__ == '__main__':
    main()
