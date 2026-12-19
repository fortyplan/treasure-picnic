-- ClientMain: 클라이언트 시작점. 컨트롤러들을 초기화한다.
-- Task 3 이후 UIController, TreasureRenderController, PickupController 등이 여기에 추가된다.

local Controllers = script.Parent.Controllers

local LocalizationController = require(Controllers.LocalizationController)
local CoreGuiController = require(Controllers.CoreGuiController)
local LobbyController = require(Controllers.LobbyController)
local DevPanelController = require(Controllers.DevPanelController)

LocalizationController.init()
CoreGuiController.init()
LobbyController.init()
DevPanelController.init()
