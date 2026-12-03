{
  "assets": [
    "base",
    "base_keybindings",
    "events/toggle_sun",
    "scene/solarsystem/planets/earth/earth",
    "scene/solarsystem/planets/earth/satellites/satellites",
    "scene/solarsystem/planets/earth/noaa-sos/overlays/latlon_grid-white"
  ],
  "addons": {
    "recommended": [
      "addons/asteroids",
      "addons/dwarf_planets",
      "addons/interstellar_objects",
      "addons/minor_moons",
      "addons/desi"
    ]
  },
  "camera": {
    "altitude": 17000000.0,
    "anchor": "Earth",
    "latitude": 58.5877,
    "longitude": 16.1924,
    "type": "goToGeo"
  },
  "delta_times": [
    1.0,
    5.0,
    30.0,
    60.0,
    300.0,
    1800.0,
    3600.0,
    43200.0,
    86400.0,
    604800.0,
    1209600.0,
    2592000.0,
    5184000.0,
    7776000.0,
    15552000.0,
    31536000.0,
    63072000.0,
    157680000.0,
    315360000.0,
    630720000.0
  ],
  "mark_nodes": [
    "Earth",
    "Mars",
    "Moon",
    "Sun",
    "Venus",
    "ISS"
  ],
  "meta": {
    "author": "OpenSpace Team",
    "description": "The dome profile with the on-screen overlays off (dashboard, log, version, camera) for clean dome, Syphon and recorded pictures, north up at start (OpenSpace for macOS, unofficial port.)",
    "license": "MIT License",
    "name": "Dome show",
    "url": "https://www.openspaceproject.com",
    "version": "1.0"
  },
  "properties": [
    {
      "name": "{earth_satellites~space_stations}.Renderable.Enabled",
      "type": "setPropertyValue",
      "value": "false"
    },
    {
      "name": "Scene.Earth.Renderable.Layers.Overlays.noaa-sos-overlays-latlon_grid-white.Enabled",
      "type": "setPropertyValueSingle",
      "value": "false"
    },
    {
      "name": "Scene.Moon.Renderable.Layers.ColorLayers.WAC_NewYork.Enabled",
      "type": "setPropertyValueSingle",
      "value": "false"
    },
    {
      "name": "Scene.Moon.Renderable.Layers.HeightLayers.LolaDem_NewYork.Enabled",
      "type": "setPropertyValueSingle",
      "value": "false"
    },
    {
      "name": "Scene.Mars.Renderable.Layers.ColorLayers.MOC_WA_Color_NewYork.Enabled",
      "type": "setPropertyValueSingle",
      "value": "false"
    },
    {
      "name": "RenderEngine.ShowLog",
      "type": "setPropertyValueSingle",
      "value": "false"
    },
    {
      "name": "RenderEngine.ShowVersion",
      "type": "setPropertyValueSingle",
      "value": "false"
    },
    {
      "name": "RenderEngine.ShowCamera",
      "type": "setPropertyValueSingle",
      "value": "false"
    },
    {
      "name": "{planetTrail_solarSystem}.Renderable.Appearance.LineWidth",
      "type": "setPropertyValue",
      "value": "8"
    },
    {
      "name": "Scene.Constellations.Renderable.LineWidth",
      "type": "setPropertyValueSingle",
      "value": "5"
    },
    {
      "name": "Scene.ConstellationBounds.Renderable.LineWidth",
      "type": "setPropertyValueSingle",
      "value": "2"
    },
    {
      "name": "Dashboard.IsEnabled",
      "type": "setPropertyValueSingle",
      "value": "false"
    }
  ],
  "time": {
    "is_paused": false,
    "type": "relative",
    "value": "-1d"
  },
  "version": {
    "major": 1,
    "minor": 5
  },
  "additional_scripts": [
    "local ns = openspace.navigation.getNavigationState(); if ns.Anchor == 'Earth' then ns.Up = {0.0, 0.0, 1.0}; ns.Timestamp = nil; openspace.navigation.setNavigationState(ns) end"
  ]
}
