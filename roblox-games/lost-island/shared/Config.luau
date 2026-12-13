-- 파일명: roblox-games/lost-island/shared/Config.luau
-- 공용 탐험 설정
local Config = {
    PolicySource = "company-learning/platform-release-roadmap.json",
    Platform = "ROBLOX",
    MobileFirst = true,
    SaveEnabled = false,
    MultiplayerEnabled = true,
    Camp = Vector2.new(0, 0),
    Discoveries = {
        {Id = "east", Name = "바람의 능선", Note = "바다를 한눈에 볼 수 있는 높은 능선.", Position = Vector2.new(88, -40)},
        {Id = "north", Name = "안개 고원", Note = "안개 너머 섬의 북쪽 윤곽이 드러났다.", Position = Vector2.new(-32, -100)},
        {Id = "west", Name = "초록 골짜기", Note = "완만한 골짜기를 지나 안전한 길을 기록했다.", Position = Vector2.new(-96, 32)},
        {Id = "south", Name = "파도의 해안", Note = "남쪽 해안에서 귀환 항로를 기록했다.", Position = Vector2.new(40, 116)},
    },
    DiscoverRadius = 15,
    CampRadius = 18,
}
function Config.height(x: number, z: number): number
    local distance = math.sqrt(x*x+z*z)
    local edge = math.clamp((156-distance)/42, 0, 1)
    local rolling = math.noise(x/65,z/65,2)*18 + math.noise(x/30,z/30,5)*6
    local ridge = 21*math.exp(-((x-65)^2+(z+45)^2)/5500)
    return math.clamp(-12+edge*(30+rolling+ridge),-12,50)
end
function Config.surface(p: Vector2): number
    return math.ceil(Config.height(p.X,p.Y)/4)*4
end
return table.freeze(Config)
