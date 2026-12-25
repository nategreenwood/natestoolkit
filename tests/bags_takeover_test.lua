-- Bags: opening and closing with the game's own keys and windows, turning it off, other bag addons.

-- Opening, closing, on and off ---------------------------------------------

T("off for a new player: the game keeps its bags", function()
    ns.db.bags = nil; B.Init(); ns.Reload()
    eq(ns.db.bags.enabled, false)
    ToggleAllBags(); Frame()
    ok(GameBagsShown()); ok(not W.IsShown())
end)

for _, combined in ipairs({ false, true }) do
    local mode = combined and " (combined bags)" or " (separate bags)"
    local function TT(name, fn) T(name .. mode, function() Game.combined = combined; fn() end) end

    TT("B, the backpack button and a bag button open and close it", function()
        for _, press in ipairs({ ToggleAllBags, ToggleBackpack, function() ToggleBag(1) end }) do
            press(); ok(not GameBagsShown()); Frame()
            ok(W.IsShown(), "opens"); ok(not GameBagsShown(), "the game's own stay hidden")
            press(); Frame()
            ok(not W.IsShown(), "closes"); ok(not GameBagsShown())
        end
    end)

    TT("a vendor opens it and closes it again", function()
        Game.OpenMerchant(); Frame(); ok(W.IsShown())
        Game.CloseMerchant(); Frame(); ok(not W.IsShown())
        ToggleAllBags(); Frame()
        Game.OpenMerchant(); Frame(); ok(W.IsShown())
        Game.CloseMerchant(); Frame(); ok(W.IsShown(), "it was open before, so it stays")
    end)

    TT("mail right after a vendor", function()
        Game.OpenMerchant(); Frame()
        Game.CloseMerchant(); Game.OpenMail(); Frame()
        ok(W.IsShown())
        Game.CloseMail(); Frame()
        ok(not W.IsShown())
    end)

    TT("Esc closes it without opening the game menu", function()
        ToggleAllBags(); Frame()
        Game.Escape()
        ok(not W.IsShown()); ok(not Game.menuOpened)
        Game.Escape(); ok(Game.menuOpened, "and the next Esc does open it")
    end)

    TT("turned off: the game's bags work again", function()
        ToggleAllBags(); Frame(); ok(W.IsShown())
        SlashCmdList.NATESTOOLKIT("bags off")
        Frame()
        ok(not W.IsShown()); ok(not GameBagsShown())
        ToggleAllBags(); Frame()
        ok(GameBagsShown(), "the game's bags open"); ok(not W.IsShown())
        ToggleAllBags(); Frame(); ok(not GameBagsShown())
        Game.OpenMerchant(); Frame(); ok(GameBagsShown()); Game.CloseMerchant(); Frame(); ok(not GameBagsShown())
        SlashCmdList.NATESTOOLKIT("bags on")
        ToggleAllBags(); Frame()
        ok(W.IsShown()); ok(not GameBagsShown())
    end)

    TT("turned on while the game's bags are open", function()
        SlashCmdList.NATESTOOLKIT("bags off")
        ToggleAllBags(); ok(GameBagsShown())
        SlashCmdList.NATESTOOLKIT("bags on")
        ok(not GameBagsShown())
    end)
end

T("another bag addon keeps the bags", function()
    SlashCmdList.NATESTOOLKIT("bags off")
    Game.addons = { Baganator = true }
    SlashCmdList.NATESTOOLKIT("bags on")
    has(LastChat(), "Baganator is loaded")
    ToggleAllBags(); Frame()
    ok(not W.IsShown()); ok(GameBagsShown(), "nothing of the game's is hidden")
    CloseAllBags()
    ns.db.bags.giveWay = false; ns.Reload()
    ToggleAllBags(); Frame()
    ok(W.IsShown())
end)

T("the bank's bags still open in the game's own frames", function()
    Game.bags[6] = { size = 10, name = "Bank bag" }
    ToggleBag(6); Frame()
    ok(GameBagsShown()); ok(not W.IsShown())
    ToggleAllBags(); Frame()
    ok(W.IsShown()); ok(GameBagsShown(), "both")
end)

T("not when the game doesn't allow it, such as with the whole UI hidden", function()
    local real = ContainerFrame_AllowedToOpenBags
    ContainerFrame_AllowedToOpenBags = function() return false end
    ToggleAllBags(); OpenBag(0); Frame()
    ContainerFrame_AllowedToOpenBags = real
    ok(not W.IsShown())
end)

T("the game's frames get their layer back", function()
    ContainerFrame1:SetFrameStrata("HIGH"); ContainerFrame1:SetFrameLevel(17)
    ns.db.bags.enabled = false; ns.Reload(); ns.db.bags.enabled = true; ns.Reload(); ns.db.bags.enabled = false; ns.Reload()
    eq(ContainerFrame1:GetFrameStrata(), "HIGH"); eq(ContainerFrame1:GetFrameLevel(), 17)
end)

T("with the whole UI hidden, B leaves an open window alone", function()
    ToggleAllBags(); Frame()
    UIParent:Hide()
    ToggleAllBags(); Frame()
    UIParent:Show()
    ok(W.IsShown())
end)

Done()
