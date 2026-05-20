-- itemlookup.lua
-- Records items added to the main inventory and lets you open a Google
-- site search for FFXI wiki only when you ask for it.
--
-- Commands:
--   //ic / //ic list [n]   Show recent acquired items in an overlay.
--   //ic 1                 Open the item numbered 1 in the last shown list.
--   //ic 1,2,5             Open multiple items from the last shown list.
--   //ic 2-5 / 8- / -5    Open ranges from the last shown list.
--   //ic last              Open the latest acquired item.
--   //ic copy 1            Copy the item name numbered 1 in the last shown list.
--   //ic copy 1,2,5        Copy multiple item names separated by newlines.
--   //ic copy 2-5          Copy a range of item names.
--   //ic copy last         Copy the latest acquired item name.
--   //ic cl                Hide the overlay.
--   //ic rt [on|off]       Toggle live-refresh mode while the overlay is visible; default off.
--   //ic autoclear [on|off]  Toggle whether overlay closes after open/copy; default on.
--   //ic ac [on|off]         Alias for autoclear.
--   //ic pos x y           Move overlay position and save it.
--   //ic enc fromsjis|utf8|sjis|en  Change item-name decoding if text is garbled.
--   //ic src auto|name|ja|jal|en  Change resource field used for item names.
--   //ic font msgothic|meiryo|<font>  Change overlay font.
--   //ic help              Show command help.
--
-- Place as: Windower4/addons/itemlookup/itemlookup.lua

_addon.name = 'itemlookup'
_addon.author = 'ChatGPT'
_addon.version = '0.2.5'
_addon.commands = {'itemlookup', 'ic'}

require('tables')
local res = require('resources')
local texts = require('texts')
local config = require('config')

local defaults = {
    history_limit = 50,
    display_limit = 10,
    max_display_limit = 20,
    search_prefix = 'site:wiki.ffo.jp ',
    realtime = false, -- When true, an already-open list refreshes as new items are acquired.
    autoclear = true, -- When true, close overlay after open/copy commands.
    display_encoding = 'utf8', -- fromsjis, utf8, sjis, or en. Default utf8 for Japanese item names in this environment.
    name_source = 'auto', -- auto, name, ja, jal, en
    box = {
        pos = {x = 1180, y = 260},
        text = {
            font = 'MS Gothic',
            size = 10,
            alpha = 255,
            red = 255,
            green = 255,
            blue = 255,
            stroke = {width = 2, alpha = 180, red = 0, green = 0, blue = 0},
        },
        bg = {
            visible = true,
            alpha = 150,
            red = 0,
            green = 0,
            blue = 0,
        },
        padding = 6,
        flags = {
            bold = false,
            draggable = true,
            right = false,
            bottom = false,
        },
    },
}

local settings = config.load(defaults)

local function normalize_bool(value, default_value)
    if value == nil then return default_value end
    if value == true or value == false then return value end
    local s = tostring(value):lower()
    if s == 'true' or s == 'on' or s == '1' or s == 'yes' then return true end
    if s == 'false' or s == 'off' or s == '0' or s == 'no' then return false end
    return default_value
end

settings.display_limit = 10
-- Always force a separating space between the site: operator and the item name.
-- Older saved settings may have search_prefix without a trailing space, which breaks Google results.
settings.search_prefix = 'site:wiki.ffo.jp '
settings.realtime = normalize_bool(settings.realtime, false)
settings.autoclear = normalize_bool(settings.autoclear, true)
if not settings.name_source then settings.name_source = 'auto' end
-- v0.1.5 defaults: prefer res.items[id].name first and use UTF-8 for item names in the texts overlay.
settings.display_encoding = settings.display_encoding or 'utf8'
settings.box.text.font = settings.box.text.font or 'MS Gothic'

local box = texts.new(settings.box)
box:hide()

local history = {}
local last_displayed = {}
local overlay_visible = false
local last_list_limit = nil

local function trim(s)
    return (tostring(s or ''):gsub('^%s+', ''):gsub('%s+$', ''))
end

local function clamp_number(n, default_value, min_value, max_value)
    n = tonumber(n) or default_value
    n = math.floor(n)
    if n < min_value then n = min_value end
    if n > max_value then n = max_value end
    return n
end

local function url_encode(str)
    str = tostring(str or '')
    str = str:gsub('\n', '\r\n')
    return (str:gsub('([^%w%-_%.~])', function(c)
        return string.format('%%%02X', string.byte(c))
    end))
end

local function first_nonempty(...)
    local vals = {...}
    for _, v in ipairs(vals) do
        if v ~= nil and tostring(v) ~= '' then
            return tostring(v)
        end
    end
    return nil
end

local function english_name(item)
    return first_nonempty(item.en, item.english, item.name, 'item_' .. tostring(item.id or 'unknown'))
end

local function selected_name(item)
    local src = settings.name_source or 'auto'

    if src == 'name' then
        return first_nonempty(item.name, item.ja, item.jal, item.en, item.english, 'item_' .. tostring(item.id or 'unknown'))
    elseif src == 'ja' then
        return first_nonempty(item.ja, item.jal, item.name, item.en, item.english, 'item_' .. tostring(item.id or 'unknown'))
    elseif src == 'jal' then
        return first_nonempty(item.jal, item.ja, item.name, item.en, item.english, 'item_' .. tostring(item.id or 'unknown'))
    elseif src == 'en' then
        return english_name(item)
    end

    -- In Japanese-client environments, res.items[id].name is often the same form that
    -- older simple itemclip addons used successfully.  Prefer it before ja/jal.
    return first_nonempty(item.name, item.ja, item.jal, item.en, item.english, 'item_' .. tostring(item.id or 'unknown'))
end

local function convert_name(name)
    name = tostring(name or '')

    -- In some Windower environments resource Japanese names arrive as Shift-JIS bytes.
    -- texts overlays expect a normal display string, so from_shift_jis is the missing case
    -- when both raw UTF-8 and to_shift_jis appear as square boxes.
    if settings.display_encoding == 'fromsjis' and windower.from_shift_jis then
        local ok, converted = pcall(windower.from_shift_jis, name)
        if ok and converted and converted ~= '' then return converted end
    elseif settings.display_encoding == 'sjis' and windower.to_shift_jis then
        local ok, converted = pcall(windower.to_shift_jis, name)
        if ok and converted and converted ~= '' then return converted end
    end

    return name
end

local function resolve_item_name(item)
    if settings.display_encoding == 'en' or settings.name_source == 'en' then
        return english_name(item)
    end

    return convert_name(selected_name(item))
end

local function rebuild_record_names(record)
    local item = res.items[record.id]
    if not item then return record end
    local name = resolve_item_name(item)
    record.search_name = name
    record.display = name
    return record
end

local function copy_record(record)
    return {
        id = record.id,
        search_name = record.search_name,
        display = record.display,
        count = record.count or 1,
        timestamp = record.timestamp,
    }
end

local function refresh_display_strings()
    for _, rec in ipairs(history) do
        rebuild_record_names(rec)
    end
    for _, rec in ipairs(last_displayed) do
        rebuild_record_names(rec)
    end
end

local show_list

local function push_history(id, count)
    local item = res.items[id]
    if not item then return end

    local name = resolve_item_name(item)
    local qty = tonumber(count) or 1
    if qty < 1 then qty = 1 end

    -- v0.2.4: Keep the history as a list of unique item types.
    -- If an item already exists in the recent list, remove the old entry and
    -- reinsert it as the newest item.  This matches the FFXI log feel without
    -- producing duplicated rows such as A B C D B; it becomes A C D B.
    -- Count is retained internally and incremented, but the list still has one
    -- row per item ID.
    local existing_count = 0
    for i = #history, 1, -1 do
        if history[i].id == id then
            existing_count = math.max(existing_count, tonumber(history[i].count) or 1)
            table.remove(history, i)
        end
    end

    table.insert(history, 1, {
        id = id,
        search_name = name,
        display = name,
        count = existing_count + qty,
        timestamp = os.time(),
    })

    while #history > settings.history_limit do
        table.remove(history)
    end

    if settings.realtime and overlay_visible then
        show_list(last_list_limit or settings.display_limit)
    end
end

local function google_url(record)
    local name = trim(record.search_name or record.display or '')
    local query = 'site:wiki.ffo.jp ' .. name
    return 'https://www.google.com/search?q=' .. url_encode(query)
end

local function show_overlay(text)
    box:text(text)
    box:show()
    overlay_visible = true
end

local function hide_overlay()
    box:hide()
    overlay_visible = false
end

local function make_line(i, record)
    local suffix = ''
    if record.count and record.count > 1 then
        suffix = ' x' .. tostring(record.count)
    end
    return string.format('[%d] %s%s', i, record.display or record.search_name, suffix)
end

local function show_help()
    -- Keep UI text ASCII-only to avoid Lua-file encoding issues.
    local lines = {
        '[Help]',
        '//ic list [n]  show recent items',
        '//ic 1 / 1,2 / 2-5 / 8- / -5  search',
        '//ic copy 1 / copy 1,2 / copy last',
        '//ic last  search latest item',
        '//ic cl    close overlay',
        '//ic pos x y  move overlay',
        '//ic help  show this help',
    }
    show_overlay(table.concat(lines, '\n'))
end

function show_list(limit)
    -- v0.2.3: Keep the *requested* display size separate from the number of
    -- items currently available.  Earlier versions saved the current item count
    -- as last_list_limit when history had fewer than 10 items; in realtime mode
    -- that could lock the list to 1 item forever.
    local requested_limit = clamp_number(limit, settings.display_limit, 1, settings.max_display_limit)
    last_list_limit = requested_limit

    if #history == 0 then
        show_overlay('Recent 0 / History 0\n\nNo item history yet.')
        last_displayed = {}
        return
    end

    local shown_count = math.min(requested_limit, #history)

    last_displayed = {}
    local header = (settings.realtime and '[RT] ' or '') .. string.format('Recent %d / History %d', shown_count, #history)
    local lines = {
        header,
        '',
    }

    -- FFXI adds newer obtained items below older ones in the message log.
    -- Keep the same feel: show the selected recent slice from old to new.
    local display_index = 1
    for i = shown_count, 1, -1 do
        local rec = copy_record(history[i])
        last_displayed[display_index] = rec
        table.insert(lines, make_line(display_index, rec))
        display_index = display_index + 1
    end

    table.insert(lines, '')
    table.insert(lines, '//ic 1-' .. tostring(shown_count) .. ' / 1,2,5 / 2-5: search')
    table.insert(lines, '//ic copy 1: copy / //ic cl: close')

    show_overlay(table.concat(lines, '\n'))
end

local function get_from_snapshot(index)
    index = tonumber(index)
    if not index then return nil end
    return last_displayed[index]
end

local function get_latest()
    return history[1]
end

local function add_index(result, seen, n)
    n = tonumber(n)
    if not n then return end
    n = math.floor(n)
    if n < 1 then return end
    if not seen[n] then
        table.insert(result, n)
        seen[n] = true
    end
end

local function parse_indices(text)
    text = trim(text or '')
    local result = {}
    local seen = {}

    if text == '' then return result end

    local max_index = #last_displayed
    if max_index < 1 then return result end

    -- Accept comma-separated numbers and ranges:
    --   1,2,5  -> 1, 2, 5
    --   2-5    -> 2, 3, 4, 5
    --   8-     -> 8 through the end of the last displayed list
    --   -5     -> 1 through 5
    -- These can be mixed, e.g. "1,3-5,8-".
    for token in text:gmatch('[^,]+') do
        token = trim(token):gsub('%s+', '')

        local start_s, end_s = token:match('^(%d*)%-(%d*)$')
        if start_s ~= nil then
            local start_n = tonumber(start_s)
            local end_n = tonumber(end_s)

            if not start_n then start_n = 1 end
            if not end_n then end_n = max_index end

            start_n = math.floor(start_n)
            end_n = math.floor(end_n)

            if start_n < 1 then start_n = 1 end
            if end_n > max_index then end_n = max_index end

            if start_n <= end_n then
                for i = start_n, end_n do
                    add_index(result, seen, i)
                end
            else
                -- If the user writes 5-2, keep a forgiving descending range.
                if start_n > max_index then start_n = max_index end
                if end_n < 1 then end_n = 1 end
                for i = start_n, end_n, -1 do
                    add_index(result, seen, i)
                end
            end
        else
            add_index(result, seen, token)
        end
    end

    return result
end

local function records_from_indices(text)
    local records = {}
    for _, idx in ipairs(parse_indices(text)) do
        local rec = get_from_snapshot(idx)
        if rec then
            table.insert(records, rec)
        end
    end
    return records
end

local function open_records(records)
    if not records or #records == 0 then
        show_overlay('ItemLookup\n\nNo target item. Run //ic list first.')
        return
    end

    if windower.open_url then
        for _, record in ipairs(records) do
            windower.open_url(google_url(record))
        end
        if settings.autoclear then
            hide_overlay()
        end
    else
        show_overlay('ItemLookup\n\nwindower.open_url is unavailable.\nUse //ic copy instead.')
    end
end

local function open_record(record)
    if not record then
        open_records({})
    else
        open_records({record})
    end
end

local function copy_names(records)
    if not records or #records == 0 then
        show_overlay('ItemLookup\n\nNo target item. Run //ic list first.')
        return
    end

    local names = {}
    for _, record in ipairs(records) do
        table.insert(names, record.search_name)
    end

    windower.copy_to_clipboard(table.concat(names, '\n'))
    if settings.autoclear then
        hide_overlay()
    end
end

local function copy_name(record)
    if not record then
        copy_names({})
    else
        copy_names({record})
    end
end

local function set_realtime(mode)
    mode = trim(mode or ''):lower()

    -- v0.2.2: //ic rt is a true toggle.
    -- Saved settings may contain strings like "false" from older versions, so normalize first.
    settings.realtime = normalize_bool(settings.realtime, false)

    if mode == '' or mode == 'toggle' or mode == 't' then
        settings.realtime = not settings.realtime
    elseif mode == 'on' or mode == 'true' or mode == '1' then
        settings.realtime = true
    elseif mode == 'off' or mode == 'false' or mode == '0' then
        settings.realtime = false
    else
        show_overlay('ItemLookup\n\nRealtime mode: ' .. (settings.realtime and 'on' or 'off') .. '\nUse: //ic rt / //ic rt on / //ic rt off')
        return
    end

    config.save(settings)
    if overlay_visible then
        show_list(last_list_limit or settings.display_limit)
    else
        show_overlay('ItemLookup\n\nRealtime mode: ' .. (settings.realtime and 'on' or 'off'))
    end
end


local function set_autoclear(mode)
    mode = trim(mode or ''):lower()
    settings.autoclear = normalize_bool(settings.autoclear, true)

    if mode == '' or mode == 'toggle' then
        settings.autoclear = not settings.autoclear
    elseif mode == 'on' or mode == 'true' or mode == '1' then
        settings.autoclear = true
    elseif mode == 'off' or mode == 'false' or mode == '0' then
        settings.autoclear = false
    else
        show_overlay('ItemLookup\n\nAutoclear: ' .. (settings.autoclear and 'on' or 'off') .. '\nUse: //ic autoclear on / off\nAlias: //ic ac on / off')
        return
    end

    config.save(settings)
    if overlay_visible then
        show_list(last_list_limit or settings.display_limit)
    else
        show_overlay('ItemLookup\n\nAutoclear: ' .. (settings.autoclear and 'on' or 'off'))
    end
end

local function set_position(x, y)
    x = tonumber(x)
    y = tonumber(y)

    if not x or not y then
        local px = settings.box.pos.x or 0
        local py = settings.box.pos.y or 0
        show_overlay(string.format('ItemLookup\n\nCurrent position: x=%d, y=%d\nChange: //ic pos 1200 260', px, py))
        return
    end

    settings.box.pos.x = math.floor(x)
    settings.box.pos.y = math.floor(y)
    config.save(settings)

    if box.pos then
        box:pos(settings.box.pos.x, settings.box.pos.y)
    else
        box:destroy()
        box = texts.new(settings.box)
    end

    show_overlay(string.format('ItemLookup\n\nPosition saved.\nx=%d, y=%d', settings.box.pos.x, settings.box.pos.y))
end

local function set_encoding(mode)
    mode = trim(mode or ''):lower()
    if mode == 'raw' then mode = 'utf8' end

    if mode ~= 'fromsjis' and mode ~= 'utf8' and mode ~= 'sjis' and mode ~= 'en' then
        show_overlay('ItemLookup\n\nEncoding: ' .. tostring(settings.display_encoding) .. '\nTry: //ic enc fromsjis\nOr:  //ic enc utf8 / sjis / en')
        return
    end

    settings.display_encoding = mode
    config.save(settings)
    refresh_display_strings()
    show_overlay('ItemLookup\n\nEncoding saved: ' .. mode .. '\nRun //ic list again.')
end

local function set_source(mode)
    mode = trim(mode or ''):lower()
    if mode ~= 'auto' and mode ~= 'name' and mode ~= 'ja' and mode ~= 'jal' and mode ~= 'en' then
        show_overlay('ItemLookup\n\nName source: ' .. tostring(settings.name_source) .. '\nTry: //ic src name\nOr:  //ic src ja / jal / en / auto')
        return
    end

    settings.name_source = mode
    config.save(settings)
    refresh_display_strings()
    show_overlay('ItemLookup\n\nName source saved: ' .. mode .. '\nRun //ic list again.')
end

local function set_font(font)
    font = trim(font or '')
    if font == '' then
        show_overlay('ItemLookup\n\nCurrent font: ' .. tostring(settings.box.text.font) .. '\nTry: //ic font msgothic\nOr:  //ic font meiryo')
        return
    end

    local key = font:lower()
    if key == 'msgothic' or key == 'ms' or key == 'gothic' then
        font = 'MS Gothic'
    elseif key == 'meiryo' then
        font = 'Meiryo'
    end

    settings.box.text.font = font
    config.save(settings)

    if box then box:destroy() end
    box = texts.new(settings.box)
    show_overlay('ItemLookup\n\nFont saved: ' .. font .. '\nRun //ic list again.')
end

windower.register_event('add item', function(bag, index, id, count)
    -- bag 0 = main inventory only.
    if bag == 0 then
        push_history(id, count)
    end
end)

windower.register_event('addon command', function(...)
    local args = {...}
    local cmd = trim(args[1] or ''):lower()

    if cmd == '' or cmd == 'list' or cmd == 'ls' then
        show_list(args[2])
        return
    end

    if cmd == 'help' or cmd == '?' then
        show_help()
        return
    end

    if cmd == 'cl' or cmd == 'close' or cmd == 'hide' then
        hide_overlay()
        return
    end

    if cmd == 'last' then
        open_record(get_latest())
        return
    end

    if cmd == 'copy' or cmd == 'cp' then
        local target = trim(args[2] or ''):lower()
        if target == 'last' then
            copy_name(get_latest())
        else
            copy_names(records_from_indices(target))
        end
        return
    end

    if cmd == 'rt' or cmd == 'realtime' then
        set_realtime(args[2])
        return
    end

    if cmd == 'autoclear' or cmd == 'ac' then
        set_autoclear(args[2])
        return
    end

    if cmd == 'pos' then
        set_position(args[2], args[3])
        return
    end

    if cmd == 'enc' or cmd == 'encoding' then
        set_encoding(args[2])
        return
    end

    if cmd == 'src' or cmd == 'source' then
        set_source(args[2])
        return
    end

    if cmd == 'font' then
        set_font(args[2])
        return
    end

    if cmd:match('^%d') or cmd:match('^%-%d') then
        open_records(records_from_indices(cmd))
        return
    end

    show_help()
end)

windower.register_event('unload', function()
    if box then
        box:destroy()
    end
end)
