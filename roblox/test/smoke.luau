local Fake = require("./fake")
local F = Fake.new({})
F.me = nil
F.runServer()
F.me = F.addPlayer("Tester", 7)
print("server up, errors", #F.errors)
F.runClient()
for _ = 1, 30 do F.step(1 / 30) end
F.ask(F.me, "play", 1)
for i = 1, 300 do F.step(1 / 30) end
print("errors", #F.errors, "moved", F.moved)
