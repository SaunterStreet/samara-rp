--!strict

-- Isolated server-only adapter. Lifetime ends with the Studio server, never called durable storage.
local Schema = require(script.Parent.ProfileSchema)
local MemoryAdapter = {}

function MemoryAdapter.new(): any
	local adapter: any = { mode = "StudioMemory", records = {}, failBefore = 0, failAfter = 0 }
	function adapter:get(key: string): any
		return Schema.copy(self.records[key])
	end
	function adapter:update(key: string, transform: (any) -> any): any
		if self.failBefore > 0 then
			self.failBefore -= 1
			error("Injected failure before write")
		end
		local nextValue = transform(Schema.copy(self.records[key]))
		if nextValue == nil then
			return nil
		end
		self.records[key] = Schema.copy(nextValue)
		if self.failAfter > 0 then
			self.failAfter -= 1
			error("Injected unknown outcome after write")
		end
		return Schema.copy(nextValue)
	end
	return adapter
end

return MemoryAdapter
