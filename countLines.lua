local lfs = require("lfs")

local lines = 0

local function is_dir(path)
    return lfs.attributes(path, "mode") == "directory"
end

local function checkDir(dir)
    for name in lfs.dir(dir) do
        if name ~= "." and name ~= ".." then
            local path = dir .. "/" .. name
            if is_dir(path) then
                checkDir(path)
            else
                for _ in io.lines(path) do
                    lines = lines + 1
                end
            end
        end
    end
end

checkDir(lfs.currentdir())
print("count:", lines)