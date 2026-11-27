-- Blood of Heroes (Forever): terrain the route can't cross (mountains)
-- [uiMapID] = { polygon, ... }; each polygon = { {x, y}, ... } in WoW Forever map coordinates (0-100),
-- optional offset = how far (map %) outside a corner the route's waypoint sits (default 0.9).
-- The route walks around them, through the corners of the polygons.
local _, ns = ...

ns.BARRIERS = {
  [1423] = { -- Eastern Plaguelands
    -- mountains south of Plaguewood, wrapped around the crypt valley (34, 41): the valley is only
    -- open to the south-west (29.5, 51). Traced from an in-game map, calibrated on the spawn icons.
    {
      offset = 0.3, -- (narrow valley entrance)
      { 31.78, 55.00 }, { 31.50, 54.70 }, { 30.75, 54.82 }, { 29.83, 53.61 }, { 29.79, 52.78 },
      { 30.26, 51.07 }, { 32.25, 48.09 }, { 36.69, 43.84 }, { 37.50, 42.75 }, { 37.89, 41.33 },
      { 37.89, 40.04 }, { 37.36, 38.77 }, { 35.16, 38.53 }, { 33.31, 39.83 }, { 30.97, 44.52 },
      { 30.42, 46.17 }, { 29.71, 49.71 }, { 29.06, 50.87 }, { 27.10, 51.63 }, { 22.18, 51.40 },
      { 15.92, 49.51 }, { 11.95, 47.86 }, { 9.12, 45.61 }, { 7.05, 42.69 }, { 6.03, 40.21 },
      { 5.79, 36.73 }, { 6.03, 34.13 }, { 6.42, 32.72 }, { 7.44, 30.65 }, { 9.23, 28.38 },
      { 11.40, 26.84 }, { 12.62, 26.73 }, { 14.27, 27.14 }, { 14.70, 28.02 }, { 16.24, 29.80 },
      { 19.07, 32.27 }, { 20.17, 32.75 }, { 22.65, 33.34 }, { 25.92, 33.63 }, { 37.36, 32.98 },
      { 39.57, 33.93 }, { 41.59, 36.55 }, { 42.46, 38.56 }, { 43.17, 41.10 }, { 43.17, 43.81 },
      { 41.99, 48.12 }, { 40.43, 50.45 }, { 37.44, 52.99 }, { 33.11, 54.82 }, { 32.05, 54.70 },
    },
  },
}
