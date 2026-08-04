addon.name    = 'partybeacons';
addon.author  = 'troyBORG';
addon.version = '2.4.0';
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
    warning_hp_threshold = 50,
    low_hp_flash = true,
    show_resting = true,
    show_debuffs = true,
    show_buffs = true,
    show_songs = false,
    show_tp_ready = true,
    show_shadows = true,
    show_weakness = true,
    show_ko = true,
    show_target = true,
    max_distance = 50.0,
    fade_distance = true,
    opacity = 100,
    autoscale = true,
    marker_color = 0xC8FF00F0,
    resting_color = 0xC8FFD85A,
    ko_color = 0xE8404040,
    target_color = 0xF040D0FF,
    weakness_color = 0xE8A59696,
};
local config = settings.load(defaults);

local enabled = config.enabled;
local show_names = config.show_names;
local marker_scale = config.marker_scale;
local marker_height = config.marker_height;
local name_scale = config.name_scale;
local name_distance = config.name_distance;
local low_hp_threshold = config.low_hp_threshold;
local warning_hp_threshold = tonumber(config.warning_hp_threshold) or defaults.warning_hp_threshold;
local low_hp_flash = config.low_hp_flash;
local show_resting = config.show_resting;
local show_debuffs = config.show_debuffs;
local show_buffs = config.show_buffs;
local show_songs = config.show_songs == true;
local show_tp_ready = config.show_tp_ready;
local show_shadows = config.show_shadows ~= false;
local show_weakness = config.show_weakness ~= false;
local show_ko = config.show_ko ~= false;
local show_target = config.show_target ~= false;
local max_distance = tonumber(config.max_distance) or defaults.max_distance;
local fade_distance = config.fade_distance ~= false;
local opacity = tonumber(config.opacity) or defaults.opacity;
local autoscale = config.autoscale ~= false;
local resting_color = config.resting_color;
local marker_color = config.marker_color;
local ko_color = config.ko_color or defaults.ko_color;
local target_color = config.target_color or defaults.target_color;
local weakness_color = config.weakness_color or defaults.weakness_color;
local config_open = T{ false };
local test_mode = false;

local function sync_settings(save)
    config.enabled = enabled;
    config.show_names = show_names;
    config.marker_scale = marker_scale;
    config.marker_height = marker_height;
    config.name_scale = name_scale;
    config.name_distance = name_distance;
    config.low_hp_threshold = low_hp_threshold;
    config.warning_hp_threshold = warning_hp_threshold;
    config.low_hp_flash = low_hp_flash;
    config.show_resting = show_resting;
    config.show_debuffs = show_debuffs;
    config.show_buffs = show_buffs;
    config.show_songs = show_songs;
    config.show_tp_ready = show_tp_ready;
    config.show_shadows = show_shadows;
    config.show_weakness = show_weakness;
    config.show_ko = show_ko;
    config.show_target = show_target;
    config.max_distance = max_distance;
    config.fade_distance = fade_distance;
    config.opacity = opacity;
    config.autoscale = autoscale;
    config.marker_color = marker_color;
    config.resting_color = resting_color;
    config.ko_color = ko_color;
    config.target_color = target_color;
    config.weakness_color = weakness_color;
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
    warning_hp_threshold = tonumber(config.warning_hp_threshold) or defaults.warning_hp_threshold;
    low_hp_flash = config.low_hp_flash;
    show_resting = config.show_resting;
    show_debuffs = config.show_debuffs;
    show_buffs = config.show_buffs;
    show_songs = config.show_songs == true;
    show_tp_ready = config.show_tp_ready;
    show_shadows = config.show_shadows ~= false;
    show_weakness = config.show_weakness ~= false;
    show_ko = config.show_ko ~= false;
    show_target = config.show_target ~= false;
    max_distance = tonumber(config.max_distance) or defaults.max_distance;
    fade_distance = config.fade_distance ~= false;
    opacity = tonumber(config.opacity) or defaults.opacity;
    autoscale = config.autoscale ~= false;
    marker_color = config.marker_color;
    resting_color = config.resting_color;
    ko_color = config.ko_color or defaults.ko_color;
    target_color = config.target_color or defaults.target_color;
    weakness_color = config.weakness_color or defaults.weakness_color;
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
local debuff_priority = { 15, 2, 7, 6, 4, 5, 3, 9, 8, 13, 11, 12, 147, 149, 148, 150, 174, 175, 128, 129, 130, 131, 132, 133 };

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

-- Enhancing-song status families. Labels describe effects, not spell names.
local tracked_songs = {
    [195]={label='HP REGEN',color=0xD858C878}, [196]={label='MP REGEN',color=0xD8E8A848},
    [197]={label='DEF UP',color=0xD8D09068}, [198]={label='ATK UP',color=0xD85068E8},
    [199]={label='ACC UP',color=0xD858B8E8}, [200]={label='RACC UP',color=0xD868C8E8},
    [201]={label='EVA UP',color=0xD868D090}, [202]={label='VS SLEEP',color=0xD8D8B878},
    [203]={label='VS POISON',color=0xD878C878}, [204]={label='VS PARA',color=0xD89878D8},
    [205]={label='VS BLIND',color=0xD88868B8}, [206]={label='VS SIL',color=0xD8B078D8},
    [207]={label='VS STONE',color=0xD8A89888}, [208]={label='VS VIRUS',color=0xD878B898},
    [209]={label='VS CURSE',color=0xD89868A8}, [210]={label='VS BIND',color=0xD868A8C8},
    [211]={label='VS WEIGHT',color=0xD87898B8}, [212]={label='VS CHARM',color=0xD8B878B8},
    [213]={label='VS AMNESIA',color=0xD8A888C8}, [214]={label='HASTE',color=0xD868D8D8},
    [215]={label='STAT UP',color=0xD8D8A868}, [216]={label='ELEM RES',color=0xD888B8D8},
    [218]={label='RERAISE',color=0xD8E0D8A0}, [219]={label='MOVE UP',color=0xD878D0B0},
    [220]={label='ENMITY UP',color=0xD85878D8}, [221]={label='ENMITY DN',color=0xD88878B8},
    [222]={label='DMG GUARD',color=0xD8B8B8D8},
};

-- Utsusemi's status ID changes as shadows are consumed.
local shadow_counts = { [66]='1', [444]='2', [445]='3', [446]='4+' };
local WEAKNESS_STATUS_ID = 1;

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

local function get_member_statuses(party, member_index)
    local server_id = party:GetMemberServerId(member_index);
    local status_index = nil;
    for i = 0, 4 do
        if tonumber(party:GetStatusIconsServerId(i)) == tonumber(server_id) then
            status_index = i;
            break;
        end
    end
    if status_index == nil then return {}, {}, {}, nil, false; end

    local icons_lo = party:GetStatusIcons(status_index);
    local icons_hi = party:GetStatusIconsBitMask(status_index);
    -- Split the 64-bit two-bit mask without lossy Lua-number division.
    local mask64 = ffi.new('uint64_t[1]', icons_hi);
    local mask32 = ffi.cast('uint32_t*', mask64);
    local lower_mask = tonumber(mask32[0]);
    local upper_mask = tonumber(mask32[1]);
    local present = {};
    local songs = {};
    for b = 0, 31 do
        local source = b < 16 and lower_mask or upper_mask;
        local shift = 2 * (b < 16 and b or (b - 16));
        local high_bits = bit.lshift(bit.band(bit.rshift(source, shift), 3), 8);
        local id = tonumber(icons_lo[b + 1]) + high_bits;
        if tracked_songs[id] ~= nil and #songs < 2 then table.insert(songs, tracked_songs[id]); end
        if removable_debuffs[id] ~= nil or tracked_buffs[id] ~= nil or tracked_songs[id] ~= nil or shadow_counts[id] ~= nil or id == WEAKNESS_STATUS_ID then
            present[id] = true;
        end
    end

    local debuffs = {};
    for _, id in ipairs(debuff_priority) do
        if present[id] then table.insert(debuffs, removable_debuffs[id]); end
    end
    local buffs = {};
    for _, id in ipairs(buff_priority) do
        if present[id] then table.insert(buffs, tracked_buffs[id]); end
    end
    local shadow_count = nil;
    for _, id in ipairs({ 446, 445, 444, 66 }) do
        if present[id] then shadow_count = shadow_counts[id]; break; end
    end
    return debuffs, buffs, songs, shadow_count, present[WEAKNESS_STATUS_ID] == true;
end

-- Party target indices can remain stale when a member zones. The client may
-- reuse that index for an unrelated local entity, so never trust the index
-- without also matching the entity's server id to the party slot.
local function entity_matches_party_member(party, member_index, entity)
    if entity == nil or entity.ActorPointer == 0 then return false; end

    local member_server_id = tonumber(party:GetMemberServerId(member_index)) or 0;
    local entity_server_id = tonumber(entity.ServerId) or 0;
    return member_server_id ~= 0 and entity_server_id == member_server_id;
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

local function apply_alpha(color, factor)
    local original = bit.band(bit.rshift(color, 24), 0xFF);
    local alpha = math.max(0, math.min(255, math.floor(original * factor)));
    return bit.bor(bit.band(color, 0x00FFFFFF), bit.lshift(alpha, 24));
end

local function text_width(text, font_size)
    local ok, width = pcall(function() return imgui.CalcTextSize(text); end);
    if ok and type(width) == 'number' then
        return width * (font_size / math.max(imgui.GetFontSize(), 1));
    end
    return #text * font_size * 0.55;
end

local function draw_badge(draw, font, label, x, y, font_size, color, alpha_factor, pulse_border)
    local width = text_width(label, font_size) + 10;
    local fill = apply_alpha(color, alpha_factor);
    local border = pulse_border and apply_alpha(0xFFFFE0FF, alpha_factor) or apply_alpha(0xD0000000, alpha_factor);
    draw:AddRectFilled({x, y}, {x + width, y + font_size + 7}, border, 4);
    draw:AddRectFilled({x + 1, y + 1}, {x + width - 1, y + font_size + 6}, fill, 3);
    draw:AddText(font, font_size, {x + 5, y + 3}, apply_alpha(0xFFFFFFFF, alpha_factor), label, 0, nil);
    return width;
end

local function draw_song_badge(draw, font, slot, effect, x, y, font_size, color, alpha_factor)
    local label = ('%d  %s'):fmt(slot, effect);
    local icon_width = font_size * 0.78;
    local width = icon_width + text_width(label, font_size) + 13;
    local fill = apply_alpha(color, alpha_factor);
    local border = apply_alpha(0xD0000000, alpha_factor);
    draw:AddRectFilled({x, y}, {x + width, y + font_size + 7}, border, 4);
    draw:AddRectFilled({x + 1, y + 1}, {x + width - 1, y + font_size + 6}, fill, 3);

    -- Draw the note directly so Ashita's raster font cannot replace it with '?'.
    local note = apply_alpha(0xFFFFFFFF, alpha_factor);
    local stem_x = x + 6 + icon_width * 0.58;
    local stem_top = y + 4;
    local stem_bottom = y + font_size * 0.77;
    local thickness = math.max(1.5, font_size * 0.10);
    draw:AddLine({stem_x, stem_top}, {stem_x, stem_bottom}, note, thickness);
    draw:AddLine({stem_x, stem_top}, {stem_x + icon_width * 0.34, stem_top + font_size * 0.12}, note, thickness);
    draw:AddCircleFilled({stem_x - font_size * 0.14, stem_bottom}, font_size * 0.18, note, 12);
    draw:AddText(font, font_size, {x + icon_width + 8, y + 3}, note, label, 0, nil);
    return width;
end

local function draw_marker(draw, x, y, name, low_hp, warning_hp, should_pulse, resting, ko, targeted, weakened, shadow_count, debuffs, buffs, songs, tp_value, render_scale, alpha_factor)
    local pulse_speed = ko and 3.2 or (warning_hp and 3.4 or 7.0);
    local pulse = (should_pulse or ko) and ((math.sin(os.clock() * pulse_speed) + 1.0) * 0.5) or 0;
    local rest_bob = resting and not low_hp and not warning_hp and not ko and math.sin(os.clock() * 2.5) * 3.0 * render_scale or 0;
    y = y + rest_bob;
    local pulse_amount = (ko or warning_hp) and 0.12 or 0.28;
    local s = 10 * marker_scale * render_scale * (1.0 + pulse * pulse_amount);
    local outline = apply_alpha(0xE0000000, alpha_factor);
    local color = weakened and weakness_color or (resting and resting_color or marker_color);
    if low_hp then
        local channel = should_pulse and math.floor(64 + pulse * 191) or 64;
        local alpha = should_pulse and math.floor(180 + pulse * 75) or 220;
        color = bit.bor(bit.lshift(alpha, 24), bit.lshift(channel, 16), bit.lshift(channel, 8), 255);
    elseif warning_hp then
        local green = should_pulse and math.floor(118 + pulse * 52) or 144;
        local blue = should_pulse and math.floor(24 + pulse * 28) or 32;
        local alpha = should_pulse and math.floor(190 + pulse * 45) or 220;
        color = bit.bor(bit.lshift(alpha, 24), bit.lshift(blue, 16), bit.lshift(green, 8), 255);
    end
    if ko then color = ko_color; end
    color = apply_alpha(color, alpha_factor);

    if targeted then
        local ring = apply_alpha(target_color, alpha_factor * (0.75 + pulse * 0.25));
        draw:AddCircle({x, y - s * 1.18}, s * 1.45, ring, 28, math.max(2, 2.5 * render_scale));
    end

    draw:AddTriangleFilled({x, y}, {x-s, y-s*1.45}, {x+s, y-s*1.45}, outline);
    draw:AddTriangleFilled({x, y-2}, {x-s+2, y-s*1.45+2}, {x+s-2, y-s*1.45+2}, color);
    draw:AddCircleFilled({x, y-s*1.75}, s*0.42, outline, 16);
    draw:AddCircleFilled({x, y-s*1.75}, s*0.30, color, 16);

    local font = imgui.GetFont();
    if ko then
        local fsize = imgui.GetFontSize() * 1.12 * render_scale;
        local label = 'KO';
        local width = text_width(label, fsize) + 14;
        local bx, by = x - width * 0.5, y - s * 1.18;
        draw_badge(draw, font, label, bx, by, fsize, ko_color, alpha_factor, true);
    else
        if shadow_count ~= nil then
            local usize = imgui.GetFontSize() * 0.82 * render_scale;
            local label = 'UTSU ' .. shadow_count;
            local width = text_width(label, usize) + 11;
            local ux, uy = x - width * 0.5, y - s * 1.18;
            draw_badge(draw, font, label, ux, uy, usize, 0xE8F0B440, alpha_factor, false);
        end
        if debuffs ~= nil and #debuffs > 0 then
            local badge_size = imgui.GetFontSize() * 0.90 * render_scale;
            local by = y - s * 1.15;
            for i, debuff in ipairs(debuffs) do
                if i > 4 then break; end
                local doom = debuff.label == 'DOOM';
                local badge_color = debuff.color;
                if doom then
                    local glow = (math.sin(os.clock() * 6.0) + 1.0) * 0.5;
                    badge_color = bit.bor(bit.band(debuff.color, 0x00FFFFFF), bit.lshift(math.floor(190 + glow * 65), 24));
                end
                local bx = x + s * 1.25;
                draw_badge(draw, font, debuff.label, bx, by, badge_size, badge_color, alpha_factor, doom);
                by = by + badge_size + 10 * render_scale;
            end
        end
        if buffs ~= nil and #buffs > 0 then
            local badge_size = imgui.GetFontSize() * 0.82 * render_scale;
            local by = y - s * 1.15;
            for i, buff in ipairs(buffs) do
                if i > 6 then break; end
                local width = text_width(buff.label, badge_size) + 9;
                local bx = x - s * 1.25 - width;
                draw_badge(draw, font, buff.label, bx, by, badge_size, buff.color, alpha_factor, false);
                by = by + badge_size + 9 * render_scale;
            end
        end
        if songs ~= nil and #songs > 0 then
            local badge_size = imgui.GetFontSize() * 0.86 * render_scale;
            local by = y + s * 0.35;
            for i, song in ipairs(songs) do
                if i > 2 then break; end
                local label = ('%d  %s'):fmt(i, song.label);
                local width = badge_size * 0.78 + text_width(label, badge_size) + 13;
                draw_song_badge(draw, font, i, song.label, x - s * 1.25 - width, by, badge_size, song.color, alpha_factor);
                by = by + badge_size + 9 * render_scale;
            end
        end
        if tp_value ~= nil and tp_value >= 1000 then
            local tsize = imgui.GetFontSize() * 0.805 * render_scale;
            local label = ('TP %d%%'):fmt(math.floor(tp_value / 10));
            local width = text_width(label, tsize) + 11;
            local tx, ty = x - width * 0.5, y + s * 0.35;
            draw_badge(draw, font, label, tx, ty, tsize, tp_color(tp_value), alpha_factor, false);
        end
    end
    if show_names and name ~= nil and #name > 0 then
        local font_size = imgui.GetFontSize() * name_scale * render_scale;
        local tx = x - text_width(name, font_size) * 0.5;
        local ty = y - s * 3.35 - font_size;
        draw:AddText(font, font_size, {tx + 2, ty + 2}, apply_alpha(0xD0000000, alpha_factor), name, 0, nil);
        draw:AddText(font, font_size, {tx, ty}, apply_alpha(0xFFFFFFFF, alpha_factor), name, 0, nil);
    end
end

local function u32_to_rgba(color)
    return T{
        bit.band(color, 0xFF) / 255,
        bit.band(bit.rshift(color, 8), 0xFF) / 255,
        bit.band(bit.rshift(color, 16), 0xFF) / 255,
        bit.band(bit.rshift(color, 24), 0xFF) / 255,
    };
end

local function rgba_to_u32(color)
    local r = math.floor(math.max(0, math.min(1, color[1])) * 255 + 0.5);
    local g = math.floor(math.max(0, math.min(1, color[2])) * 255 + 0.5);
    local b = math.floor(math.max(0, math.min(1, color[3])) * 255 + 0.5);
    local a = math.floor(math.max(0, math.min(1, color[4])) * 255 + 0.5);
    return bit.bor(r, bit.lshift(g, 8), bit.lshift(b, 16), bit.lshift(a, 24));
end

local function draw_config_window()
    if not config_open[1] then return; end
    imgui.SetNextWindowSize({ 470, 590 }, ImGuiCond_FirstUseEver);
    if imgui.Begin('PartyBeacons Configuration', config_open) then
        local changed = false;
        local function toggle(label, value, setter)
            local holder = T{ value };
            if imgui.Checkbox(label, holder) then setter(holder[1]); changed = true; end
        end
        local function slider_float(label, value, minimum, maximum, setter)
            local holder = T{ value };
            if imgui.SliderFloat(label, holder, minimum, maximum, '%.2f') then setter(holder[1]); changed = true; end
        end
        local function slider_int(label, value, minimum, maximum, setter)
            local holder = T{ value };
            if imgui.SliderInt(label, holder, minimum, maximum) then setter(holder[1]); changed = true; end
        end

        toggle('Enabled', enabled, function(v) enabled = v; end);
        toggle('Show names', show_names, function(v) show_names = v; end);
        toggle('Show KO marker', show_ko, function(v) show_ko = v; end);
        toggle('Highlight targeted member', show_target, function(v) show_target = v; end);
        toggle('Show resting state', show_resting, function(v) show_resting = v; end);
        toggle('Show debuffs', show_debuffs, function(v) show_debuffs = v; end);
        toggle('Show maintenance buffs', show_buffs, function(v) show_buffs = v; end);
        toggle('Show Bard song slots', show_songs, function(v) show_songs = v; end);
        toggle('Show TP readiness', show_tp_ready, function(v) show_tp_ready = v; end);
        toggle('Show Utsusemi shadow count', show_shadows, function(v) show_shadows = v; end);
        toggle('Show death weakness color', show_weakness, function(v) show_weakness = v; end);
        toggle('HP warning pulses', low_hp_flash, function(v) low_hp_flash = v; end);
        toggle('Fade near max distance', fade_distance, function(v) fade_distance = v; end);
        toggle('Resolution-aware scaling', autoscale, function(v) autoscale = v; end);
        imgui.Separator();
        slider_float('Marker size', marker_scale, 0.5, 3.0, function(v) marker_scale = v; end);
        slider_float('Marker height', marker_height, 0.0, 10.0, function(v) marker_height = v; end);
        slider_float('Name size', name_scale, 0.75, 3.0, function(v) name_scale = v; end);
        slider_float('Name distance', name_distance, 0.0, 50.0, function(v) name_distance = v; end);
        slider_float('Maximum distance', max_distance, 1.0, 100.0, function(v) max_distance = v; end);
        slider_int('Low HP percent', low_hp_threshold, 1, 100, function(v) low_hp_threshold = v; end);
        slider_int('Orange HP percent', warning_hp_threshold, 1, 100, function(v) warning_hp_threshold = v; end);
        slider_int('Opacity percent', opacity, 10, 100, function(v) opacity = v; end);
        imgui.Separator();

        local marker = u32_to_rgba(marker_color);
        if imgui.ColorEdit4('Marker color', marker) then marker_color = rgba_to_u32(marker); changed = true; end
        local rest = u32_to_rgba(resting_color);
        if imgui.ColorEdit4('Resting color', rest) then resting_color = rgba_to_u32(rest); changed = true; end
        local ko = u32_to_rgba(ko_color);
        if imgui.ColorEdit4('KO color', ko) then ko_color = rgba_to_u32(ko); changed = true; end
        local target = u32_to_rgba(target_color);
        if imgui.ColorEdit4('Target highlight', target) then target_color = rgba_to_u32(target); changed = true; end
        local weak = u32_to_rgba(weakness_color);
        if imgui.ColorEdit4('Weakness color', weak) then weakness_color = rgba_to_u32(weak); changed = true; end

        if imgui.Button('Reset defaults') then
            settings.reset();
            settings.reload();
            changed = false;
        end
        imgui.SameLine();
        if imgui.Button('Save now') then sync_settings(true); end
        if changed then sync_settings(true); end
    end
    imgui.End();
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

local function parse_color(args)
    local r, g, b = tonumber(args[3]), tonumber(args[4]), tonumber(args[5]);
    if r == nil or g == nil or b == nil or r < 0 or r > 255 or g < 0 or g > 255 or b < 0 or b > 255 then return nil; end
    return bit.bor(math.floor(r), bit.lshift(math.floor(g), 8), bit.lshift(math.floor(b), 16), bit.lshift(255, 24));
end

local function print_status()
    report(('Enabled: %s | Names: %s | Size: %.2f | Height: %.2f | Name size: %.2f | Name distance: %.1f'):fmt(
        state_word(enabled), state_word(show_names), marker_scale, marker_height, name_scale, name_distance));
    report(('Red HP: %d%% | Orange HP: %d%% | Pulses: %s | Resting: %s | Debuffs: %s | Buffs: %s | Songs: %s | TP: %s'):fmt(
        low_hp_threshold, warning_hp_threshold, state_word(low_hp_flash), state_word(show_resting), state_word(show_debuffs), state_word(show_buffs), state_word(show_songs), state_word(show_tp_ready)));
    report(('KO: %s | Target: %s | Max distance: %.1f | Fade: %s | Opacity: %d%% | Autoscale: %s'):fmt(
        state_word(show_ko), state_word(show_target), max_distance, state_word(fade_distance), opacity, state_word(autoscale)));
    report(('Shadows: %s | Weakness color: %s'):fmt(state_word(show_shadows), state_word(show_weakness)));
    report('Visual test gallery: ' .. state_word(test_mode));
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
    elseif cmd == 'names' or cmd == 'flash' or cmd == 'resting' or cmd == 'debuffs' or cmd == 'buffs' or cmd == 'songs' or cmd == 'tp' or cmd == 'shadows' or cmd == 'weakness' or cmd == 'ko' or cmd == 'target' or cmd == 'fade' or cmd == 'autoscale' then
        local current = ({ names=show_names, flash=low_hp_flash, resting=show_resting, debuffs=show_debuffs, buffs=show_buffs, songs=show_songs, tp=show_tp_ready, shadows=show_shadows, weakness=show_weakness, ko=show_ko, target=show_target, fade=fade_distance, autoscale=autoscale })[cmd];
        local value = parse_toggle(args, current);
        if value == nil then report('Invalid value. Use on, off, or toggle.'); return; end
        if cmd == 'names' then show_names = value;
        elseif cmd == 'flash' then low_hp_flash = value;
        elseif cmd == 'resting' then show_resting = value;
        elseif cmd == 'debuffs' then show_debuffs = value;
        elseif cmd == 'buffs' then show_buffs = value;
        elseif cmd == 'songs' then show_songs = value;
        elseif cmd == 'tp' then show_tp_ready = value;
        elseif cmd == 'shadows' then show_shadows = value;
        elseif cmd == 'weakness' then show_weakness = value;
        elseif cmd == 'ko' then show_ko = value;
        elseif cmd == 'target' then show_target = value;
        elseif cmd == 'fade' then fade_distance = value;
        elseif cmd == 'autoscale' then autoscale = value; end
        changed = true; report(cmd:ucfirst() .. ': ' .. state_word(value));
    elseif cmd == 'size' or cmd == 'height' or cmd == 'namesize' or cmd == 'namedistance' or cmd == 'lowhp' or cmd == 'orangehp' or cmd == 'maxdistance' or cmd == 'opacity' then
        local ranges = { size={0.5,3.0}, height={0.0,10.0}, namesize={0.75,3.0}, namedistance={0.0,50.0}, lowhp={1,100}, orangehp={1,100}, maxdistance={1,100}, opacity={10,100} };
        local range = ranges[cmd];
        local value = parse_number(args, range[1], range[2]);
        if value == nil then report(('Invalid %s. Expected a number from %g to %g.'):fmt(cmd, range[1], range[2])); return; end
        if cmd == 'size' then marker_scale = value;
        elseif cmd == 'height' then marker_height = value;
        elseif cmd == 'namesize' then name_scale = value;
        elseif cmd == 'namedistance' then name_distance = value;
        elseif cmd == 'lowhp' then low_hp_threshold = value;
        elseif cmd == 'orangehp' then warning_hp_threshold = value;
        elseif cmd == 'maxdistance' then max_distance = value;
        elseif cmd == 'opacity' then opacity = value; end
        changed = true; report(('%s: %g%s'):fmt(cmd:ucfirst(), value, (cmd == 'lowhp' or cmd == 'orangehp' or cmd == 'opacity') and '%' or ''));
    elseif cmd == 'color' or cmd == 'restcolor' or cmd == 'kocolor' or cmd == 'targetcolor' or cmd == 'weakcolor' then
        local value = parse_color(args);
        if value == nil then report(('Usage: /pb %s <R 0-255> <G 0-255> <B 0-255>'):fmt(cmd)); return; end
        if cmd == 'color' then marker_color = value;
        elseif cmd == 'restcolor' then resting_color = value;
        elseif cmd == 'kocolor' then ko_color = value;
        elseif cmd == 'targetcolor' then target_color = value;
        elseif cmd == 'weakcolor' then weakness_color = value; end
        changed = true; report(cmd:ucfirst() .. ' updated.');
    elseif cmd == 'config' then
        config_open[1] = not config_open[1]; report('Configuration window: ' .. state_word(config_open[1])); return;
    elseif cmd == 'test' then
        local value = parse_toggle(args, test_mode);
        if value == nil then report('Invalid value. Use /pb test on, off, or toggle.'); return; end
        test_mode = value; report('Visual test gallery: ' .. state_word(test_mode)); return;
    elseif cmd == 'reload' then
        settings.reload(); report('Settings reloaded from disk.'); return;
    elseif cmd == 'status' then
        print_status(); return;
    elseif cmd == 'reset' then
        settings.reset();
        settings.reload();
        report('Settings restored to defaults.');
        print_status(); return;
    elseif cmd == 'help' then
        report('/pb [on|off|toggle|config|test|status|reload|reset]');
        report('/pb [names|flash|resting|debuffs|buffs|songs|tp|shadows|weakness|ko|target|fade|autoscale] [on|off|toggle]');
        report('/pb size 0.5-3 | height 0-10 | namesize 0.75-3 | namedistance 0-50');
        report('/pb lowhp 1-100 | orangehp 1-100 | maxdistance 1-100 | opacity 10-100');
        report('/pb [color|restcolor|kocolor|targetcolor|weakcolor] <R> <G> <B>');
        return;
    else
        report('Unknown command: ' .. cmd .. '. Use /pb help.'); return;
    end

    if changed then sync_settings(true); end
end);

local status_cache = {};
local last_status_update = 0;
local status_update_interval = 0.25;

-- Rendered actor-origin offsets verified against the HorizonXI/Ashita build used for v2.2.x.
local ACTOR_POS_X_OFFSET = 0x678;
local ACTOR_POS_Y_OFFSET = 0x680;
local ACTOR_POS_Z_OFFSET = 0x67C;
local position_warning_reported = false;

local function finite_coordinate(value)
    return type(value) == 'number' and value == value and math.abs(value) < 100000;
end

local function read_member_position(entity)
    local actor = tonumber(entity.ActorPointer) or 0;
    if actor ~= 0 then
        local ok, x, y, z = pcall(function()
            return ashita.memory.read_float(actor + ACTOR_POS_X_OFFSET),
                   ashita.memory.read_float(actor + ACTOR_POS_Y_OFFSET),
                   ashita.memory.read_float(actor + ACTOR_POS_Z_OFFSET);
        end);
        if ok and finite_coordinate(x) and finite_coordinate(y) and finite_coordinate(z) then
            position_warning_reported = false;
            return x, y, z;
        end
    end

    -- Safe fallback to the entity manager's local position if actor offsets become stale.
    local ok, x, y, z = pcall(function()
        local pos = entity.Movement.LocalPosition;
        -- position_t is laid out and named X, Z, Y; preserve the actor-offset order.
        return tonumber(pos.X), tonumber(pos.Z), tonumber(pos.Y);
    end);
    if ok and finite_coordinate(x) and finite_coordinate(y) and finite_coordinate(z) then
        if not position_warning_reported then
            report('Actor-position offsets were invalid; using the entity-position fallback.');
            position_warning_reported = true;
        end
        return x, y, z;
    end

    if not position_warning_reported then
        report('Could not read safe party-member coordinates; affected markers are skipped.');
        position_warning_reported = true;
    end
    return nil;
end

local function draw_test_gallery(draw, viewport, render_scale)
    local step = math.min(170 * render_scale, viewport.Width / 8.6);
    local start_x = viewport.Width * 0.5 - step * 3.5;
    local y = math.max(190 * render_scale, viewport.Height * 0.24);
    local alpha_factor = opacity / 100;
    local urgent = { removable_debuffs[15], removable_debuffs[2] };
    local maintenance = { tracked_buffs[33], tracked_buffs[40] };
    local song_pair = { tracked_songs[198], tracked_songs[199] };

    draw_marker(draw, start_x, y, 'NORMAL', false, false, false, false, false, false, false, nil,
        {}, maintenance, show_songs and song_pair or {}, 1250, render_scale, alpha_factor);
    draw_marker(draw, start_x + step, y, 'TARGET', false, false, false, false, false, true, false, nil,
        {}, {}, show_songs and { tracked_songs[196], tracked_songs[214] } or {}, 2000, render_scale, alpha_factor);
    draw_marker(draw, start_x + step * 2, y, 'RESTING', false, false, false, true, false, false, false, nil,
        {}, {}, {}, nil, render_scale, alpha_factor);
    draw_marker(draw, start_x + step * 3, y, 'ORANGE HP', false, true, true, false, false, false, false, nil,
        {}, {}, {}, nil, render_scale, alpha_factor);
    draw_marker(draw, start_x + step * 4, y, 'LOW HP', true, false, true, false, false, false, false, nil,
        urgent, {}, {}, nil, render_scale, alpha_factor);
    draw_marker(draw, start_x + step * 5, y, 'WEAKNESS', false, false, false, false, false, false, true, nil,
        {}, {}, {}, nil, render_scale, alpha_factor);
    draw_marker(draw, start_x + step * 6, y, 'NIN SHADOWS', false, false, false, false, false, false, false, '3',
        {}, {}, {}, nil, render_scale, alpha_factor);
    draw_marker(draw, start_x + step * 7, y, 'KNOCKED OUT', false, false, false, false, true, false, false, nil,
        {}, {}, {}, nil, render_scale, alpha_factor);
end

ashita.events.register('d3d_present', 'partybeacons_present', function()
    draw_config_window();
    if not enabled and not test_mode then return; end
    local device = d3d8.get_device();
    if device == nil then return; end
    local rv, viewport = device:GetViewport();
    if rv ~= 0 or viewport == nil then return; end
    local render_scale = autoscale and math.max(0.75, math.min(2.0, viewport.Height / 1080)) or 1.0;
    local draw = imgui.GetForegroundDrawList();
    if test_mode then draw_test_gallery(draw, viewport, render_scale); end
    if not enabled then return; end
    local _, view = device:GetTransform(ffi.C.D3DTS_VIEW);
    local _, projection = device:GetTransform(ffi.C.D3DTS_PROJECTION);
    if view == nil or projection == nil then return; end
    local view_projection = matrix_multiply(view, projection);

    local party = AshitaCore:GetMemoryManager():GetParty();
    local now = os.clock();
    if now - last_status_update >= status_update_interval then
        for i = 1, 5 do
            if party:GetMemberIsActive(i) ~= 0 then
                local debuffs, buffs, songs, shadow_count, weakened = get_member_statuses(party, i);
                status_cache[i] = { debuffs = debuffs, buffs = buffs, songs = songs, shadow_count = shadow_count, weakened = weakened };
            else
                status_cache[i] = nil;
            end
        end
        last_status_update = now;
    end

    local entity_manager = AshitaCore:GetMemoryManager():GetEntity();
    local target_manager = AshitaCore:GetMemoryManager():GetTarget();
    local current_target_index = tonumber(target_manager:GetTargetIndex(0)) or 0;
    for i = 1, 5 do
        if party:GetMemberIsActive(i) ~= 0 then
            local index = tonumber(party:GetMemberTargetIndex(i)) or 0;
            local entity = index ~= 0 and GetEntity(index) or nil;
            if entity_matches_party_member(party, i, entity) then
                local distance = math.sqrt(math.max(tonumber(entity.Distance) or 0, 0));
                if distance <= max_distance then
                    local world_x, world_y, world_z = read_member_position(entity);
                    if world_x ~= nil then
                        local race_offset = race_height_offsets[tonumber(entity.Race) or 0] or 0;
                        local effective_height = marker_height + race_offset;
                        local sx, sy, depth = world_to_screen(world_x, world_y, world_z - effective_height, view_projection, viewport.Width, viewport.Height);
                        if sx ~= nil and depth >= 0 and depth <= 1 and sx >= 0 and sx <= viewport.Width and sy >= 0 and sy <= viewport.Height then
                            local name = distance >= name_distance and party:GetMemberName(i) or nil;
                            local hp_percent = tonumber(party:GetMemberHPPercent(i)) or 100;
                            local ko = show_ko and hp_percent == 0;
                            local low_hp = hp_percent > 0 and hp_percent <= low_hp_threshold;
                            local warning_hp = hp_percent > low_hp_threshold and hp_percent <= warning_hp_threshold;
                            local should_pulse = (low_hp or warning_hp) and low_hp_flash;
                            local resting = show_resting and not ko and tonumber(entity_manager:GetStatus(index)) == 33;
                            local targeted = show_target and index == current_target_index;
                            local cached = status_cache[i] or { debuffs = {}, buffs = {} };
                            local debuffs = show_debuffs and not ko and cached.debuffs or {};
                            local buffs = show_buffs and not ko and cached.buffs or {};
                            local songs = show_songs and not ko and cached.songs or {};
                            local tp_value = show_tp_ready and not ko and (tonumber(party:GetMemberTP(i)) or 0) or nil;
                            local shadow_count = show_shadows and not ko and cached.shadow_count or nil;
                            local weakened = show_weakness and not ko and cached.weakened == true;
                            local fade_factor = 1.0;
                            if fade_distance and max_distance > 0 then
                                local fade_start = max_distance * 0.70;
                                if distance > fade_start then
                                    fade_factor = math.max(0.15, 1.0 - ((distance - fade_start) / math.max(max_distance - fade_start, 0.01)) * 0.85);
                                end
                            end
                            local alpha_factor = (opacity / 100) * fade_factor;
                            draw_marker(draw, sx, sy, name, low_hp, warning_hp, should_pulse, resting, ko, targeted, weakened, shadow_count, debuffs, buffs, songs, tp_value, render_scale, alpha_factor);
                        end
                    end
                end
            end
        end
    end
end);

