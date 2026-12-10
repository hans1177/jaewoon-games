-- 파일명: shared/Config.luau
-- 지역·발견물·보상 정본
local Config = {
    PolicySource = "company-learning/platform-release-roadmap.json",
    Platform = "ROBLOX",
    MobileFirst = true,
    SaveEnabled = true,
    MultiplayerEnabled = true,
    Regions = {
        {name="시작 마을", x=0, z=0, y=8, material=Enum.Material.Grass, sites={"해안 전망대","첫 탐험 기록","북쪽 언덕"}},
        {name="신비의 숲", x=320, z=0, y=12, material=Enum.Material.Grass, sites={"숲의 흔적","깊은 골짜기","비밀 샘터"}},
        {name="고대 사막", x=640, z=0, y=10, material=Enum.Material.Sand, sites={"모래 언덕","고대 길의 흔적","사막 전망대"}},
        {name="얼음 왕국", x=960, z=0, y=15, material=Enum.Material.Snow, sites={"빙하 끝","설산 능선","얼음 계곡"}},
        {name="화산섬", x=960, z=320, y=18, material=Enum.Material.Basalt, sites={"화산 능선","검은 해안","분화구 전망"}},
        {name="잃어버린 섬", x=640, z=320, y=8, material=Enum.Material.Sand, sites={"조수의 흔적","숨겨진 만","섬의 정상"}},
        {name="하늘섬", x=320, z=320, y=120, material=Enum.Material.Rock, sites={"구름 전망대","하늘 능선","섬의 끝"}},
    },
    Offsets = {{-48,-40},{48,-32},{24,56}},
    Combat = {Damage=20, Range=10, Cooldown=0.65, EnemyHealth=60, EnemyDamage=8, EnemyCooldown=1.5, Respawn=20, FirstWinReward=40},
    Chest = {Range=10, Reward=75},
}
function Config.height(region, x, z)
    local dx,dz=x-region.x,z-region.z
    return region.y + 4 * math.noise(dx/65, dz/65, region.x/320 + region.z/320) 
end
function Config.sitePosition(regionIndex, siteIndex)
    local r=Config.Regions[regionIndex]
    local o=Config.Offsets[siteIndex]
    local x,z=r.x+o[1],r.z+o[2]
    return Vector3.new(x,siteIndex==3 and r.y+5 or Config.height(r,x,z)+3,z)
end
-- 동굴 북쪽 입구와 내부 발견 위치를 같은 지형 기준으로 공유한다.
function Config.caveEntrance(regionIndex)
    local r=Config.Regions[regionIndex]
    return Vector3.new(r.x+24,r.y+4,r.z+20)
end
return table.freeze(Config)
