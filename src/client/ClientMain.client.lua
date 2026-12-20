-- ClientMain: 클라이언트 시작점. 컨트롤러들을 초기화한다.

local Controllers = script.Parent.Controllers

local ClientState = require(script.Parent.ClientState)
local LocalizationController = require(Controllers.LocalizationController)
local CoreGuiController = require(Controllers.CoreGuiController)
local LobbyController = require(Controllers.LobbyController)
local UIController = require(Controllers.UIController)
local TreasureRenderController = require(Controllers.TreasureRenderController)
local TreasureFeedbackController = require(Controllers.TreasureFeedbackController)
local PickupController = require(Controllers.PickupController)
local NoteRevealController = require(Controllers.NoteRevealController)
local PodiumController = require(Controllers.PodiumController)
local ResultController = require(Controllers.ResultController)
local CollectionController = require(Controllers.CollectionController)
local NpcController = require(Controllers.NpcController)
local DevPanelController = require(Controllers.DevPanelController)

-- 서버 신호를 받기 전에 리스너가 모두 연결되도록 ClientState를 마지막에 시작하지 않고 먼저 준비한다
ClientState.init()
LocalizationController.init()
CoreGuiController.init()
LobbyController.init()
UIController.init()
TreasureRenderController.init()
TreasureFeedbackController.init()
PickupController.init()
NoteRevealController.init()
PodiumController.init()
ResultController.init()
CollectionController.init()
NpcController.init()
DevPanelController.init()
