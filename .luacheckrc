std = "lua51"
max_line_length = false
exclude_files = { "tools/**", "Libs/**" }
globals = { "JustQuietNames", "JustQuietSettings", "SLASH_JUSTQUIET1", "SLASH_JUSTQUIET2", "SlashCmdList",
    "JustQuiet_OnAddonCompartmentClick" }
read_globals = {
    "LibStub", "SOUNDKIT",
    "C_AddOns", "C_Sound", "C_Spell", "C_Timer", "CreateFrame", "hooksecurefunc", "PlaySoundFile",
    "WOW_PROJECT_CAMELOT", "WOW_PROJECT_ID", "WOW_PROJECT_MAINLINE",
    "C_Item", "Enum", "GameTooltip", "GetInventoryItemID", "GetSpellInfo", "INVSLOT_MAINHAND", "issecretvalue", "LoadAddOn", "GetLocale", "GetCVar", "SetCVar", "C_CVar", "MuteSoundFile", "strlower", "strtrim", "UnmuteSoundFile",
}
