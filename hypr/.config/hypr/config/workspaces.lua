-- Workspace rules wiki https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/
-- Same split as AeroSpace's workspace-to-monitor-force-assignment:
-- main work on the landscape monitor, chat (C, D) on the portrait one.

-- Games get their own workspace (window rules send them here). Not a default
-- workspace, so everyday windows never land on it. ALT+G jumps to it.
hl.workspace_rule({ workspace = "name:gaming", monitor = MONITOR_MAIN })

for i = 1, 6 do
    hl.workspace_rule({ workspace = tostring(i), monitor = MONITOR_MAIN, default = (i == 1), persistent = (i <= 3) })
end
for _, name in ipairs({ "A", "M", "O", "T" }) do
    hl.workspace_rule({ workspace = "name:" .. name, monitor = MONITOR_MAIN })
end
hl.workspace_rule({ workspace = "name:D", monitor = MONITOR_SIDE, default = true, persistent = true })
hl.workspace_rule({ workspace = "name:C", monitor = MONITOR_SIDE })
