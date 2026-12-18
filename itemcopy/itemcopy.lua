_addon.name = 'itemcopy'
_addon.author = 'taururu'
_addon.version = '0.1.0'
_addon.commands = {'itemcopy'}

local items = require('resources').items

local function report(message)
    windower.add_to_chat(207, '[itemcopy] ' .. message)
end

-- Reads only the item whose detail window is currently displayed.
-- No inventory events, polling, packet requests, or automatic clipboard writes.
local function selected_item()
    if not windower.has_focus() then return nil end
    if type(windower.get_item_display) ~= 'function' then
        report('get_item_display API is unavailable.')
        return nil
    end

    local ok, display = pcall(windower.get_item_display)
    if not ok then
        report('get_item_display failed: ' .. tostring(display))
        return nil
    end
    if display == nil then
        report('No item displayed.')
        return nil
    end
    if type(display) ~= 'table' or type(display.id) ~= 'number' then
        report('Unexpected item display result: ' .. type(display))
        return nil
    end
    return display
end

windower.register_event('addon command', function(command)
    command = (command or 'ja'):lower()
    if command ~= 'ja' and command ~= 'en' and command ~= 'copy' and command ~= 'inspect' then
        report('Usage: itemcopy ja | en | inspect')
        return
    end

    local display = selected_item()
    if not display then return end
    local resource = items[display.id]

    if command == 'inspect' then
        report(('id=%s bag=%s index=%s en=%s'):format(
            tostring(display.id), tostring(display.bag), tostring(display.index),
            tostring(resource and resource.en or '(unknown)')))
        return
    end

    local language = command == 'en' and 'en' or 'ja'
    local name = resource and resource[language]
    if type(name) ~= 'string' or name == '' then
        report('No ' .. language .. ' name for item ID ' .. tostring(display.id))
        return
    end

    local ok, err = pcall(windower.copy_to_clipboard, name)
    if not ok then
        report('Clipboard error: ' .. tostring(err))
        return
    end
    report(('Copied %s (ID %d).'):format(language, display.id))
end)
