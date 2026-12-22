-- mpv's own interpolation and frame generation fight each other. While mpv-lsfg has
-- frame generation on, make the "g" key (bound to interpolation in my input.conf)
-- say so instead. Plain mpv is unaffected.
local mp = require "mp"

if mp.get_opt("lsfg_guard-active") ~= "yes" then
    return
end

mp.add_forced_key_binding("g", "lsfg-no-interp", function()
    mp.osd_message("Interpolation disabled while LSFG is active", 2)
end)
