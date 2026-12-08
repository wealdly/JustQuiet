-- SPDX-License-Identifier: GPL-3.0-or-later
-- Copyright (C) 2026 wealdly
-- Interface text by language. English is the key: L["Play"] reads "Play" unless a file in
-- Locales/ gave this game language a translation. A missing translation falls back to English.
local _, ns = ...

ns.L = setmetatable({}, { __index = function(_, key) return key end })
