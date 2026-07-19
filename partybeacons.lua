addon.name    = 'partybeacons';
addon.author  = 'Pennywise Ops';
addon.version = '2.2.1';
addon.desc    = 'Draws visible location markers above nearby party members.';

require('common');

local chat  = require('chat');
local d3d8  = require('d3d8');
local ffi   = require('ffi');
local imgui = require('imgui');

local enabled = true;
local show_names = true;
local marker_scale = 1.65;
local marker_height = 1.75;
local name_scale = 1.5;
local name_distance = 10.0;
local low_hp_threshold = 30;
local low_hp_flash = true;
local show_resting = true;
local show_debuffs = true;
local show_buffs = true;
local show_tp_ready = true;
local resting_color = 0xC8FFD85A; -- translucent cyan-blue (ABGR)

-- WHM-relevant removable effects, ordered by urgency. IDs are FFXI status IDs.
local removable_debuffs = {
    [2]  = { label = 'SLEEP', color = 0xE85A5AFF },
    [15] = { label = 'DOOM',  color = 0xE82020FF },
    [7]  = { label = 'STONE', color = 0xE87070FF },
    [6]  = { label = 'SIL',   color = 0xE8D060FF },
    [4]  = { label = 'PARA',  color = 0xE8FF70D0 },
    [5]  = { label = 'BLIND', color = 0xE85050B0 },
    [3]  = { label = 'POISON',color = 0xE850C050 },
    [9]  = { label = 'CURSE', color = 0xE88030A0 },
    [8]  = { label = 'VIRUS', color = 0xE840A0A0 },
    [13] = { label = 'SLOW',  color = 0xE840A0FF },
    [11] = { label = 'BIND',  color = 0xE8A08040 },
    [12] = { label = 'WEIGHT',color = 0xE8808080 },
    [128]= { label = 'BURN',  color = 0xE84070FF },
    [129]= { label = 'FROST', color = 0xE8FFB060 },
    [130]= { label = 'CHOKE', color = 0xE860C080 },
    [131]= { label = 'RASP',  color = 0xE85080B0 },
    [132]= { label = 'SHOCK', color = 0xE8D050E0 },
    [133]= { label = 'DROWN', color = 0xE8D09040 },
    [147]= { label = 'ATK-',  color = 0xE85070C0 },
    [148]= { label = 'ACC-',  color = 0xE85070C0 },
    [149]= { label = 'DEF-',  color = 0xE85070C0 },
    [150]= { label = 'EVA-',  color = 0xE85070C0 },
    [174]= { label = 'MATK-', color = 0xE85070C0 },
    [175]= { label = 'MDEF-', color = 0xE85070C0 },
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
-- ImGui colors are ABGR. Translucent neon magenta-purple (#F000FF, ~78% opacity).
local marker_color = 0xC8FF00F0;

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

local function world_to_screen(x, y, z, view, projection, width, height)
    -- FFXI exposes X/Z/Y relative to D3D's X/Y/Z axes.
    local m = matrix_multiply(view, projection);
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
    local present = {};
    for b = 0, 31 do
        local high_bits;
        if b < 16 then
            high_bits = bit.lshift(bit.band(bit.rshift(icons_hi, 2 * b), 3), 8);
        else
            local upper = math.floor(icons_hi / 0xFFFFFFFF);
            high_bits = bit.lshift(bit.band(bit.rshift(upper, 2 * (b - 16)), 3), 8);
        end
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

local function draw_marker(draw, x, y, name, low_hp, resting, debuffs, buffs, tp_value)
    local pulse = low_hp and ((math.sin(os.clock() * 7.0) + 1.0) * 0.5) or 0;
    local rest_bob = resting and not low_hp and math.sin(os.clock() * 2.5) * 3.0 or 0;
    y = y + rest_bob;
    local s = 10 * marker_scale * (1.0 + pulse * 0.28);
    local outline = 0xE0000000;
    -- Resting is cool cyan; urgent HP always overrides it with the alert pulse.
    local color = resting and resting_color or marker_color;
    if low_hp then
        local channel = math.floor(80 + pulse * 175);
        local alpha = math.floor(145 + pulse * 110);
        color = bit.bor(bit.lshift(alpha, 24), bit.lshift(255, 16), bit.lshift(channel, 8), 255);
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

ashita.events.register('command', 'partybeacons_command', function(e)
    local args = e.command:args();
    if #args == 0 or (args[1] ~= '/partybeacons' and args[1] ~= '/pb') then return; end
    e.blocked = true;
    local cmd = (#args >= 2 and args[2]:lower()) or 'toggle';
    if cmd == 'on' then enabled = true;
    elseif cmd == 'off' then enabled = false;
    elseif cmd == 'names' then
        local value = (#args >= 3 and args[3]:lower()) or 'toggle';
        if value == 'on' then show_names = true;
        elseif value == 'off' then show_names = false;
        else show_names = not show_names; end
    elseif cmd == 'size' and #args >= 3 then marker_scale = math.max(0.5, math.min(3.0, tonumber(args[3]) or 1.65));
    elseif cmd == 'height' and #args >= 3 then marker_height = math.max(0.0, math.min(10.0, tonumber(args[3]) or 1.75));
    elseif cmd == 'namesize' and #args >= 3 then name_scale = math.max(0.75, math.min(3.0, tonumber(args[3]) or 1.5));
    elseif cmd == 'namedistance' and #args >= 3 then name_distance = math.max(0.0, math.min(50.0, tonumber(args[3]) or 10.0));
    elseif cmd == 'lowhp' and #args >= 3 then low_hp_threshold = math.max(1, math.min(100, tonumber(args[3]) or 30));
    elseif cmd == 'flash' then
        local value = (#args >= 3 and args[3]:lower()) or 'toggle';
        if value == 'on' then low_hp_flash = true;
        elseif value == 'off' then low_hp_flash = false;
        else low_hp_flash = not low_hp_flash; end
    elseif cmd == 'resting' then
        local value = (#args >= 3 and args[3]:lower()) or 'toggle';
        if value == 'on' then show_resting = true;
        elseif value == 'off' then show_resting = false;
        else show_resting = not show_resting; end
    elseif cmd == 'debuffs' then
        local value = (#args >= 3 and args[3]:lower()) or 'toggle';
        if value == 'on' then show_debuffs = true;
        elseif value == 'off' then show_debuffs = false;
        else show_debuffs = not show_debuffs; end
    elseif cmd == 'buffs' then
        local value = (#args >= 3 and args[3]:lower()) or 'toggle';
        if value == 'on' then show_buffs = true;
        elseif value == 'off' then show_buffs = false;
        else show_buffs = not show_buffs; end
    elseif cmd == 'tp' then
        local value = (#args >= 3 and args[3]:lower()) or 'toggle';
        if value == 'on' then show_tp_ready = true;
        elseif value == 'off' then show_tp_ready = false;
        else show_tp_ready = not show_tp_ready; end
    elseif cmd == 'help' then
        print(chat.header(addon.name):append(chat.message('/pb [on|off|names|size|height|namesize|namedistance|lowhp|flash|resting|debuffs|buffs|tp on|off]')));
        return;
    else enabled = not enabled; end
    print(chat.header(addon.name):append(chat.message(enabled and 'Enabled.' or 'Disabled.')));
end);

ashita.events.register('d3d_present', 'partybeacons_present', function()
    if not enabled then return; end
    local device = d3d8.get_device();
    local rv, viewport = device:GetViewport();
    if rv ~= 0 or viewport == nil then return; end
    local _, view = device:GetTransform(ffi.C.D3DTS_VIEW);
    local _, projection = device:GetTransform(ffi.C.D3DTS_PROJECTION);
    if view == nil or projection == nil then return; end

    local party = AshitaCore:GetMemoryManager():GetParty();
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
                local sx, sy, depth = world_to_screen(world_x, world_y, world_z - effective_height, view, projection, viewport.Width, viewport.Height);
                if sx ~= nil and depth >= 0 and depth <= 1 and sx >= 0 and sx <= viewport.Width and sy >= 0 and sy <= viewport.Height then
                    local distance = math.sqrt(math.max(tonumber(entity.Distance) or 0, 0));
                    local name = distance >= name_distance and party:GetMemberName(i) or nil;
                    local hp_percent = tonumber(party:GetMemberHPPercent(i)) or 100;
                    local low_hp = low_hp_flash and hp_percent > 0 and hp_percent <= low_hp_threshold;
                    -- Entity status 33 is the FFXI healing/resting state entered with /heal.
                    local resting = show_resting and tonumber(entity_manager:GetStatus(index)) == 33;
                    local debuffs, buffs = get_member_debuffs(party, i);
                    if not show_debuffs then debuffs = {}; end
                    if not show_buffs then buffs = {}; end
                    local tp_value = show_tp_ready and (tonumber(party:GetMemberTP(i)) or 0) or nil;
                    draw_marker(draw, sx, sy, name, low_hp, resting, debuffs, buffs, tp_value);
                end
            end
        end
    end
end);
