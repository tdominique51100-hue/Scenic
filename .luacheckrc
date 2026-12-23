std = "lua51"
max_line_length = 130
files["optmiserFPS"] = {
  globals = { "optmiserFPSDB", "optmiserFPS_OnCompartmentClick", "SlashCmdList", "SLASH_OPTMISERFPS1", "SLASH_OPTMISERFPS2" },
  read_globals = {
    "C_CVar", "C_VideoOptions", "C_AddOnProfiler", "C_AddOns", "C_Map", "C_Timer", "UnitOnTaxi", "Enum", "CreateFrame", "UIParent", "UISpecialFrames",
    "Minimap", "GameTooltip", "GetCursorPosition", "GetInstanceInfo", "GetNetStats", "GetPhysicalScreenSize", "GetTime",
    "GetTimePreciseSec", "InCombatLockdown", "IsInInstance", "date", "time", "tinsert", "wipe",
  },
}
files["tests"] = { allow_defined_top = true, ignore = { "111", "112", "113", "122", "212" } }
