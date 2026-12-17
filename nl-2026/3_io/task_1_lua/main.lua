local function stop(message)
    error(message, 0)
end

local function rows(path, header, callback)
    local file, message = io.open(path, "r")
    if not file then stop(message) end
    local first = file:read("*l")
    if not first or first:gsub("\r$", "") ~= header then
        file:close()
        stop("invalid header in " .. path)
    end
    local number = 1
    for line in file:lines() do
        number = number + 1
        line = line:gsub("\r$", "")
        if line ~= "" then callback(line, number) end
    end
    file:close()
end

local function run()
    if #arg ~= 3 then stop("usage: lua main.lua users.tsv files.tsv queries.log") end
    if arg[3] == arg[1] or arg[3] == arg[2] then stop("log must be a separate file") end
    local users, files = {}, {}
    rows(arg[1], "user\tgroups", function(line, number)
        local name, groups = line:match("^([%w_%-]+)\t([^\t]+)$")
        if not name or users[name] then stop("invalid or duplicate user at line " .. number) end
        local member = {}
        if groups ~= "-" then
            if not groups:match("^[%w_,%-]+$") or groups:match("^,") or groups:match(",$") or groups:match(",,") then
                stop("invalid groups at line " .. number)
            end
            for group in groups:gmatch("[^,]+") do member[group] = true end
        end
        users[name] = member
    end)
    rows(arg[2], "file\towner\tgroup\tmode", function(line, number)
        local name, owner, group, mode = line:match("^([%w_.%-]+)\t([%w_%-]+)\t([%w_%-]+)\t([0-7][0-7][0-7])$")
        if not name or files[name] or not users[owner] then stop("invalid file record at line " .. number) end
        files[name] = {owner = owner, group = group, mode = mode}
    end)
    local log, message = io.open(arg[3], "a")
    if not log then stop(message) end
    print("READY: enter user file r|w|x; empty line ends")
    for query in io.lines() do
        query = query:gsub("\r$", "")
        if query:match("^%s*$") then break end
        local user, name, action = query:match("^%s*(%S+)%s+(%S+)%s+(%S+)%s*$")
        local result
        if not user then
            result = "ERROR expected user file action"
        elseif not users[user] then
            result = "ERROR unknown user: " .. user
        elseif not files[name] then
            result = "ERROR unknown file: " .. name
        elseif action ~= "r" and action ~= "w" and action ~= "x" then
            result = "ERROR action must be r, w or x"
        else
            local record, category, index = files[name], "other", 3
            if user == record.owner then
                category, index = "owner", 1
            elseif users[user][record.group] then
                category, index = "group", 2
            end
            local digit = tonumber(record.mode:sub(index, index))
            local bit = ({r = 4, w = 2, x = 1})[action]
            local allowed = math.floor(digit / bit) % 2 == 1
            result = (allowed and "ALLOW" or "DENY") .. " user=" .. user .. " file=" .. name .. " action=" .. action .. " class=" .. category
        end
        print(result)
        local ok, err = log:write(query, "\t", result, "\n")
        if not ok then log:close(); stop(err) end
    end
    log:close()
end

local ok, message = pcall(run)
if not ok then
    io.stderr:write("ERROR ", tostring(message), "\n")
    os.exit(1)
end
