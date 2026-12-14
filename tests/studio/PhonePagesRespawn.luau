--!strict
-- Isolated client fixture. Clear only our mock GUI container as a respawn would.
local container = Instance.new("Folder")
local module = game.ReplicatedStorage.Shared.civic.PhoneActions:Clone()
local pages = require(module)
local delivered = {}
local navigation = pages.connect(container :: any, function(page: string)
	table.insert(delivered, page)
end)
pages.open(container :: any, "Friends")
task.wait()
container:ClearAllChildren()
pages.open(container :: any, "Emotes")
task.wait()
navigation:Disconnect()
pages.open(container :: any, "Map")
task.wait()
module:Destroy()
container:Destroy()
assert(
	#delivered == 2 and delivered[1] == "Friends" and delivered[2] == "Emotes",
	"A respawn lost the page listener or a disconnected listener fired"
)
return "Persistent page listener received Friends and Emotes across GUI reset, then disconnected"
