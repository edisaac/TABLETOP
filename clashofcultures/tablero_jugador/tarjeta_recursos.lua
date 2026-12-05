--[[
================================================================================
  TARJETA DE RECURSOS - CLASH OF CULTURES (Calibrada para Custom Tile 764x1024)
  Archivo: tarjeta_recursos.lua
================================================================================
  CONFIGURACIÓN EN TTS:
    1. Sube la imagen de la tarjeta a un Custom Tile (Box / Square).
    2. Pega este script en clic derecho -> Scripting -> Scripting Editor
       y pulsa "Save & Play".
    3. Asigna el Tag de color del jugador al Tile ("Red", "Yellow", "Blue",
       "Green" o "White").
    4. Para los demás jugadores, clona (Ctrl+C / Ctrl+V) y solo cambia el Tag
       de color (luego clic derecho -> "Actualizar Color").

  CONTROLES:
    - Botones "-" y "+": clic izquierdo (-1 / +1), clic derecho (-3 / +3).
    - ACEPTAR  : Confirma el lote, guarda en onSave y envía 1 línea al chat.
    - CANCELAR : Descarta todos los cambios pendientes.
================================================================================
]]

-- =============================================================================
-- CONFIGURACIÓN CALIBRADA A LA IMAGEN (764 x 1024 px)
-- =============================================================================
local CONFIG = {
  VALID_COLORS = { "Red", "Yellow", "Blue", "Green", "White" },

  -- Altura local mínima sobre el Custom Tile (se ajusta sola si el tile es más grueso)
  BTN_Y        = 0.25,
  BTN_SCALE    = { 0.5, 0.5, 0.5 },

  -- Coordenadas X locales exactas de las 4 columnas derechas de la tabla
  X_VALUE      = 0.150, -- Columna del valor actual (tapa el "1" de la imagen)
  X_MINUS      = 0.279, -- Botón "-" dibujado en el arte
  X_PLUS       = 0.408, -- Botón "+" dibujado en el arte
  X_DELTA      = 0.536, -- Columna del cambio pendiente (tapa el "+2" de la imagen)

  -- Coordenadas Z locales exactas del centro de cada una de las 7 filas
  ROW_Z = {
    -0.619, -- 1. Comida
    -0.403, -- 2. Madera
    -0.184, -- 3. Roca
     0.039, -- 4. Oro
     0.266, -- 5. Ideas
     0.495, -- 6. Felicidad
     0.727, -- 7. Cultura
  },

  -- Coordenadas de los botones inferiores dibujados en el arte
  ACCEPT_POS   = { -0.219, 0.906 }, -- ACEPTAR (izquierda)
  CANCEL_POS   = {  0.221, 0.906 }, -- CANCELAR (derecha)

  -- Cuadradito indicador del color del jugador (al costado derecho de RECURSOS)
  COLOR_BADGE_POS = { 0.49, -0.814 },

  -- Colores acordes al estilo pergamino y madera de la tarjeta
  COLOR_INK         = { 0.18, 0.12, 0.07 },
  COLOR_POSITIVE    = { 0.08, 0.45, 0.18 }, -- Verde oscuro sobre pergamino
  COLOR_NEGATIVE    = { 0.72, 0.10, 0.10 }, -- Rojo oscuro sobre pergamino
  COLOR_BTN_BG      = { 0.42, 0.27, 0.16 }, -- Marrón madera para botones "-" y "+"
  COLOR_BTN_HOVER   = { 0.54, 0.36, 0.22 },
  COLOR_BTN_PRESS   = { 0.30, 0.19, 0.11 },
  COLOR_BTN_TEXT    = { 0.96, 0.91, 0.80 },
  COLOR_TRANSPARENT = { 0, 0, 0, 0 },
  COLOR_HOVER       = { 1, 1, 1, 0.20 },
  COLOR_PRESS       = { 0, 0, 0, 0.25 },
}

local RESOURCES = {
  "Comida",
  "Madera",
  "Roca",
  "Oro",
  "Ideas",
  "Felicidad",
  "Cultura",
}

local SHORT_NAMES = {
  Comida    = "Com",
  Madera    = "Mad",
  Roca      = "Roc",
  Oro       = "Oro",
  Ideas     = "Ide",
  Felicidad = "Fel",
  Cultura   = "Cul",
}

-- Tope máximo por recurso (fácil de ajustar por fila)
local MAX_LIMITS = {
  Comida    = 7,
  Madera    = 7,
  Roca      = 7,
  Oro       = 7,
  Ideas     = 7,
  Felicidad = 99,
  Cultura   = 99,
}

-- Valores iniciales al comenzar la partida
local INITIAL_VALUES = {
  Comida    = 2,
  Madera    = 0,
  Roca      = 0,
  Oro       = 0,
  Ideas     = 0,
  Felicidad = 0,
  Cultura   = 0,
}

-- =============================================================================
-- ESTADO INTERNO
-- =============================================================================
local ownerColor = nil
local current    = {}
local pending    = {}

for _, res in ipairs(RESOURCES) do
  current[res] = INITIAL_VALUES[res] or 0
  pending[res] = 0
end

local btnIndex = {
  colorBadge = nil,
  value      = {},
  delta      = {},
}

-- =============================================================================
-- FUNCIONES AUXILIARES
-- =============================================================================

local function detectOwnerColor()
  for _, color in ipairs(CONFIG.VALID_COLORS) do
    if self.hasTag(color) then
      return color
    end
  end
  return nil
end

local function getDisplayPlayerName()
  if not ownerColor then return "Sin color" end
  if Player[ownerColor] and Player[ownerColor].seated then
    return Player[ownerColor].steam_name .. " (" .. ownerColor .. ")"
  end
  return ownerColor
end

-- =============================================================================
-- INTERFAZ 3D SUPERPUESTA AL ARTE DEL TILE
-- =============================================================================

local function refreshUI()
  if btnIndex.colorBadge ~= nil then
    local badgeColor = ownerColor and stringColorToRGB(ownerColor) or { 0.5, 0.5, 0.5 }
    self.editButton({
      index       = btnIndex.colorBadge,
      color       = badgeColor,
      hover_color = badgeColor,
      press_color = badgeColor,
      tooltip     = "Jugador: " .. getDisplayPlayerName(),
    })
  end

  for _, res in ipairs(RESOURCES) do
    if btnIndex.value[res] ~= nil then
      self.editButton({
        index = btnIndex.value[res],
        label = tostring(current[res]),
      })
    end

    if btnIndex.delta[res] ~= nil then
      local d   = pending[res]
      local txt = ""
      local col = CONFIG.COLOR_INK
      if d > 0 then
        txt = "+" .. d
        col = CONFIG.COLOR_POSITIVE
      elseif d < 0 then
        txt = tostring(d)
        col = CONFIG.COLOR_NEGATIVE
      end

      self.editButton({
        index      = btnIndex.delta[res],
        label      = txt,
        font_color = col,
      })
    end
  end
end

local function getButtonY()
  local bounds = self.getBoundsNormalized()
  local scaleY = math.max(self.getScale().y, 0.001)
  local topY   = (bounds.size.y * 0.5) / scaleY + 0.05
  return math.max(CONFIG.BTN_Y, topY)
end

local function buildUI()
  self.clearButtons()
  local nextIdx = 0
  local btnY    = getButtonY()

  local function addBtn(params)
    self.createButton(params)
    local assigned = nextIdx
    nextIdx = nextIdx + 1
    return assigned
  end

  -- Cuadradito de color del jugador al costado de "RECURSOS"
  local badgeColor = ownerColor and stringColorToRGB(ownerColor) or { 0.5, 0.5, 0.5 }
  btnIndex.colorBadge = addBtn({
    click_function = "noop",
    function_owner = self,
    label          = "",
    tooltip        = "Jugador: " .. getDisplayPlayerName(),
    position       = { CONFIG.COLOR_BADGE_POS[1], btnY, CONFIG.COLOR_BADGE_POS[2] },
    scale          = CONFIG.BTN_SCALE,
    width          = 80,
    height         = 80,
    color          = badgeColor,
    hover_color    = badgeColor,
    press_color    = badgeColor,
  })

  -- 7 filas de recursos alineadas con la tabla de la imagen
  for i, res in ipairs(RESOURCES) do
    local z = CONFIG.ROW_Z[i]

    -- Número del valor actual (sin fondo, deja ver la textura de pergamino)
    btnIndex.value[res] = addBtn({
      click_function = "noop",
      function_owner = self,
      label          = "0",
      position       = { CONFIG.X_VALUE, btnY, z },
      scale          = CONFIG.BTN_SCALE,
      width          = 0,
      height         = 0,
      font_size      = 105,
      font_color     = CONFIG.COLOR_INK,
    })

    -- Botón visible "-"
    addBtn({
      click_function = "onMinus_" .. i,
      function_owner = self,
      label          = "-",
      tooltip        = res .. " | Clic izq: -1 | Clic der: -3",
      position       = { CONFIG.X_MINUS, btnY, z },
      scale          = CONFIG.BTN_SCALE,
      width          = 95,
      height         = 95,
      font_size      = 95,
      color          = CONFIG.COLOR_BTN_BG,
      hover_color    = CONFIG.COLOR_BTN_HOVER,
      press_color    = CONFIG.COLOR_BTN_PRESS,
      font_color     = CONFIG.COLOR_BTN_TEXT,
    })

    -- Botón visible "+"
    addBtn({
      click_function = "onPlus_" .. i,
      function_owner = self,
      label          = "+",
      tooltip        = res .. " | Clic izq: +1 | Clic der: +3",
      position       = { CONFIG.X_PLUS, btnY, z },
      scale          = CONFIG.BTN_SCALE,
      width          = 95,
      height         = 95,
      font_size      = 95,
      color          = CONFIG.COLOR_BTN_BG,
      hover_color    = CONFIG.COLOR_BTN_HOVER,
      press_color    = CONFIG.COLOR_BTN_PRESS,
      font_color     = CONFIG.COLOR_BTN_TEXT,
    })

    -- Número del cambio pendiente (sin fondo, sobre el pergamino)
    btnIndex.delta[res] = addBtn({
      click_function = "noop",
      function_owner = self,
      label          = "",
      position       = { CONFIG.X_DELTA, btnY, z },
      scale          = CONFIG.BTN_SCALE,
      width          = 0,
      height         = 0,
      font_size      = 95,
      font_color     = CONFIG.COLOR_INK,
    })
  end

  -- Área clicable transparente sobre el botón ACEPTAR (izquierda)
  addBtn({
    click_function = "onApply",
    function_owner = self,
    label          = "",
    tooltip        = "Aceptar y anunciar cambios en el chat",
    position       = { CONFIG.ACCEPT_POS[1], btnY, CONFIG.ACCEPT_POS[2] },
    scale          = CONFIG.BTN_SCALE,
    width          = 400,
    height         = 110,
    color          = CONFIG.COLOR_TRANSPARENT,
    hover_color    = CONFIG.COLOR_HOVER,
    press_color    = CONFIG.COLOR_PRESS,
  })

  -- Área clicable transparente sobre el botón CANCELAR (derecha)
  addBtn({
    click_function = "onClear",
    function_owner = self,
    label          = "",
    tooltip        = "Cancelar cambios pendientes",
    position       = { CONFIG.CANCEL_POS[1], btnY, CONFIG.CANCEL_POS[2] },
    scale          = CONFIG.BTN_SCALE,
    width          = 400,
    height         = 110,
    color          = CONFIG.COLOR_TRANSPARENT,
    hover_color    = CONFIG.COLOR_HOVER,
    press_color    = CONFIG.COLOR_PRESS,
  })

  refreshUI()
end

-- =============================================================================
-- LÓGICA DE STAGING + COMMIT
-- =============================================================================

function noop() end

local function adjustPending(resIndex, sign, altClick)
  local res      = RESOURCES[resIndex]
  local step     = altClick and 3 or 1
  local maxCap   = MAX_LIMITS[res] or 7
  local proposed = current[res] + pending[res] + (sign * step)
  local clamped  = math.max(0, math.min(maxCap, proposed))

  pending[res] = clamped - current[res]
  refreshUI()
end

for i = 1, #RESOURCES do
  _G["onMinus_" .. i] = function(obj, player_color, alt_click)
    adjustPending(i, -1, alt_click)
  end
  _G["onPlus_" .. i] = function(obj, player_color, alt_click)
    adjustPending(i, 1, alt_click)
  end
end

function onClear()
  for _, res in ipairs(RESOURCES) do
    pending[res] = 0
  end
  refreshUI()
end

function onApply()
  ownerColor = detectOwnerColor()

  local hasChanges = false
  local lines      = { "━━ " .. getDisplayPlayerName() .. " ━━" }

  for _, res in ipairs(RESOURCES) do
    local delta     = pending[res]
    local maxCap    = MAX_LIMITS[res] or 7
    local realDelta = 0

    if delta ~= 0 then
      local oldVal = current[res]
      local newVal = math.max(0, math.min(maxCap, oldVal + delta))
      realDelta    = newVal - oldVal

      current[res] = newVal
      pending[res] = 0

      if realDelta ~= 0 then
        hasChanges = true
      end
    end

    if realDelta ~= 0 then
      local signStr = (realDelta > 0) and ("+" .. realDelta) or tostring(realDelta)
      table.insert(lines, string.format("%s:\t%d  (%s)", res, current[res], signStr))
    else
      table.insert(lines, string.format("%s:\t%d", res, current[res]))
    end
  end

  refreshUI()

  if not hasChanges then
    return
  end

  local tint = ownerColor and stringColorToRGB(ownerColor) or { 1, 1, 1 }
  printToAll(table.concat(lines, "\n"), tint)
end

-- =============================================================================
-- PERSISTENCIA Y CICLO DE VIDA (onSave / onLoad)
-- =============================================================================

function onSave()
  return JSON.encode({ current = current })
end

function onLoad(saved_data)
  ownerColor = detectOwnerColor()

  if saved_data and saved_data ~= "" then
    local ok, decoded = pcall(JSON.decode, saved_data)
    if ok and type(decoded) == "table" and type(decoded.current) == "table" then
      for _, res in ipairs(RESOURCES) do
        if type(decoded.current[res]) == "number" then
          local maxCap = MAX_LIMITS[res] or 7
          current[res] = math.max(0, math.min(maxCap, decoded.current[res]))
        end
      end
    end
  end

  self.addContextMenuItem("Actualizar Color", function()
    ownerColor = detectOwnerColor()
    refreshUI()
  end)

  self.addContextMenuItem("Reiniciar", function()
    for _, res in ipairs(RESOURCES) do
      current[res] = INITIAL_VALUES[res] or 0
      pending[res] = 0
    end
    refreshUI()
  end)

  buildUI()
end
