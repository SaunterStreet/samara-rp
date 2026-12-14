--!strict
local directory = game:GetService("ReplicatedStorage"):WaitForChild("HandBuiltSnapshot")
local chunks = {}
local count = directory:GetAttribute("Chunks")
while count == nil do
	directory:GetAttributeChangedSignal("Chunks"):Wait()
	count = directory:GetAttribute("Chunks")
end
for i = 1, count do
	local chunk = directory:WaitForChild(tostring(i)) :: StringValue
	table.insert(chunks, chunk.Value)
end
return require(script.Parent.HandBuiltRegistry).build(
	game:GetService("HttpService"):JSONDecode(table.concat(chunks))
)
