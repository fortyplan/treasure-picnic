--!strict
-- Strings: 화면에 나오는 모든 문구의 번역 표 (다국어 지원, 기획서 34절)
--
-- 규칙
--   * 플레이어가 보는 문구는 코드에 직접 쓰지 않고 여기 키로 등록한다.
--   * 서버는 문구 대신 키(와 값)를 보낸다. 번역은 각 클라이언트가 자기 언어로 한다.
--   * 모든 키에 en(영어)은 반드시 있어야 한다. 다른 언어가 없으면 영어로 보인다.
--   * {name} 같은 자리표시자는 Localization.format으로 채운다.
--
-- 지원 언어 (MVP): ko(한국어), en(영어). 언어를 추가하려면 각 항목에 새 언어 키를 넣는다.

local Strings: { [string]: { [string]: string } } = {
	-- 월드 표지판
	["Sign.StartLine"] = { ko = "출발선", en = "START" },
	["Sign.Lobby"] = { ko = "소풍 보물찾기 대기실", en = "Treasure Picnic Lobby" },
	-- 길 안내 표지판 (공원)
	["Sign.Pond"] = { ko = "연못", en = "Pond" },
	["Sign.Playground"] = { ko = "놀이터", en = "Playground" },
	["Sign.Picnic"] = { ko = "소풍 마당", en = "Picnic Area" },
	["Sign.Flowers"] = { ko = "꽃밭", en = "Flower Garden" },
	-- 길 안내 표지판 (해변)
	["Sign.Pier"] = { ko = "부두", en = "Pier" },
	["Sign.Lifeguard"] = { ko = "안전요원", en = "Lifeguard" },
	["Sign.Huts"] = { ko = "탈의실", en = "Beach Huts" },
	["Sign.Kiosk"] = { ko = "매점", en = "Snack Bar" },
	["Sign.Volleyball"] = { ko = "배구장", en = "Volleyball" },

	-- 시간대
	["TimeOfDay.Day"] = { ko = "낮", en = "Day" },
	["TimeOfDay.Sunset"] = { ko = "노을", en = "Sunset" },
	["TimeOfDay.Night"] = { ko = "밤", en = "Night" },

	-- 맵 이름 (기획서 v1.4: 매 판 무작위)
	["Map.PicnicPark"] = { ko = "소풍 공원", en = "Picnic Park" },
	["Map.SunnyBeach"] = { ko = "햇살 해변", en = "Sunny Beach" },
	["Map.Announce"] = { ko = "이번 맵은 {map}! 곧 출발해요!", en = "{map}! Get ready!" },

	-- 보물 이름 (4.1절)
	["Treasure.Normal"] = { ko = "일반 쪽지", en = "Paper Note" },
	["Treasure.Golden"] = { ko = "황금 쪽지", en = "Golden Note" },
	["Treasure.Special"] = { ko = "특별 쪽지", en = "Special Note" },
	["Treasure.Event"] = { ko = "반짝 쪽지", en = "Sparkle Note" },
	["Treasure.Dud"] = { ko = "꽝 쪽지", en = "Dud Note" },

	-- 줍기 (6.2절)
	["Pickup.Button"] = { ko = "줍기", en = "Pick up" },

	-- 뒤져서 찾기 (4.10절)
	["Search.Button"] = { ko = "찾아보기", en = "Search" },
	["Search.ButtonTouch"] = { ko = "찾아\n보기", en = "Search" }, -- 휴대폰 동그란 버튼
	["Search.Empty1"] = { ko = "아무것도 없네!", en = "Nothing here!" },
	["Search.Empty2"] = { ko = "텅 비었어~", en = "Empty~" },
	["Search.Empty3"] = { ko = "개미만 있어!", en = "Just some ants!" },
	["Search.Empty4"] = { ko = "여긴 아닌가 봐", en = "Not in this one" },

	-- 이벤트 (9.2절)
	["Event.FinalStart"] = {
		ko = "마지막 30초! 반짝 쪽지가 나타났어요!",
		en = "Last 30 seconds! Sparkle Notes appeared!",
	},

	-- 대기실 (3.5절)
	["Lobby.NextRound"] = { ko = "다음 라운드까지 {seconds}초", en = "Next round in {seconds}s" },
	["Lobby.Players"] = { ko = "참가 인원 {count}명", en = "Players: {count}" },

	-- 공용 표기 (8.1절)
	["Common.BotTag"] = { ko = "[BOT]", en = "[BOT]" },

	-- 대기실 추가
	["Lobby.WaitingForPlayers"] = { ko = "다른 플레이어를 기다리는 중", en = "Waiting for players" },
	["Lobby.RoundInProgress"] = {
		ko = "라운드 진행 중이에요. 다음 라운드에 참가해요",
		en = "A round is in progress. You'll join the next one",
	},
	["Lobby.Preparing"] = { ko = "라운드 준비 중...", en = "Getting ready..." },

	-- 라운드 진행 화면 (11.1절)
	["HUD.Score"] = { ko = "점수 {score}", en = "Score {score}" },
	["HUD.Count"] = { ko = "보물 {count}개", en = "Notes {count}" },
	["HUD.Rank"] = { ko = "{rank}위 / {total}명", en = "#{rank} of {total}" },
	["HUD.Standings"] = { ko = "순위", en = "Ranking" },
	["HUD.Points"] = { ko = "{score}점", en = "{score} pts" },
	["State.Countdown"] = { ko = "곧 출발해요!", en = "Get ready!" },
	["State.Go"] = { ko = "출발!", en = "Go!" },
	["State.Ending"] = { ko = "그만! 라운드 종료", en = "Time's up!" },

	-- 획득 (6.5절)
	["Collect.Popup"] = { ko = "+{score}", en = "+{score}" },
	["Collect.You"] = { ko = "{treasure} 획득!", en = "Got a {treasure}!" },
	["Reveal.DudTitle"] = { ko = "꽝!", en = "Dud!" },
	["Reveal.Dud1"] = { ko = "메롱~ 여기는 꽝이야!", en = "Nyah nyah~ nothing here!" },
	["Reveal.Dud2"] = { ko = "보물은 다른 곳에 있지롱!", en = "The treasure is somewhere else~" },
	["Reveal.Dud3"] = { ko = "앗, 낙서만 잔뜩 있네!", en = "Oh no, it's just doodles!" },
	["Reveal.Dud4"] = { ko = "선생님이 장난친 쪽지야~", en = "Teacher left a joke note~" },
	["Collect.Dud"] = { ko = "꽝! 다음 기회에~", en = "Oops, a dud! Better luck next time~" },

	-- 쪽지 선물 (4.8절): 특별 쪽지 → 모자·망토, 황금 쪽지 → 손에 드는 것. 다음 판 한 번만 입는다
	["Reward.Crown"] = { ko = "황금 왕관", en = "Golden Crown" },
	["Reward.TopHat"] = { ko = "마술사 모자", en = "Magician Hat" },
	["Reward.PirateHat"] = { ko = "해적 모자", en = "Pirate Hat" },
	["Reward.FlowerCrown"] = { ko = "꽃 화관", en = "Flower Crown" },
	["Reward.HeroCape"] = { ko = "영웅 망토", en = "Hero Cape" },
	["Reward.RoyalCape"] = { ko = "임금님 망토", en = "Royal Cape" },
	["Reward.Balloon"] = { ko = "헬륨 풍선", en = "Helium Balloon" },
	["Reward.Lollipop"] = { ko = "왕사탕", en = "Giant Lollipop" },
	["Reward.CottonCandy"] = { ko = "솜사탕", en = "Cotton Candy" },
	["Reward.Pinwheel"] = { ko = "바람개비", en = "Pinwheel" },
	["Reward.NextRound"] = { ko = "선물: 다음 판에 {item}!", en = "Gift for next round: {item}!" },
	["Reward.Equipped"] = { ko = "지난 판 선물 착용! {items}", en = "Wearing your gift! {items}" },
	["Collect.SpecialAnnounce"] = {
		ko = "{name}님이 특별 쪽지를 찾았어요!",
		en = "{name} found the Special Note!",
	},

	-- 결과 화면 (10.4절)
	["Result.Title"] = { ko = "라운드 결과", en = "Round Results" },
	["Result.Rank"] = { ko = "순위", en = "Rank" },
	["Result.Name"] = { ko = "이름", en = "Name" },
	["Result.Score"] = { ko = "점수", en = "Score" },
	["Result.Count"] = { ko = "보물", en = "Notes" },
	["Result.Detail"] = {
		ko = "일반 {normal} · 황금 {golden} · 특별 {special} · 반짝 {event}",
		en = "Paper {normal} · Gold {golden} · Special {special} · Sparkle {event}",
	},
	["Result.Winner"] = { ko = "우승", en = "Winner" },
	["Result.You"] = { ko = "나", en = "You" },
	["Result.NoWinBot"] = {
		ko = "봇이 1위예요. 이번 라운드는 우승 기록이 없어요",
		en = "A bot took first place. No win recorded this round",
	},
	["Result.NoWinFewHumans"] = {
		ko = "사람이 2명 이상일 때만 우승이 기록돼요",
		en = "Wins are recorded only with 2 or more players",
	},
	["Result.Close"] = { ko = "닫기", en = "Close" },
	-- 시상식 (10.5절)
	["Podium.Title"] = { ko = "오늘의 보물왕!", en = "Treasure Champions!" },
	["Podium.Skip"] = { ko = "결과 보기", en = "Results" },
	["Podium.YouOnPodium"] = { ko = "축하해요! 시상대에 올랐어요!", en = "Congrats! You made the podium!" },
	["Podium.MyRank"] = { ko = "내 순위: {rank}등 · {score}점", en = "Your rank: #{rank} · {score} pts" },
	["Record.Version"] = { ko = "게임 버전 {version}", en = "Game version {version}" },
	-- 특별 쪽지 발견 장면 (6.6절)
	["Moment.Found"] = { ko = "특별 쪽지 발견!", en = "Special Note found!" },
	["Moment.Skip"] = { ko = "건너뛰기", en = "Skip" },

	-- 힌트 NPC (4.7절)
	["Npc.Talk"] = { ko = "말 걸기", en = "Talk" },
	["Npc.Role.Teacher"] = { ko = "선생님", en = "Teacher" },
	["Npc.Role.Mom"] = { ko = "엄마", en = "Mom" },
	["Npc.Role.Dad"] = { ko = "아빠", en = "Dad" },
	["Npc.Role.Kid"] = { ko = "꼬마", en = "Kid" },
	["Npc.Role.Lifeguard"] = { ko = "안전요원", en = "Lifeguard" },
	["Npc.Role.Beachgoer"] = { ko = "피서객", en = "Beachgoer" },
	["Npc.Hint1"] = { ko = "{place} 쪽을 한번 살펴봐!", en = "Try looking {place}!" },
	["Npc.Hint2"] = {
		ko = "아까 {place} 쪽에서 쪽지를 본 것 같아.",
		en = "I think I saw a note {place} earlier.",
	},
	["Npc.Hint3"] = { ko = "쉿, {place} 쪽에 뭔가 있었어!", en = "Psst, there was something {place}!" },
	["Npc.AlreadyAsked"] = {
		ko = "내가 아는 건 다 말해 줬어. 다른 사람한테도 물어봐!",
		en = "That's all I know. Try asking someone else!",
	},
	["Npc.NoHint"] = { ko = "음... 이제는 잘 모르겠어.", en = "Hmm... I'm not sure anymore." },
	["Npc.Chat1"] = { ko = "오늘 날씨 정말 좋다!", en = "What a lovely day!" },
	["Npc.Chat2"] = { ko = "쪽지 찾기 화이팅!", en = "Good luck finding notes!" },
	["Npc.Chat3"] = {
		ko = "나도 어릴 땐 보물찾기 1등이었단다.",
		en = "I was a treasure hunt champ as a kid, you know.",
	},
	["Npc.Chat4"] = { ko = "뛰다가 넘어지지 않게 조심해~", en = "Careful not to trip while running~" },
	["Npc.Speech"] = { ko = "{name}: {line}", en = "{name}: {line}" },
	-- 장소 = 구역 + (있으면) 그 근처 물건
	["Hint.Place"] = { ko = "{zone} 근처 {spot}", en = "{spot} {zone}" },
	["Hint.Zone.Pond"] = { ko = "연못", en = "near the pond" },
	["Hint.Zone.Playground"] = { ko = "놀이터", en = "at the playground" },
	["Hint.Zone.Hill"] = { ko = "언덕", en = "on the hill" },
	["Hint.Zone.Picnic"] = { ko = "소풍 마당", en = "at the picnic area" },
	["Hint.Zone.Flowers"] = { ko = "꽃밭", en = "in the flower garden" },
	["Hint.Zone.Camp"] = { ko = "캠핑장", en = "at the campsite" },
	["Hint.Zone.Pier"] = { ko = "부두", en = "by the pier" },
	["Hint.Zone.Lifeguard"] = { ko = "안전요원 망루", en = "by the lifeguard tower" },
	["Hint.Zone.Dunes"] = { ko = "모래 언덕", en = "on the sand dunes" },
	["Hint.Zone.Sandcastles"] = { ko = "모래성 마당", en = "by the sandcastles" },
	["Hint.Zone.Huts"] = { ko = "탈의실 오두막", en = "by the beach huts" },
	["Hint.Zone.RockPool"] = { ko = "갯바위 웅덩이", en = "at the rock pool" },
	["Hint.Zone.Plaza"] = { ko = "동상 광장", en = "at the statue plaza" },
	["Hint.Zone.Palms"] = { ko = "야자수 숲", en = "in the palm grove" },
	["Hint.Spot.Tree"] = { ko = "나무 아래", en = "under a tree" },
	["Hint.Spot.Bush"] = { ko = "수풀", en = "by the bushes" },
	["Hint.Spot.Rock"] = { ko = "바위 옆", en = "next to a rock" },
	["Hint.Spot.Bench"] = { ko = "벤치", en = "around a bench" },
	["Hint.Spot.Stump"] = { ko = "나무 그루터기", en = "by a tree stump" },
	["Hint.Spot.Palm"] = { ko = "야자나무 아래", en = "under a palm tree" },
	["Hint.Spot.Umbrella"] = { ko = "파라솔 아래", en = "under a beach umbrella" },
	["Hint.Spot.Chair"] = { ko = "비치 의자 옆", en = "next to a beach chair" },
	["Hint.Spot.Bucket"] = { ko = "모래 양동이 옆", en = "by a sand bucket" },
	["Hint.Spot.TreeBranch"] = { ko = "나무 가지 위", en = "up on a tree branch" },
	["Hint.Spot.BushIn"] = { ko = "덤불 속", en = "tucked in a bush" },
	["Hint.Spot.RockUnder"] = { ko = "바위 밑", en = "under a rock" },
	["Hint.Spot.RockCrevice"] = { ko = "바위 틈", en = "in a crack between rocks" },
	["Hint.Spot.BenchSeat"] = { ko = "벤치 위", en = "on a bench" },
	["Hint.Spot.StumpTop"] = { ko = "그루터기 위", en = "on top of a tree stump" },
	["Hint.Spot.PalmTrunk"] = { ko = "야자나무 줄기", en = "tucked in a palm trunk" },
	["Hint.Spot.ChairSeat"] = { ko = "비치 의자 위", en = "on a beach chair" },
	["Hint.Spot.BucketIn"] = { ko = "모래 양동이 안", en = "in a sand bucket" },
	["Hint.Spot.StumpIn"] = { ko = "그루터기 속", en = "inside a hollow stump" },
	["Hint.Spot.CrateIn"] = { ko = "나무 상자 안", en = "inside a wooden crate" },
	["Hint.Spot.BasketIn"] = { ko = "소풍 바구니 안", en = "inside a picnic basket" },
	["Hint.Spot.CoolerIn"] = { ko = "아이스박스 안", en = "inside a cooler" },
	["Hint.Spot.GiftBoxIn"] = { ko = "선물 상자 안", en = "inside a gift box" },
	["Hint.Spot.BinIn"] = { ko = "쓰레기통 안", en = "inside a trash can" },
	["Hint.Spot.Lamp"] = { ko = "가로등 아래", en = "under a lamp post" },
	["Hint.Spot.Torch"] = { ko = "횃불 옆", en = "by a torch" },
	["Hint.Spot.Slide"] = { ko = "미끄럼틀", en = "around the slide" },
	["Hint.Spot.Swing"] = { ko = "그네", en = "around the swings" },
	["Hint.Spot.Sandbox"] = { ko = "모래밭", en = "in the sandbox" },
	["Hint.Spot.Mat"] = { ko = "돗자리", en = "around the picnic mats" },
	["Hint.Spot.Basket"] = { ko = "소풍 바구니", en = "by the picnic basket" },
	["Hint.Spot.Tent"] = { ko = "텐트", en = "around the tent" },
	["Hint.Spot.Campfire"] = { ko = "모닥불", en = "around the campfire" },
	["Hint.Spot.Statue"] = { ko = "동상 주위", en = "around the statue" },
	["Hint.Spot.Bridge"] = { ko = "다리 옆", en = "by the bridge" },
	["Hint.Spot.Gazebo"] = { ko = "정자", en = "around the gazebo" },
	["Hint.Spot.Crate"] = { ko = "나무 상자 옆", en = "next to a wooden crate" },
	["Hint.Spot.Dune"] = { ko = "모래 언덕 위", en = "on a sand dune" },
	["Hint.Spot.Kiosk"] = { ko = "매점", en = "around the snack stand" },

	-- 기록과 도감 (12절)
	["Record.Button"] = { ko = "기록", en = "Records" },
	["Record.Title"] = { ko = "내 기록", en = "My Records" },
	["Record.Rounds"] = { ko = "플레이한 라운드", en = "Rounds played" },
	["Record.Wins"] = { ko = "우승", en = "Wins" },
	["Record.Best"] = { ko = "최고 점수", en = "Best score" },
	["Record.Total"] = { ko = "찾은 보물", en = "Notes found" },
	["Collection.Title"] = { ko = "보물 도감", en = "Treasure Book" },
	["Collection.Found"] = { ko = "{count}개 발견", en = "Found {count}" },
	["Collection.NotYet"] = { ko = "아직 못 찾았어요", en = "Not found yet" },
	["Common.Close"] = { ko = "닫기", en = "Close" },

	-- 꿈나라 놀이공원 (기획서 v1.9)
	["Map.DreamLand"] = { ko = "꿈나라 놀이공원", en = "Dream Land" },
	["Npc.Role.Staff"] = { ko = "놀이공원 직원", en = "Park staff" },
	-- 크리스마스 에디션 (기획서 v1.12, 4.9절)
	["Npc.Role.Santa"] = { ko = "산타 할아버지", en = "Santa" },
	["Npc.Santa1"] = { ko = "호호호! 메리 크리스마스!", en = "Ho ho ho! Merry Christmas!" },
	["Npc.Santa2"] = {
		ko = "착한 어린이는 쪽지를 더 잘 찾는단다~",
		en = "Good kids are better at finding notes~",
	},
	["Hint.Zone.FerrisWheel"] = { ko = "대관람차", en = "by the Ferris wheel" },
	["Hint.Zone.Castle"] = { ko = "동화 성", en = "by the fairy-tale castle" },
	["Hint.Zone.Coaster"] = { ko = "롤러코스터", en = "by the roller coaster" },
	["Hint.Zone.Carousel"] = { ko = "회전목마", en = "by the carousel" },
	["Hint.Zone.FoodCourt"] = { ko = "먹거리 광장", en = "at the food court" },
	["Hint.Zone.Teacups"] = { ko = "커피잔", en = "by the teacup ride" },
	["Hint.Zone.Lake"] = { ko = "오리배 호수", en = "by the swan boat lake" },
	["Hint.Zone.Maze"] = { ko = "울타리 미로", en = "at the hedge maze" },
	["Hint.Spot.Wheel"] = { ko = "철 기둥 옆", en = "by a steel leg" },
	["Hint.Spot.TicketBooth"] = { ko = "매표소 옆", en = "next to a ticket booth" },
	["Hint.Spot.CastleTower"] = { ko = "성 탑 아래", en = "at the foot of a tower" },
	["Hint.Spot.CastleGate"] = { ko = "성문 옆", en = "beside the castle gate" },
	["Hint.Spot.Castle"] = { ko = "성벽 아래", en = "along the castle wall" },
	["Hint.Spot.Carousel"] = { ko = "회전목마 둘레", en = "around the ride" },
	["Hint.Spot.Fountain"] = { ko = "분수 둘레", en = "around the fountain" },
	["Hint.Spot.CoasterPost"] = { ko = "트랙 기둥 옆", en = "by a track pillar" },
	["Hint.Spot.CoasterStation"] = { ko = "타는 곳 옆", en = "beside the boarding station" },
	["Hint.Spot.Teacup"] = { ko = "울타리 밖", en = "outside the fence" },
	["Hint.Spot.FoodStand"] = { ko = "먹거리 가게 옆", en = "next to a food stand" },
	["Hint.Spot.Table"] = { ko = "파라솔 탁자 밑", en = "under a parasol table" },
	["Hint.Spot.Lake"] = { ko = "물가", en = "at the water's edge" },
	["Hint.Spot.Dock"] = { ko = "선착장 위", en = "on the boat dock" },
	["Hint.Spot.MazeEnd"] = { ko = "막다른 길", en = "in a dead end" },
	["Hint.Spot.Maze"] = { ko = "입구 옆", en = "near an entrance" },
	["Hint.Spot.PlanterIn"] = { ko = "꽃 화분 속", en = "tucked in a flower planter" },
	["Hint.Spot.Planter"] = { ko = "꽃 화분 옆", en = "next to a flower planter" },
	["Hint.Spot.Bin"] = { ko = "쓰레기통 뒤", en = "behind a trash can" },
	["Hint.Spot.SwingRide"] = { ko = "회전그네 둘레", en = "around the swing ride" },
	["Hint.Spot.GiftShop"] = { ko = "기념품 가게 옆", en = "next to the gift shop" },
	["Sign.GiftShop"] = { ko = "기념품 가게", en = "Gift Shop" },

	-- 과자 나라 (기획서 v1.23)
	["Map.SweetsLand"] = { ko = "과자 나라", en = "Sweets Land" },
	["Npc.Role.Hansel"] = { ko = "헨젤", en = "Hansel" },
	["Npc.Role.Gretel"] = { ko = "그레텔", en = "Gretel" },
	["Npc.Role.Witch"] = { ko = "장난꾸러기 마녀", en = "Playful Witch" },
	["Npc.Role.Baker"] = { ko = "제빵사", en = "Baker" },
	["Npc.Hansel1"] = {
		ko = "빵 부스러기를 따라왔더니 여기야!",
		en = "I followed the bread crumbs here!",
	},
	["Npc.Hansel2"] = { ko = "지붕 한 입만 먹어 볼까?", en = "Maybe just one bite of the roof?" },
	["Npc.Gretel1"] = { ko = "오빠, 집을 먹으면 안 돼!", en = "Hansel, don't eat the house!" },
	["Npc.Witch1"] = { ko = "이히히, 내 과자 집 멋지지?", en = "Hee hee, isn't my candy house lovely?" },
	["Npc.Witch2"] = {
		ko = "잡아먹진 않아~ 나는 사탕만 먹거든!",
		en = "I won't eat you~ I only eat candy!",
	},
	["Npc.Baker1"] = { ko = "왕케이크가 막 구워졌어요!", en = "The giant cake is fresh from the oven!" },
	["Hint.Zone.House"] = { ko = "과자 집", en = "at the candy house" },
	["Hint.Zone.Cake"] = { ko = "왕케이크", en = "by the giant cake" },
	["Hint.Zone.Lollipops"] = { ko = "막대사탕 숲", en = "in the lollipop forest" },
	["Hint.Zone.Falls"] = { ko = "초콜릿 폭포", en = "by the chocolate falls" },
	["Hint.Zone.IceCream"] = { ko = "아이스크림 언덕", en = "by the giant ice creams" },
	["Hint.Zone.Cotton"] = { ko = "솜사탕 숲", en = "in the cotton candy grove" },
	["Hint.Zone.Donuts"] = { ko = "도넛 마당", en = "in the donut yard" },
	["Hint.Zone.Gummies"] = { ko = "젤리 곰 마당", en = "in the gummy bear yard" },
	["Hint.Spot.Oven"] = { ko = "화덕 옆", en = "beside the oven" },
	["Hint.Spot.HouseTable"] = { ko = "식탁 밑", en = "under the table" },
	["Hint.Spot.HouseBed"] = { ko = "침대 옆", en = "beside the bed" },
	["Hint.Spot.HouseShelf"] = { ko = "선반 앞", en = "in front of the shelves" },
	["Hint.Spot.HouseCorner"] = { ko = "방구석", en = "in a corner of the room" },
	["Hint.Spot.HouseWall"] = { ko = "과자 벽 밑", en = "along the cookie wall" },
	["Hint.Spot.Cake"] = { ko = "케이크 둘레", en = "around the cake" },
	["Hint.Spot.Falls"] = { ko = "폭포 옆", en = "beside the waterfall" },
	["Hint.Spot.ChocoShore"] = { ko = "초콜릿 물가", en = "at the chocolate shore" },
	["Hint.Spot.WaferBridge"] = { ko = "웨하스 다리 옆", en = "by the wafer bridge" },
	["Hint.Spot.IceCream"] = { ko = "큰 아이스크림 밑", en = "under a giant ice cream" },
	["Hint.Spot.Popsicle"] = { ko = "막대 아이스크림 옆", en = "next to a popsicle" },
	["Hint.Spot.CottonCart"] = { ko = "솜사탕 수레 옆", en = "by the cotton candy cart" },
	["Hint.Spot.DonutArch"] = { ko = "서 있는 도넛 옆", en = "by a standing donut" },
	["Hint.Spot.BigDonut"] = { ko = "큰 도넛 옆", en = "next to a big donut" },
	["Hint.Spot.Macaron"] = { ko = "마카롱 탑 옆", en = "by a macaron tower" },
	["Hint.Spot.GummyBear"] = { ko = "젤리 곰 옆", en = "next to a gummy bear" },
	["Hint.Spot.JellyCube"] = { ko = "젤리 탑 옆", en = "by a jelly tower" },
	["Hint.Spot.CandyGate"] = { ko = "지팡이 사탕 문 옆", en = "by the candy cane gate" },
	["Hint.Spot.Lollipop"] = { ko = "막대사탕 아래", en = "under a lollipop" },
	["Hint.Spot.Cotton"] = { ko = "솜사탕 나무 아래", en = "under a cotton candy tree" },
	["Hint.Spot.Gumdrop"] = { ko = "젤리 봉우리 옆", en = "next to a gumdrop" },
	["Hint.Spot.LollipopBow"] = { ko = "막대사탕 리본", en = "tucked in a lollipop bow" },
	["Hint.Spot.DonutTop"] = { ko = "도넛 의자 위", en = "on a donut seat" },
	["Hint.Spot.CottonIn"] = { ko = "솜사탕 덤불 속", en = "inside a cotton candy bush" },
	["Hint.Spot.JellyIn"] = { ko = "젤리 바위 속", en = "inside a jelly rock" },
	["Hint.Spot.CookieJarIn"] = { ko = "쿠키 통 안", en = "inside a cookie jar" },
	["Hint.Spot.CupcakeIn"] = { ko = "컵케이크 속", en = "inside a cupcake" },

	-- Studio 개발 패널 (게시된 게임에는 안 나옴)
	["Dev.SkipStage"] = { ko = "단계 건너뛰기", en = "Skip stage" },
	["Dev.Title"] = { ko = "개발 패널", en = "Dev Panel" },
	["Dev.TimeOfDay"] = { ko = "시간대: {value}", en = "Time: {value}" },
	["Dev.TeleportLobby"] = { ko = "이동: 대기실", en = "Go: Lobby" },
	["Dev.TeleportStartLine"] = { ko = "이동: 출발선", en = "Go: Start line" },
	["Dev.TeleportSafeSpawn"] = { ko = "이동: 안전 지점", en = "Go: Safe spawn" },
	["Dev.Map"] = { ko = "맵: {value}", en = "Map: {value}" },
	["Dev.NextMap"] = { ko = "다음 판: {map}", en = "Next: {map}" },
}

return Strings
