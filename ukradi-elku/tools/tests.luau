--[[
	Проверка правил игры без Studio. Запускать из папки ukradi-elku:
	    lune run tools/tests            — все проверки
	    lune run tools/tests кража      — только те, в названии которых есть «кража»

	Каждая проверка идёт в отдельном процессе с чистым миром, дважды: в режимах
	сигналов Deferred и Immediate (в новых и старых местах Roblox они разные).
]]

local process = require("@lune/process")
local stdio = require("@lune/stdio")
local task = require("@lune/task")

local scenarios = require("./scenarios")

local args = process.args

---------------------------------------------------------------- ОДНА ПРОВЕРКА

if args[1] == "--one" then
	local ok = scenarios.run(args[2], args[3])
	process.exit(if ok then 0 else 1)
end

---------------------------------------------------------------- ВСЕ ПРОВЕРКИ

local PARALLEL = 4
local queue, failed, done = {}, 0, 0
for _, name in scenarios.names do
	if not args[1] or string.find(name, args[1], 1, true) then
		table.insert(queue, { name = name, mode = "deferred" })
		table.insert(queue, { name = name, mode = "immediate" })
	end
end
local total = #queue

local function worker()
	while #queue > 0 do
		local job = table.remove(queue, 1)
		local result = process.exec("lune", { "run", "tools/tests", "--one", job.name, job.mode })
		done += 1
		if result.ok then
			print(`✅ {job.name} ({job.mode})`)
		else
			failed += 1
			print(`❌ {job.name} ({job.mode})`)
			stdio.write(result.stdout .. result.stderr .. "\n")
		end
	end
end

for _ = 1, PARALLEL do
	task.spawn(worker)
end
while done < total do
	task.wait(0.05)
end
print(if failed == 0 then `Все проверки прошли: {total}` else `Не прошло: {failed} из {total}`)
process.exit(if failed == 0 then 0 else 1)
