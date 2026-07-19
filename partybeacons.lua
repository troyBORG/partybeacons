addon.name    = 'partybeacons';
addon.author  = 'Pennywise Ops';
addon.version = '2.2.3';
addon.desc    = 'Draws visible location markers above nearby party members.';

require('common');

local bit      = require('bit');
local chat     = require('chat');
local d3d8     = require('d3d8');
local ffi      = require('ffi');
local imgui    = require('imgui');
local settings = require('settings');

local defaults = T{
    enabled = true,
    show_names = true,
    marker_scale = 1.65,
    marker_height = 1.75,
    name_scale = 1.5,
    name_distance = 10.0,
    low_hp_threshold = 30,
    low_hp_flash = true,
    show_resting = true,
    show_debuffs = true,
    show_buffs = true,
    show_tp_ready = true,
    marker_color = 0xC8FF00F0,
    resting_color = 0xC8FFD85A,
};
local config = settings.load(defaults);

local enabled = config.enabled;
local show_names = config.show_names;
local marker_scale = config.marker_scale;
local marker_height = config.marker_height;
local name_scale = config.name_scale;
local name_distance = config.name_distance;
local low_hp_threshold = config.low_hp_threshold;
local low_hp_flash = config.low_hp_flash;
local show_resting = config.show_resting;
local show_debuffs = config.show_debuffs;
local show_buffs = config.show_buffs;
local show_tp_ready = config.show_tp_ready;
local resting_color = config.resting_color;
local marker_color = config.marker_color;

local function sync_settings(save)
    config.enabled = enabled;
    config.show_names = show_names;
    config.marker_scale = marker_scale;
    config.marker_height = marker_height;
    config.name_scale = name_scale;
    config.name_distance = name_distance;
    config.low_hp_threshold = low_hp_threshold;
    config.low_hp_flash = low_hp_flash;
    config.show_resting = show_resting;
    config.show_debuffs = show_debuffs;
    config.show_buffs = show_buffs;
    config.show_tp_ready = show_tp_ready;
    config.marker_color = marker_color;
    config.resting_color = resting_color;
    if save then settings.save(); end
end

local function apply_settings(s)
    config = s or config;
    enabled = config.enabled;
    show_names = config.show_names;
    marker_scale = config.marker_scale;
    marker_height = config.marker_height;
    name_scale = config.name_scale;
    name_distance = config.name_distance;
    low_hp_threshold = config.low_hp_threshold;
    low_hp_flash = config.low_hp_flash;
    show_resting = config.show_resting;
    show_debuffs = config.show_debuffs;
    show_buffs = config.show_buffs;
    show_tp_ready = config.show_tp_ready;
    marker_color = config.marker_color;
    resting_color = config.resting_color;
end

settings.register('settings', 'partybeacons_settings', function(s)
    if s ~= nil then apply_settings(s); end
end);

-- WHM-relevant removable effects, ordered by urgency. IDs are FFXI status IDs.
local removable_debuffs = {
    [2]  = { label = 'SLEEP', color = 0xE87040FF }, -- hot red
    [15] = { label = 'DOOM',  color = 0xE83020FF },
    [7]  = { label = 'STONE', color = 0xE86060D0 },
    [6]  = { label = 'SIL',   color = 0xE85050D0 },
    [4]  = { label = 'PARA',  color = 0xE88040E0 },
    [5]  = { label = 'BLIND', color = 0xE8503090 },
    [3]  = { label = 'POISON',color = 0xE84040E8 },
    [9]  = { label = 'CURSE', color = 0xE8703090 },
    [8]  = { label = 'VIRUS', color = 0xE85070C0 },
    [13] = { label = 'SLOW',  color = 0xE84080E0 },
    [11] = { label = 'BIND',  color = 0xE84070C0 },
    [12] = { label = 'WEIGHT',color = 0xE8506090 },
    [128]= { label = 'BURN',  color = 0xE83070F0 },
    [129]= { label = 'FROST', color = 0xE8D070D0 },
    [130]= { label = 'CHOKE', color = 0xE85080C0 },
    [131]= { label = 'RASP',  color = 0xE84070A0 },
    [132]= { label = 'SHOCK', color = 0xE87050E0 },
    [133]= { label = 'DROWN', color = 0xE8905080 },
    [147]= { label = 'ATK-',  color = 0xE85050B0 },
    [148]= { label = 'ACC-',  color = 0xE85050B0 },
    [149]= { label = 'DEF-',  color = 0xE85050B0 },
    [150]= { label = 'EVA-',  color = 0xE85050B0 },
    [174]= { label = 'MATK-', color = 0xE85050B0 },
    [175]= { label = 'MDEF-', color = 0xE85050B0 },
};
local debuff_priority = { 2, 15, 7, 6, 4, 5, 3, 9, 8, 13, 11, 12, 147, 149, 148, 150, 174, 175, 128, 129, 130, 131, 132, 133 };

-- Beneficial effects a healer commonly tracks or maintains.
local tracked_buffs = {
    [33] = { label = 'HASTE',   color = 0xD860D0FF },
    [42] = { label = 'REGEN',   color = 0xD860D060 },
    [43] = { label = 'REFRESH', color = 0xD8E09040 },
    [40] = { label = 'PROT',    color = 0xD870B070 },
    [41] = { label = 'SHELL',   color = 0xD8C09070 },
    [37] = { label = 'SKIN',    color = 0xD8B09060 },
    [36] = { label = 'BLINK',   color = 0xD8D0B080 },
    [39] = { label = 'AQUA',    color = 0xD8E0A040 },
    [69] = { label = 'INVIS',   color = 0xD8D0D0D0 },
    [70] = { label = 'DEOD',    color = 0xD890C090 },
    [71] = { label = 'SNEAK',   color = 0xD8B0B0B0 },
};
local buff_priority = { 69, 71, 70, 33, 42, 43, 40, 41, 37, 36, 39 };

local race_height_offsets = {
    [1] = 0.00, [2] = 0.00, -- Hume
    [3] = 0.35, [4] = 0.30, -- Elvaan
    [5] = -0.65, [6] = -0.65, -- Tarutaru
    [7] = -0.10, -- Mithra
    [8] = 0.40, -- Galka
};

local function matrix_multiply(a, b)
    return ffi.new('D3DXMATRIX', {
        a._11*b._11+a._12*b._21+a._13*b._31+a._14*b._41,
        a._11*b._12+a._12*b._22+a._13*b._32+a._14*b._42,
        a._11*b._13+a._12*b._23+a._13*b._33+a._14*b._43,
        a._11*b._14+a._12*b._24+a._13*b._34+a._14*b._44,
        a._21*b._11+a._22*b._21+a._23*b._31+a._24*b._41,
        a._21*b._12+a._22*b._22+a._23*b._32+a._24*b._42,
        a._21*b._13+a._22*b._23+a._23*b._33+a._24*b._43,
        a._21*b._14+a._22*b._24+a._23*b._34+a._24*b._44,
        a._31*b._11+a._32*b._21+a._33*b._31+a._34*b._41,
        a._31*b._12+a._32*b._22+a._33*b._32+a._34*b._42,
        a._31*b._13+a._32*b._23+a._33*b._33+a._34*b._43,
        a._31*b._14+a._32*b._24+a._33*b._34+a._34*b._44,
        a._41*b._11+a._42*b._21+a._43*b._31+a._44*b._41,
        a._41*b._12+a._42*b._22+a._43*b._32+a._44*b._42,
        a._41*b._13+a._42*b._23+a._43*b._33+a._44*b._43,
        a._41*b._14+a._42*b._24+a._43*b._34+a._44*b._44,
    });
end

local function world_to_screen(x, y, z, m, width, height)
    -- FFXI exposes X/Z/Y relative to D3D's X/Y/Z axes.
    local vx, vy, vz, vw = x, z, y, 1;
    local cx = m._11*vx + m._21*vy + m._31*vz + m._41*vw;
    local cy = m._12*vx + m._22*vy + m._32*vz + m._42*vw;
    local cz = m._13*vx + m._23*vy + m._33*vz + m._43*vw;
    local cw = m._14*vx + m._24*vy + m._34*vz + m._44*vw;
    if cw <= 0.001 then return nil; end
    local nx, ny, nz = cx / cw, cy / cw, cz / cw;
    return (nx + 1) * 0.5 * width, (1 - ny) * 0.5 * height, nz;
end

local function get_member_debuffs(party, member_index)
    local server_id = party:GetMemberServerId(member_index);
    local status_index = nil;
    for i = 0, 4 do
        if tonumber(party:GetStatusIconsServerId(i)) == tonumber(server_id) then
            status_index = i;
            break;
        end
    end
    if status_index == nil then return {}, {}; end

    local icons_lo = party:GetStatusIcons(status_index);
    local icons_hi = party:GetStatusIconsBitMask(status_index);
    -- Split the 64-bit two-bit mask without lossy Lua-number division.
    local mask64 = ffi.new('uint64_t[1]', icons_hi);
    local mask32 = ffi.cast('uint32_t*', mask64);
    local lower_mask = tonumber(mask32[0]);
    local upper_mask = tonumber(mask32[1]);
    local present = {};
    for b = 0, 31 do
        local source = b < 16 and lower_mask or upper_mask;
        local shift = 2 * (b < 16 and b or (b - 16));
        local high_bits = bit.lshift(bit.band(bit.rshift(source, shift), 3), 8);
        local id = tonumber(icons_lo[b + 1]) + high_bits;
        if removable_debuffs[id] ~= nil or tracked_buffs[id] ~= nil then present[id] = true; end
    end

    local debuffs = {};
    for _, id in ipairs(debuff_priority) do
        if present[id] then table.insert(debuffs, removable_debuffs[id]); end
    end
    local buffs = {};
    for _, id in ipairs(buff_priority) do
        if present[id] then table.insert(buffs, tracked_buffs[id]); end
    end
    return debuffs, buffs;
end

local function tp_color(tp)
    local clamped = math.max(1000, math.min(3000, tp));
    local r1, g1, b1, r2, g2, b2, t;
    if clamped <= 2000 then
        r1, g1, b1 = 255, 210, 64;   -- gold
        r2, g2, b2 = 255, 128, 32;   -- orange
        t = (clamped - 1000) / 1000;
    else
        r1, g1, b1 = 255, 128, 32;   -- orange
        r2, g2, b2 = 255, 32, 96;    -- hot magenta-red
        t = (clamped - 2000) / 1000;
    end
    local r = math.floor(r1 + (r2 - r1) * t);
    local g = math.floor(g1 + (g2 - g1) * t);
    local b = math.floor(b1 + (b2 - b1) * t);
    return bit.bor(bit.lshift(232, 24), bit.lshift(b, 16), bit.lshift(g, 8), r);
end

local function draw_marker(draw, x, y, name, low_hp, should_pulse, resting, debuffs, buffs, tp_value)
    local pulse = should_pulse and ((math.sin(os.clock() * 7.0) + 1.0) * 0.5) or 0;
    local rest_bob = resting and not low_hp and math.sin(os.clock() * 2.5) * 3.0 or 0;
    y = y + rest_bob;
    local s = 10 * marker_scale * (1.0 + pulse * 0.28);
    local outline = 0xE0000000;
    -- Resting is cool cyan; urgent HP always overrides it with the alert pulse.
    local color = resting and resting_color or marker_color;
    if low_hp then
        local channel = should_pulse and math.floor(64 + pulse * 191) or 64;
        local alpha = should_pulse and math.floor(180 + pulse * 75) or 220;
        color = bit.bor(bit.lshift(alpha, 24), bit.lshift(channel, 16), bit.lshift(channel, 8), 255);
    end
    draw:AddTriangleFilled({x, y}, {x-s, y-s*1.45}, {x+s, y-s*1.45}, outline);
    draw:AddTriangleFilled({x, y-2}, {x-s+2, y-s*1.45+2}, {x+s-2, y-s*1.45+2}, color);
    draw:AddCircleFilled({x, y-s*1.75}, s*0.42, outline, 16);
    draw:AddCircleFilled({x, y-s*1.75}, s*0.30, color, 16);
    if resting and not low_hp then
        local font = imgui.GetFont();
        local zsize = imgui.GetFontSize() * 1.15;
        local zx, zy = x + s * 0.55, y - s * 2.65;
        draw:AddText(font, zsize, {zx + 2, zy + 2}, 0xD0000000, 'Zzz', 0, nil);
        draw:AddText(font, zsize, {zx, zy}, 0xFFFFFFFF, 'Zzz', 0, nil);
    end
    if debuffs ~= nil and #debuffs > 0 then
        local font = imgui.GetFont();
        local badge_size = imgui.GetFontSize() * 0.90;
        local by = y - s * 1.15;
        for i, debuff in ipairs(debuffs) do
            if i > 4 then break; end -- keep the beacon readable during status-effect soup
            local label = debuff.label;
            local width = #label * badge_size * 0.56 + 10;
            local bx = x + s * 1.25;
            draw:AddRectFilled({bx, by}, {bx + width, by + badge_size + 7}, 0xD0000000, 4);
            draw:AddRectFilled({bx + 1, by + 1}, {bx + width - 1, by + badge_size + 6}, debuff.color, 3);
            draw:AddText(font, badge_size, {bx + 5, by + 3}, 0xFFFFFFFF, label, 0, nil);
            by = by + badge_size + 10;
        end
    end
    if buffs ~= nil and #buffs > 0 then
        local font = imgui.GetFont();
        local badge_size = imgui.GetFontSize() * 0.82;
        local by = y - s * 1.15;
        for i, buff in ipairs(buffs) do
            if i > 6 then break; end
            local label = buff.label;
            local width = #label * badge_size * 0.54 + 9;
            local bx = x - s * 1.25 - width;
            draw:AddRectFilled({bx, by}, {bx + width, by + badge_size + 6}, 0xC0000000, 4);
            draw:AddRectFilled({bx + 1, by + 1}, {bx + width - 1, by + badge_size + 5}, buff.color, 3);
            draw:AddText(font, badge_size, {bx + 5, by + 2}, 0xFFFFFFFF, label, 0, nil);
            by = by + badge_size + 9;
        end
    end
    if tp_value ~= nil and tp_value >= 1000 then
        local font = imgui.GetFont();
        local tsize = imgui.GetFontSize() * 0.805;
        local label = ('TP %d%%'):fmt(math.floor(tp_value / 10));
        local width = #label * tsize * 0.55 + 11;
        local tx, ty = x - width * 0.5, y + s * 0.35;
        local color = tp_color(tp_value);
        draw:AddRectFilled({tx, ty}, {tx + width, ty + tsize + 6}, 0xD0000000, 4);
        draw:AddRectFilled({tx + 1, ty + 1}, {tx + width - 1, ty + tsize + 5}, color, 3);
        draw:AddText(font, tsize, {tx + 5, ty + 3}, 0xFF202020, label, 0, nil);
    end
    if show_names and name ~= nil and #name > 0 then
        local font = imgui.GetFont();
        local font_size = imgui.GetFontSize() * name_scale;
        local tx = x - (#name * font_size * 0.27);
        local ty = y - s * 3.35 - font_size;
        -- Two-pixel shadow keeps the larger label readable against bright zones.
        draw:AddText(font, font_size, {tx + 2, ty + 2}, 0xD0000000, name, 0, nil);
        draw:AddText(font, font_size, {tx, ty}, 0xFFFFFFFF, name, 0, nil);
    end
end

local function state_word(value) return value and 'On' or 'Off'; end
local function report(message) print(chat.header(addon.name):append(chat.message(message))); end

local function parse_toggle(args, current)
    local value = (#args >= 3 and args[3]:lower()) or 'toggle';
    if value == 'on' then return true;
    elseif value == 'off' then return false;
    elseif value == 'toggle' then return not current; end
    return nil;
end

local function parse_number(args, minimum, maximum)
    if #args < 3 then return nil; end
    local value = tonumber(args[3]);
    if value == nil or value < minimum or value > maximum then return nil; end
    return value;
end

local function print_status()
    report(('Enabled: %s | Names: %s | Size: %.2f | Height: %.2f | Name size: %.2f | Name distance: %.1f'):fmt(
        state_word(enabled), state_word(show_names), marker_scale, marker_height, name_scale, name_distance));
    report(('Low HP: %d%% | Flash: %s | Resting: %s | Debuffs: %s | Buffs: %s | TP: %s'):fmt(
        low_hp_threshold, state_word(low_hp_flash), state_word(show_resting), state_word(show_debuffs), state_word(show_buffs), state_word(show_tp_ready)));
end

ashita.events.register('command', 'partybeacons_command', function(e)
    local args = e.command:args();
    if #args == 0 or (args[1] ~= '/partybeacons' and args[1] ~= '/pb') then return; end
    e.blocked = true;
    local cmd = (#args >= 2 and args[2]:lower()) or 'toggle';
    local changed = false;

    if cmd == 'toggle' or cmd == 'on' or cmd == 'off' then
        local value = cmd == 'toggle' and not enabled or cmd == 'on';
        enabled = value; changed = true; report('Markers: ' .. state_word(enabled));
    elseif cmd == 'names' or cmd == 'flash' or cmd == 'resting' or cmd == 'debuffs' or cmd == 'buffs' or cmd == 'tp' then
        local current = ({ names=show_names, flash=low_hp_flash, resting=show_resting, debuffs=show_debuffs, buffs=show_buffs, tp=show_tp_ready })[cmd];
        local value = parse_toggle(args, current);
        if value == nil then report('Invalid value. Use on, off, or toggle.'); return; end
        if cmd == 'names' then show_names = value;
        elseif cmd == 'flash' then low_hp_flash = value;
        elseif cmd == 'resting' then show_resting = value;
        elseif cmd == 'debuffs' then show_debuffs = value;
        elseif cmd == 'buffs' then show_buffs = value;
        elseif cmd == 'tp' then show_tp_ready = value; end
        changed = true; report(cmd:ucfirst() .. ': ' .. state_word(value));
    elseif cmd == 'size' or cmd == 'height' or cmd == 'namesize' or cmd == 'namedistance' or cmd == 'lowhp' then
        local ranges = { size={0.5,3.0}, height={0.0,10.0}, namesize={0.75,3.0}, namedistance={0.0,50.0}, lowhp={1,100} };
        local range = ranges[cmd];
        local value = parse_number(args, range[1], range[2]);
        if value == nil then report(('Invalid %s. Expected a number from %g to %g.'):fmt(cmd, range[1], range[2])); return; end
        if cmd == 'size' then marker_scale = value;
        elseif cmd == 'height' then marker_height = value;
        elseif cmd == 'namesize' then name_scale = value;
        elseif cmd == 'namedistance' then name_distance = value;
        elseif cmd == 'lowhp' then low_hp_threshold = value; end
        changed = true; report(('%s: %g%s'):fmt(cmd:ucfirst(), value, cmd == 'lowhp' and '%' or ''));
    elseif cmd == 'status' then
        print_status(); return;
    elseif cmd == 'reset' then
        settings.reset();
        apply_settings(config);
        settings.save();
        report('Settings restored to defaults.');
        print_status(); return;
    elseif cmd == 'help' then
        report('/pb [on|off|toggle|status|reset]');
        report('/pb [names|flash|resting|debuffs|buffs|tp] [on|off|toggle]');
        report('/pb size 0.5-3 | height 0-10 | namesize 0.75-3 | namedistance 0-50 | lowhp 1-100');
        return;
    else
        report('Unknown command: ' .. cmd .. '. Use /pb help.'); return;
    end

    if changed then sync_settings(true); end
end);

local status_cache = {};
local last_status_update = 0;
local status_update_interval = 0.25;

ashita.events.register('d3d_present', 'partybeacons_present', function()
    if not enabled then return; end
    local device = d3d8.get_device();
    local rv, viewport = device:GetViewport();
    if rv ~= 0 or viewport == nil then return; end
    local _, view = device:GetTransform(ffi.C.D3DTS_VIEW);
    local _, projection = device:GetTransform(ffi.C.D3DTS_PROJECTION);
    if view == nil or projection == nil then return; end
    local view_projection = matrix_multiply(view, projection);

    local party = AshitaCore:GetMemoryManager():GetParty();
    local now = os.clock();
    if now - last_status_update >= status_update_interval then
        for i = 1, 5 do
            if party:GetMemberIsActive(i) ~= 0 then
                local debuffs, buffs = get_member_debuffs(party, i);
                status_cache[i] = { debuffs = debuffs, buffs = buffs };
            else
                status_cache[i] = nil;
            end
        end
        last_status_update = now;
    end
    local entity_manager = AshitaCore:GetMemoryManager():GetEntity();
    local draw = imgui.GetForegroundDrawList();
    for i = 1, 5 do
        if party:GetMemberIsActive(i) ~= 0 then
            local index = party:GetMemberTargetIndex(i);
            local entity = index ~= 0 and GetEntity(index) or nil;
            if entity ~= nil and entity.ActorPointer ~= 0 then
                -- Read the rendered actor origin. Movement.LocalPosition can lag or use a
                -- different coordinate space, which makes screen-space markers drift.
                local actor = entity.ActorPointer;
                local world_x = ashita.memory.read_float(actor + 0x678);
                local world_y = ashita.memory.read_float(actor + 0x680);
                local world_z = ashita.memory.read_float(actor + 0x67C);
                local race_offset = race_height_offsets[tonumber(entity.Race) or 0] or 0;
                local effective_height = marker_height + race_offset;
                -- FFXI's actor-space vertical axis projects opposite the intuitive sign here.
                local sx, sy, depth = world_to_screen(world_x, world_y, world_z - effective_height, view_projection, viewport.Width, viewport.Height);
                if sx ~= nil and depth >= 0 and depth <= 1 and sx >= 0 and sx <= viewport.Width and sy >= 0 and sy <= viewport.Height then
                    local distance = math.sqrt(math.max(tonumber(entity.Distance) or 0, 0));
                    local name = distance >= name_distance and party:GetMemberName(i) or nil;
                    local hp_percent = tonumber(party:GetMemberHPPercent(i)) or 100;
                    local low_hp = hp_percent > 0 and hp_percent <= low_hp_threshold;
                    local should_pulse = low_hp and low_hp_flash;
                    -- Entity status 33 is the FFXI healing/resting state entered with /heal.
                    local resting = show_resting and tonumber(entity_manager:GetStatus(index)) == 33;
                    local cached = status_cache[i] or { debuffs = {}, buffs = {} };
                    local debuffs = show_debuffs and cached.debuffs or {};
                    local buffs = show_buffs and cached.buffs or {};
                    local tp_value = show_tp_ready and (tonumber(party:GetMemberTP(i)) or 0) or nil;
                    draw_marker(draw, sx, sy, name, low_hp, should_pulse, resting, debuffs, buffs, tp_value);
                end
            end
        end
    end
end);
