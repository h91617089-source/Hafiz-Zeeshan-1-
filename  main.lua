require "import"
import "android.app.*"
import "android.content.*"
import "android.os.*"
import "android.text.*"
import "android.view.*"
import "android.widget.*"
import "android.net.*"
import "android.speech.*"
import "android.speech.tts.*"
import "android.telephony.*"
import "java.net.*"
import "java.io.*"
import "java.util.*"

-- Safe Service Message
pcall(function()
  if service and service.setViewMessage then
    service.setViewMessage("Create by Hafiz Zeeshan")
  end
end)

local function getContext()
  local c = nil
  pcall(function()
    if service then c = service end
  end)
  if not c then
    pcall(function()
      if this then c = this end
    end)
  end
  return c
end

local ctx = getContext()
local mainHandler = Handler(Looper.getMainLooper())

-- Track all dialogs for clean dismissal
local activeDialogs = {
  main = nil,
  specs = nil,
  about = nil,
  credits = nil,
  compSelect = nil,
  compResult = nil,
  fav = nil,
  recent = nil,
  settings = nil
}

local function dismissDialog(key)
  local d = activeDialogs[key]
  if d then
    pcall(function()
      if d.isShowing() then d.dismiss() end
    end)
    activeDialogs[key] = nil
  end
end

local function closeAllDialogs()
  for k, _ in pairs(activeDialogs) do
    dismissDialog(k)
  end
end

local function showDialogSafe(builder, key)
  local dlg = builder.create()
  pcall(function()
    local win = dlg.getWindow()
    if win then
      if Build.VERSION.SDK_INT >= 22 then
        win.setType(2032) -- TYPE_ACCESSIBILITY_OVERLAY
      else
        win.setType(2003) -- TYPE_SYSTEM_ALERT
      end
    end
  end)
  if key then
    dismissDialog(key)
    activeDialogs[key] = dlg
  end
  dlg.show()
  return dlg
end

local function showToast(msg)
  if not ctx then return end
  mainHandler.post(Runnable{
    run = function()
      pcall(function()
        Toast.makeText(ctx, tostring(msg), Toast.LENGTH_SHORT).show()
      end)
    end
  })
end

-- Clean text for screen reader and TTS (no decorative symbols)
local function cleanForSpeech(text)
  if not text then return "" end
  local s = tostring(text)
  s = s:gsub("[=|_*#~^<>%[%]%{%}%鈥⑩槄鈽嗏渽鈿犫潓馃摙馃摬馃搵馃攳馃帳]", " ")
  s = s:gsub("%-%-%-+", " ")
  s = s:gsub("%s+", " ")
  s = s:gsub("^%s+", "")
  s = s:gsub("%s+$", "")
  return s
end

-- Native Android TTS Engine with Play/Stop Toggle
local ttsEngine = nil
local ttsReady = false
local activeTtsButton = nil
local activePlayLabel = "Play"
local activeStopLabel = "Stop"

local function stopTTS()
  pcall(function()
    if ttsEngine then
      ttsEngine.stop()
    end
  end)
  if activeTtsButton then
    local btn = activeTtsButton
    local lbl = activePlayLabel
    mainHandler.post(Runnable{
      run = function()
        pcall(function()
          btn.setText(lbl)
          btn.setContentDescription(lbl)
        end)
      end
    })
    activeTtsButton = nil
  end
end

local function initTTS(langCode, speedMode)
  if not ctx then return end
  if ttsEngine then return end
  pcall(function()
    ttsEngine = TextToSpeech(ctx, TextToSpeech.OnInitListener{
      onInit = function(status)
        if status == TextToSpeech.SUCCESS then
          ttsReady = true
          pcall(function()
            local loc = Locale.US
            if langCode == "ur" then
              loc = Locale("ur", "PK")
            elseif langCode == "hi" then
              loc = Locale("hi", "IN")
            end
            local res = ttsEngine.setLanguage(loc)
            if res == TextToSpeech.LANG_MISSING_DATA or res == TextToSpeech.LANG_NOT_SUPPORTED then
              ttsEngine.setLanguage(Locale.US)
            end
            local rate = 1.0
            if speedMode == "slow" then rate = 0.75
            elseif speedMode == "fast" then rate = 1.35 end
            ttsEngine.setSpeechRate(rate)
            ttsEngine.setOnUtteranceCompletedListener(TextToSpeech.OnUtteranceCompletedListener{
              onUtteranceCompleted = function(uttId)
                if activeTtsButton then
                  local btn = activeTtsButton
                  local lbl = activePlayLabel
                  activeTtsButton = nil
                  mainHandler.post(Runnable{
                    run = function()
                      pcall(function()
                        btn.setText(lbl)
                        btn.setContentDescription(lbl)
                      end)
                    end
                  })
                end
              end
            })
          end)
        end
      end
    })
  end)
end

local function applyTTSSettings(langCode, speedMode)
  if not ttsEngine or not ttsReady then return end
  pcall(function()
    local loc = Locale.US
    if langCode == "ur" then loc = Locale("ur", "PK")
    elseif langCode == "hi" then loc = Locale("hi", "IN") end
    local res = ttsEngine.setLanguage(loc)
    if res == TextToSpeech.LANG_MISSING_DATA or res == TextToSpeech.LANG_NOT_SUPPORTED then
      ttsEngine.setLanguage(Locale.US)
    end
    local rate = 1.0
    if speedMode == "slow" then rate = 0.75
    elseif speedMode == "fast" then rate = 1.35 end
    ttsEngine.setSpeechRate(rate)
  end)
end

local function toggleTTS(text, btn, playLbl, stopLbl)
  if activeTtsButton == btn then
    stopTTS()
    return
  end
  stopTTS()
  if not ttsEngine or not ttsReady then
    showToast("TTS is initializing, please try again.")
    return
  end
  activeTtsButton = btn
  activePlayLabel = playLbl
  activeStopLabel = stopLbl
  pcall(function()
    btn.setText(stopLbl)
    btn.setContentDescription(stopLbl)
    local params = HashMap()
    params.put(TextToSpeech.Engine.KEY_PARAM_UTTERANCE_ID, "bpf_utt_1")
    ttsEngine.speak(cleanForSpeech(text), TextToSpeech.QUEUE_FLUSH, params)
  end)
end

-- Internal Storage Helpers
local function getDataDir()
  local dir = "/sdcard"
  pcall(function()
    if ctx then
      dir = ctx.getFilesDir().getAbsolutePath()
    end
  end)
  return dir
end

local function writeFileSafe(path, content)
  pcall(function()
    local f = io.open(path, "w")
    if f then
      f:write(content)
      f:close()
    end
  end)
end

local function readFileSafe(path)
  local content = nil
  pcall(function()
    local f = io.open(path, "r")
    if f then
      content = f:read("*a")
      f:close()
    end
  end)
  return content
end

local SETTINGS_FILE = getDataDir() .. "/bpf_settings.txt"
local FAV_FILE = getDataDir() .. "/bpf_favorites.txt"
local RECENT_FILE = getDataDir() .. "/bpf_recent.txt"

local settings = {
  lang = "en",
  region = "auto",
  ttsSpeed = "normal"
}

local function loadSettings()
  local data = readFileSafe(SETTINGS_FILE)
  if data then
    local l = data:match("lang=([^\n]+)")
    local r = data:match("region=([^\n]+)")
    local s = data:match("ttsSpeed=([^\n]+)")
    if l and (l == "en" or l == "ur" or l == "hi") then settings.lang = l end
    if r and (r == "auto" or r == "global" or r == "pk" or r == "in" or r == "us" or r == "uk") then settings.region = r end
    if s and (s == "slow" or s == "normal" or s == "fast") then settings.ttsSpeed = s end
  end
end

local function saveSettings()
  local txt = "lang=" .. settings.lang .. "\nregion=" .. settings.region .. "\nttsSpeed=" .. settings.ttsSpeed .. "\n"
  writeFileSafe(SETTINGS_FILE, txt)
end

loadSettings()
initTTS(settings.lang, settings.ttsSpeed)

-- Auto-Detect Country
local function detectCountryCode()
  local iso = ""
  pcall(function()
    if ctx then
      local tm = ctx.getSystemService(Context.TELEPHONY_SERVICE)
      if tm then
        local netIso = tm.getNetworkCountryIso()
        if netIso and #netIso >= 2 then iso = netIso:upper() end
      end
    end
  end)
  if iso == "" then
    pcall(function()
      local loc = Locale.getDefault().getCountry()
      if loc and #loc >= 2 then iso = loc:upper() end
    end)
  end
  if iso == "PK" then return "pk"
  elseif iso == "IN" then return "in"
  elseif iso == "US" then return "us"
  elseif iso == "GB" or iso == "UK" then return "uk"
  else return "global" end
end

local function getEffectiveRegion()
  if settings.region == "auto" then
    return detectCountryCode()
  end
  return settings.region
end

-- Favorites & Recent Storage
local favorites = {}
local recentSearches = {}

local function loadFavorites()
  favorites = {}
  local data = readFileSafe(FAV_FILE)
  if data then
    for line in data:gmatch("[^\n]+") do
      local t, p, s, u, d = line:match("^(.-)\t(.-)\t(.-)\t(.-)\t(.*)$")
      if t and u then
        table.insert(favorites, { title = t, price = p, store = s, url = u, details = d })
      end
    end
  end
end

local function saveFavorites()
  local lines = {}
  for _, item in ipairs(favorites) do
    local t = (item.title or ""):gsub("[\t\n\r]", " ")
    local p = (item.price or ""):gsub("[\t\n\r]", " ")
    local s = (item.store or ""):gsub("[\t\n\r]", " ")
    local u = (item.url or ""):gsub("[\t\n\r]", " ")
    local d = (item.details or ""):gsub("[\t\r]", " ")
    d = d:gsub("\n", " ")
    table.insert(lines, t .. "\t" .. p .. "\t" .. s .. "\t" .. u .. "\t" .. d)
  end
  writeFileSafe(FAV_FILE, table.concat(lines, "\n"))
end

local function loadRecent()
  recentSearches = {}
  local data = readFileSafe(RECENT_FILE)
  if data then
    for line in data:gmatch("[^\n]+") do
      if #line > 0 then table.insert(recentSearches, line) end
    end
  end
end

local function addRecent(q)
  if not q or #q == 0 then return end
  local newList = { q }
  for _, item in ipairs(recentSearches) do
    if item:lower() ~= q:lower() and #newList < 8 then
      table.insert(newList, item)
    end
  end
  recentSearches = newList
  writeFileSafe(RECENT_FILE, table.concat(recentSearches, "\n"))
end

loadFavorites()
loadRecent()

-- Localization Strings (Zero Decorative Symbols)
local STR = {
  en = {
    appTitle = "Blind Price Finder by Hafiz Zeeshan",
    devStatus = "Create by Hafiz Zeeshan",
    regionLabel = "Active Region: ",
    favBtn = "Favorites",
    recentBtn = "Recent",
    settingsBtn = "Settings",
    aboutBtn = "About",
    searchHintPrefix = "Example: ",
    budgetHint = "Max budget (optional)",
    pasteBtn = "Paste",
    voiceBtn = "Voice Mic",
    searchBtn = "Search",
    compareBtn = "Compare 2",
    closeBtn = "Close",
    statusReady = "Ready. Select a category or type a product name to search.",
    statusSearching = "Searching live prices and specifications. Please wait.",
    statusNoQuery = "Please enter a product name first.",
    statusNoResults = "No matching products found. Try a simpler name or All Products.",
    statusFound = "Found %d results, sorted from lowest to highest price.",
    listening = "Listening. Speak product name now.",
    voiceError = "Voice recognition failed. Please try again.",
    pasted = "Text pasted.",
    emptyClip = "Clipboard is empty.",
    detailsTitle = "Product Details",
    playRead = "Play Details",
    stopRead = "Stop Reading",
    orderWebsite = "Order on Website",
    addFav = "Add to Favorites",
    addedFav = "Added to Favorites.",
    shareBtn = "Share",
    copyBtn = "Copy",
    copied = "Copied to clipboard.",
    priceLabel = "Price",
    storeLabel = "Store",
    availLabel = "Availability",
    availCheck = "Available, check store page",
    warrantyLabel = "Warranty and Note",
    warrantyCheck = "Standard warranty, verify on store page",
    ramLabel = "RAM (Speed)",
    storageLabel = "Storage (Space)",
    batteryLabel = "Battery (Backup)",
    displayLabel = "Screen Display",
    cameraLabel = "Camera",
    processorLabel = "Processor",
    osLabel = "Operating System",
    highlightsLabel = "Key Details",
    ramExplain = "Helps run apps smoothly without hanging.",
    storageExplain = "Space to save photos, videos, and apps.",
    batteryExplain = "Larger mAh gives longer backup time.",
    cameraExplain = "Higher MP gives clearer photos.",
    dealWarningTitle = "Deal Safety Notice",
    dealWarningUsed = "This listing may be used, refurbished, or a copy. Check carefully before ordering.",
    dealWarningLow = "The price is unusually low. Verify seller ratings and product authenticity.",
    compareTitle = "Compare Two Products",
    needTwo = "At least 2 search results are needed to compare.",
    selectFirst = "Select First Product",
    selectSecond = "Select Second Product",
    compareNow = "Compare Now",
    comparing = "Comparing selected products. Please wait.",
    compareResultTitle = "Comparison Result",
    cheaperSummary = "Cheaper Option: %s at %s for %s.",
    orderCheaper = "Order Cheaper Option",
    favTitle = "Saved Favorites",
    favEmpty = "No favorites saved yet.",
    favHelp = "Tap an item to view details. Long press an item to delete.",
    delFavTitle = "Delete Favorite",
    delFavMsg = "Do you want to remove this item from Favorites?",
    cancel = "Cancel",
    ok = "OK",
    deleted = "Removed from Favorites.",
    recentTitle = "Recent Searches",
    recentEmpty = "No recent searches yet.",
    clearBtn = "Clear All",
    settingsTitle = "Settings",
    langLabel = "Extension Language",
    regLabel = "Store Region",
    speedLabel = "Speech Speed",
    saveBtn = "Save Settings",
    saved = "Settings saved.",
    aboutHeadingDetails = "About Extension",
    aboutDetailsText = "Blind Price Finder by Hafiz Zeeshan helps blind and visually impaired users search real-time product prices, compare options, and listen to detailed specifications cleanly without visual clutter.",
    aboutHeadingHowTo = "How to Use",
    aboutHowToText = "1. Select a product category or keep All Products.\n2. Type, paste, or speak the product name using Voice Mic.\n3. Tap Search to load prices from lowest to highest.\n4. Tap any result to hear details, save to Favorites, or order directly on the website.\n5. Use Compare 2 to compare any two products in a dedicated window.",
    aboutHeadingContact = "Contact Developer",
    contactDevBtn = "Contact Developer",
    contactMsg = "Hello Hafiz Zeeshan, I am using Blind Price Finder extension and want to contact you.",
    aboutHeadingCredits = "Developer Credits",
    devCreditsBtn = "Developer Credits",
    creditsTitle = "Developer Credits",
    creditsBody = "Developer: Hafiz Zeeshan\nIdea: Muhammad Aftab\nHelper: Hafiz Hashmat",
    categories = {
      "All Products",
      "Mobiles and Smartphones",
      "Laptops and Computers",
      "Tablets and iPads",
      "Smartwatches and Audio",
      "TVs and Home Appliances",
      "Cameras and Gaming",
      "Fashion, Shoes and Watches",
      "Grocery and Kitchen",
      "Books and Stationery"
    },
    examples = {
      "Samsung Galaxy A55 or Dell Laptop",
      "Infinix Smart 8 or iPhone 15",
      "HP Core i5 12th Gen or MacBook Air",
      "Samsung Tab A9 or iPad 10th Gen",
      "Apple Watch or JBL Bluetooth Earbuds",
      "TCL 43 Inch LED TV or Haier Inverter AC",
      "Sony PlayStation 5 or Canon EOS Camera",
      "Men Running Shoes or Leather Watch",
      "Tapal Tea 900g or Cooking Oil 5 Liter",
      "Oxford Dictionary or Geometry Box"
    }
  },
  ur = {
    appTitle = "亘賱丕卅賳趫 倬乇丕卅爻 賮丕卅賳趫乇 丕夭 丨丕賮馗 匕蹖卮丕賳",
    devStatus = "鬲禺賱蹖賯 丕夭 丨丕賮馗 匕蹖卮丕賳",
    regionLabel = "賲賵噩賵丿蹃 毓賱丕賯蹃: ",
    favBtn = "倬爻賳丿蹖丿蹃",
    recentBtn = "丨丕賱蹖蹃 鬲賱丕卮",
    settingsBtn = "爻蹖俟賳诏夭",
    aboutBtn = "鬲毓丕乇賮",
    searchHintPrefix = "賲孬丕賱: ",
    budgetHint = "夭蹖丕丿蹃 爻蹝 夭蹖丕丿蹃 亘噩俟 (丕禺鬲蹖丕乇蹖)",
    pasteBtn = "倬蹖爻俟",
    voiceBtn = "賵丕卅爻 賲丕卅蹖讴",
    searchBtn = "鬲賱丕卮 讴乇蹖诤",
    compareBtn = "賲賵丕夭賳蹃 讴乇蹖诤",
    closeBtn = "亘賳丿 讴乇蹖诤",
    statusReady = "鬲蹖丕乇 蹃蹝蹟 讴蹖俟蹖诏乇蹖 賲賳鬲禺亘 讴乇蹖诤 蹖丕 倬乇賵趫讴俟 讴丕 賳丕賲 賱讴诰 讴乇 鬲賱丕卮 讴乇蹖诤蹟",
    statusSearching = "賱丕卅蹖賵 賯蹖賲鬲蹖诤 丕賵乇 鬲賮氐蹖賱丕鬲 鬲賱丕卮 讴蹖 噩丕 乇蹃蹖 蹃蹖诤蹟 亘乇丕蹃 讴乇賲 丕賳鬲馗丕乇 讴乇蹖诤蹟",
    statusNoQuery = "亘乇丕蹃 讴乇賲 倬蹃賱蹝 倬乇賵趫讴俟 讴丕 賳丕賲 丿乇噩 讴乇蹖诤蹟",
    statusNoResults = "讴賵卅蹖 賲鬲毓賱賯蹃 倬乇賵趫讴俟 賳蹃蹖诤 賲賱丕蹟 丌爻丕賳 賳丕賲 蹖丕 鬲賲丕賲 倬乇賵趫讴俟爻 讴蹝 爻丕鬲诰 丿賵亘丕乇蹃 讴賵卮卮 讴乇蹖诤蹟",
    statusFound = "%d 賳鬲丕卅噩 賲賱蹝貙 讴賲 賯蹖賲鬲 爻蹝 夭蹖丕丿蹃 賯蹖賲鬲 讴蹝 賲胤丕亘賯 鬲乇鬲蹖亘 丿蹖蹝 诏卅蹝 蹃蹖诤蹟",
    listening = "丌賵丕夭 爻賳蹖 噩丕 乇蹃蹖 蹃蹝蹟 丕亘 倬乇賵趫讴俟 讴丕 賳丕賲 亘賵賱蹖诤蹟",
    voiceError = "丌賵丕夭 倬蹃趩丕賳賳蹝 賲蹖诤 賲爻卅賱蹃 丌蹖丕蹟 丿賵亘丕乇蹃 讴賵卮卮 讴乇蹖诤蹟",
    pasted = "鬲丨乇蹖乇 倬蹖爻俟 蹃賵 诏卅蹖蹟",
    emptyClip = "讴賱倬 亘賵乇趫 禺丕賱蹖 蹃蹝蹟",
    detailsTitle = "倬乇賵趫讴俟 讴蹖 鬲賮氐蹖賱丕鬲",
    playRead = "鬲賮氐蹖賱 爻賳蹖诤",
    stopRead = "倬趹诰賳丕 乇賵讴蹖诤",
    orderWebsite = "賵蹖亘 爻丕卅俟 爻蹝 丌乇趫乇 讴乇蹖诤",
    addFav = "倬爻賳丿蹖丿蹃 賲蹖诤 卮丕賲賱 讴乇蹖诤",
    addedFav = "倬爻賳丿蹖丿蹃 賲蹖诤 卮丕賲賱 讴乇 丿蹖丕 诏蹖丕蹟",
    shareBtn = "卮蹖卅乇 讴乇蹖诤",
    copyBtn = "讴丕倬蹖 讴乇蹖诤",
    copied = "鬲賮氐蹖賱丕鬲 讴丕倬蹖 蹃賵 诏卅蹖诤蹟",
    priceLabel = "賯蹖賲鬲",
    storeLabel = "丕爻俟賵乇",
    availLabel = "丿爻鬲蹖丕亘蹖",
    availCheck = "丿爻鬲蹖丕亘 蹃蹝貙 賵蹖亘 爻丕卅俟 倬乇 鬲氐丿蹖賯 讴乇蹖诤",
    warrantyLabel = "賵丕乇賳俟蹖 丕賵乇 毓賱丕賯丕卅蹖 賳賵俟",
    warrantyCheck = "賲毓蹖丕乇蹖 賵丕乇賳俟蹖貙 丕爻俟賵乇 讴蹝 氐賮丨蹝 倬乇 丿蹖讴诰蹖诤",
    ramLabel = "乇蹖賲 (乇賮鬲丕乇)",
    storageLabel = "丕爻俟賵乇蹖噩 (噩诏蹃)",
    batteryLabel = "亘蹖俟乇蹖 (亘蹖讴 丕倬)",
    displayLabel = "丕爻讴乇蹖賳",
    cameraLabel = "讴蹖賲乇蹃",
    processorLabel = "倬乇賵爻蹖爻乇",
    osLabel = "丌倬乇蹖俟賳诏 爻爻俟賲",
    highlightsLabel = "丕蹃賲 鬲賮氐蹖賱丕鬲",
    ramExplain = "丕蹖倬爻 讴賵 亘睾蹖乇 乇讴蹝 鬲蹖夭蹖 爻蹝 趩賱丕賳蹝 賲蹖诤 賲丿丿 丿蹖鬲蹖 蹃蹝蹟",
    storageExplain = "鬲氐丕賵蹖乇貙 賵蹖趫蹖賵夭 丕賵乇 丕蹖倬爻 賲丨賮賵馗 讴乇賳蹝 讴蹖 噩诏蹃蹟",
    batteryExplain = "夭蹖丕丿蹃 丕蹖賲 丕蹝 丕蹖趩 爻蹝 亘蹖俟乇蹖 丿蹖乇 鬲讴 趩賱鬲蹖 蹃蹝蹟",
    cameraExplain = "夭蹖丕丿蹃 賲蹖诏丕 倬讴爻賱 爻蹝 鬲氐賵蹖乇 氐丕賮 丌鬲蹖 蹃蹝蹟",
    dealWarningTitle = "禺乇蹖丿丕乇蹖 讴蹖 丕丨鬲蹖丕胤",
    dealWarningUsed = "蹖蹃 倬乇賵趫讴俟 丕爻鬲毓賲丕賱 卮丿蹃貙 乇蹖賮乇亘卮趫 蹖丕 讴丕倬蹖 蹃賵 爻讴鬲蹖 蹃蹝蹟 丌乇趫乇 爻蹝 倬蹃賱蹝 丕趩诰蹖 胤乇丨 噩丕賳趩 賱蹖诤蹟",
    dealWarningLow = "賯蹖賲鬲 睾蹖乇 賲毓賲賵賱蹖 胤賵乇 倬乇 讴賲 蹃蹝蹟 亘蹖趩賳蹝 賵丕賱蹝 讴蹖 乇蹖俟賳诏 丕賵乇 丕氐賱 蹃賵賳蹝 讴蹖 鬲氐丿蹖賯 讴乇蹖诤蹟",
    compareTitle = "丿賵 倬乇賵趫讴俟爻 讴丕 賲賵丕夭賳蹃",
    needTwo = "賲賵丕夭賳蹃 讴乇賳蹝 讴蹝 賱蹖蹝 讴賲 丕夭 讴賲 2 賳鬲丕卅噩 囟乇賵乇蹖 蹃蹖诤蹟",
    selectFirst = "倬蹃賱丕 倬乇賵趫讴俟 賲賳鬲禺亘 讴乇蹖诤",
    selectSecond = "丿賵爻乇丕 倬乇賵趫讴俟 賲賳鬲禺亘 讴乇蹖诤",
    compareNow = "賲賵丕夭賳蹃 丿蹖讴诰蹖诤",
    comparing = "賲賳鬲禺亘 倬乇賵趫讴俟爻 讴丕 賲賵丕夭賳蹃 讴蹖丕 噩丕 乇蹃丕 蹃蹝蹟 丕賳鬲馗丕乇 讴乇蹖诤蹟",
    compareResultTitle = "賲賵丕夭賳蹃 讴丕 賳鬲蹖噩蹃",
    cheaperSummary = "爻爻鬲丕 丌倬卮賳: %s貙 丕爻俟賵乇 %s貙 賯蹖賲鬲 %s蹟",
    orderCheaper = "爻爻鬲丕 倬乇賵趫讴俟 丌乇趫乇 讴乇蹖诤",
    favTitle = "賲丨賮賵馗 倬爻賳丿蹖丿蹃 倬乇賵趫讴俟爻",
    favEmpty = "丕亘诰蹖 讴賵卅蹖 倬爻賳丿蹖丿蹃 倬乇賵趫讴俟 賲丨賮賵馗 賳蹃蹖诤 蹃蹝蹟",
    favHelp = "鬲賮氐蹖賱 丿蹖讴诰賳蹝 讴蹝 賱蹖蹝 俟蹖倬 讴乇蹖诤蹟 丨匕賮 讴乇賳蹝 讴蹝 賱蹖蹝 丿亘丕 讴乇 乇讴诰蹖诤蹟",
    delFavTitle = "倬爻賳丿蹖丿蹃 爻蹝 丨匕賮 讴乇蹖诤",
    delFavMsg = "讴蹖丕 丌倬 丕爻 倬乇賵趫讴俟 讴賵 倬爻賳丿蹖丿蹃 賮蹃乇爻鬲 爻蹝 蹃俟丕賳丕 趩丕蹃鬲蹝 蹃蹖诤責",
    cancel = "賲賳爻賵禺",
    ok = "俟诰蹖讴 蹃蹝",
    deleted = "倬爻賳丿蹖丿蹃 爻蹝 蹃俟丕 丿蹖丕 诏蹖丕蹟",
    recentTitle = "丨丕賱蹖蹃 鬲賱丕卮",
    recentEmpty = "丕亘诰蹖 讴賵卅蹖 丨丕賱蹖蹃 鬲賱丕卮 賲賵噩賵丿 賳蹃蹖诤蹟",
    clearBtn = "爻亘 氐丕賮 讴乇蹖诤",
    settingsTitle = "爻蹖俟賳诏夭",
    langLabel = "丕蹖讴爻俟蹖賳卮賳 讴蹖 夭亘丕賳",
    regLabel = "丕爻俟賵乇 讴丕 毓賱丕賯蹃",
    speedLabel = "丌賵丕夭 讴蹖 乇賮鬲丕乇",
    saveBtn = "爻蹖俟賳诏夭 賲丨賮賵馗 讴乇蹖诤",
    saved = "爻蹖俟賳诏夭 賲丨賮賵馗 蹃賵 诏卅蹖诤蹟",
    aboutHeadingDetails = "丕蹖讴爻俟蹖賳卮賳 讴蹖 鬲賮氐蹖賱",
    aboutDetailsText = "亘賱丕卅賳趫 倬乇丕卅爻 賮丕卅賳趫乇 丕夭 丨丕賮馗 匕蹖卮丕賳 賳丕亘蹖賳丕 丕賵乇 讴賲夭賵乇 亘蹖賳丕卅蹖 賵丕賱蹝 氐丕乇賮蹖賳 讴蹝 賱蹖蹝 亘賳丕蹖丕 诏蹖丕 蹃蹝 鬲丕讴蹃 賵蹃 亘睾蹖乇 讴爻蹖 乇讴丕賵俟 讴蹝 丨賯蹖賯蹖 賯蹖賲鬲蹖诤 鬲賱丕卮 讴乇 爻讴蹖诤貙 賲賵丕夭賳蹃 讴乇 爻讴蹖诤 丕賵乇 賲讴賲賱 鬲賮氐蹖賱丕鬲 爻賳 爻讴蹖诤蹟",
    aboutHeadingHowTo = "丕爻鬲毓賲丕賱 讴丕 胤乇蹖賯蹃",
    aboutHowToText = "1蹟 讴蹖俟蹖诏乇蹖 賲賳鬲禺亘 讴乇蹖诤 蹖丕 鬲賲丕賲 倬乇賵趫讴俟爻 乇蹃賳蹝 丿蹖诤蹟\n2蹟 倬乇賵趫讴俟 讴丕 賳丕賲 賱讴诰蹖诤貙 倬蹖爻俟 讴乇蹖诤 蹖丕 賲丕卅蹖讴 爻蹝 亘賵賱蹖诤蹟\n3蹟 鬲賱丕卮 讴蹝 亘俟賳 倬乇 讴賱讴 讴乇蹖诤 鬲丕讴蹃 讴賲 爻蹝 夭蹖丕丿蹃 賯蹖賲鬲 讴蹝 賳鬲丕卅噩 丌 噩丕卅蹖诤蹟\n4蹟 讴爻蹖 亘诰蹖 倬乇賵趫讴俟 倬乇 讴賱讴 讴乇 讴蹝 鬲賮氐蹖賱 爻賳蹖诤貙 倬爻賳丿蹖丿蹃 賲蹖诤 卮丕賲賱 讴乇蹖诤 蹖丕 賵蹖亘 爻丕卅俟 爻蹝 丌乇趫乇 讴乇蹖诤蹟\n5蹟 丿賵 倬乇賵趫讴俟爻 讴丕 賲賵丕夭賳蹃 讴乇賳蹝 讴蹝 賱蹖蹝 賲賵丕夭賳蹃 亘俟賳 丕爻鬲毓賲丕賱 讴乇蹖诤蹟",
    aboutHeadingContact = "趫賵蹖賱倬乇 爻蹝 乇丕亘胤蹃",
    contactDevBtn = "趫賵蹖賱倬乇 爻蹝 乇丕亘胤蹃 讴乇蹖诤",
    contactMsg = "丕賱爻賱丕賲 毓賱蹖讴賲 丨丕賮馗 匕蹖卮丕賳貙 賲蹖诤 亘賱丕卅賳趫 倬乇丕卅爻 賮丕卅賳趫乇 丕蹖讴爻俟蹖賳卮賳 丕爻鬲毓賲丕賱 讴乇 乇蹃丕 蹃賵诤 丕賵乇 丌倬 爻蹝 乇丕亘胤蹃 讴乇賳丕 趩丕蹃鬲丕 蹃賵诤蹟",
    aboutHeadingCredits = "趫賵蹖賱倬乇 讴乇蹖趫俟爻",
    devCreditsBtn = "趫賵蹖賱倬乇 讴乇蹖趫俟爻",
    creditsTitle = "趫賵蹖賱倬乇 讴乇蹖趫俟爻",
    creditsBody = "趫賵蹖賱倬乇: 丨丕賮馗 匕蹖卮丕賳\n丌卅蹖趫蹖丕: 賲丨賲丿 丌賮鬲丕亘\n蹃蹖賱倬乇: 丨丕賮馗 丨卮賲鬲",
    categories = {
      "鬲賲丕賲 倬乇賵趫讴俟爻",
      "賲賵亘丕卅賱 丕賵乇 丕爻賲丕乇俟 賮賵賳夭",
      "賱蹖倬 俟丕倬 丕賵乇 讴賲倬蹖賵俟乇夭",
      "俟蹖亘賱俟爻 丕賵乇 丌卅蹖 倬蹖趫",
      "丕爻賲丕乇俟 賵丕趩 丕賵乇 丌趫蹖賵",
      "俟蹖 賵蹖 丕賵乇 诏诰乇蹖賱賵 丌賱丕鬲",
      "讴蹖賲乇蹃 丕賵乇 诏蹖賲賳诏",
      "賮蹖卮賳貙 噩賵鬲蹝 丕賵乇 诏诰趹蹖丕诤",
      "诏乇賵爻乇蹖 丕賵乇 讴趩賳",
      "讴鬲丕亘蹖诤 丕賵乇 丕爻俟蹖卮賳乇蹖"
    },
    examples = {
      "Samsung Galaxy A55 蹖丕 Dell Laptop",
      "Infinix Smart 8 蹖丕 iPhone 15",
      "HP Core i5 12th Gen 蹖丕 MacBook Air",
      "Samsung Tab A9 蹖丕 iPad 10th Gen",
      "Apple Watch 蹖丕 JBL Earbuds",
      "TCL 43 Inch LED TV 蹖丕 Haier AC",
      "PlayStation 5 蹖丕 Canon Camera",
      "Men Running Shoes 蹖丕 Watch",
      "Tapal Tea 900g 蹖丕 Cooking Oil",
      "Oxford Dictionary 蹖丕 Geometry Box"
    }
  },
  hi = {
    appTitle = "啶啶侧ぞ啶囙啶� 啶啶班ぞ啶囙じ 啶ぞ啶囙啶∴ぐ 啶ぞ啶� 啶灌ぞ啶た啶� 啶溹啶多ぞ啶�",
    devStatus = "啶ㄠた啶班啶ぞ啶むぞ 啶灌ぞ啶た啶� 啶溹啶多ぞ啶�",
    regionLabel = "啶膏啷嵿ぐ啶苦く 啶曕啶粪啶む啶�: ",
    favBtn = "啶じ啶傕う啷�啶︵ぞ",
    recentBtn = "啶灌ぞ啶� 啶曕 啶栢啶�",
    settingsBtn = "啶膏啶熰た啶傕啷嵿じ",
    aboutBtn = "啶ぐ啶苦啶�",
    searchHintPrefix = "啶夃う啶距す啶班ぃ: ",
    budgetHint = "啶呧ぇ啶苦啶むぎ 啶啶� (啶掂啶曕げ啷嵿お啶苦)",
    pasteBtn = "啶啶膏啶�",
    voiceBtn = "啶掂啶囙じ 啶ぞ啶囙",
    searchBtn = "啶栢啶溹啶�",
    compareBtn = "啶む啶侧え啶� 啶曕ぐ啷囙",
    closeBtn = "啶啶� 啶曕ぐ啷囙",
    statusReady = "啶む啶ぞ啶� 啶灌啷� 啶多啶班啶｀ 啶氞啶ㄠ啶� 啶ぞ 啶夃い啷嵿お啶距う 啶曕ぞ 啶ㄠぞ啶� 啶侧た啶栢啶� 啶栢啶溹啶傕イ",
    statusSearching = "啶侧ぞ啶囙さ 啶曕啶い啷囙 啶斷ぐ 啶掂た啶掂ぐ啶� 啶栢啶溹 啶溹ぞ 啶班す啷� 啶灌啶傕イ 啶曕啶く啶� 啶啶班い啷�啶曕啶粪ぞ 啶曕ぐ啷囙啷�",
    statusNoQuery = "啶曕啶く啶� 啶す啶侧 啶夃い啷嵿お啶距う 啶曕ぞ 啶ㄠぞ啶� 啶︵ぐ啷嵿 啶曕ぐ啷囙啷�",
    statusNoResults = "啶曕啶� 啶た啶侧い啶�-啶溹啶侧い啶� 啶夃い啷嵿お啶距う 啶ㄠす啷�啶� 啶た啶侧ぞ啷� 啶膏ぐ啶� 啶ㄠぞ啶� 啶膏 啶啶班く啶距じ 啶曕ぐ啷囙啷�",
    statusFound = "%d 啶ぐ啶苦ぃ啶距ぎ 啶た啶侧, 啶曕ぎ 啶膏 啶呧ぇ啶苦 啶曕啶い 啶曕 啶曕啶班ぎ 啶啶傕イ",
    listening = "啶膏啶� 啶班す啶� 啶灌啷� 啶呧が 啶夃い啷嵿お啶距う 啶曕ぞ 啶ㄠぞ啶� 啶啶侧啶傕イ",
    voiceError = "啶嗋さ啶距 啶す啶氞ぞ啶ㄠえ啷� 啶啶� 啶膏ぎ啶膏啶ぞ 啶嗋啷� 啶た啶� 啶膏 啶啶班く啶距じ 啶曕ぐ啷囙啷�",
    pasted = "啶熰啶曕啶膏啶� 啶啶膏啶� 啶灌 啶椸く啶距イ",
    emptyClip = "啶曕啶侧た啶が啷嬥ぐ啷嵿ぁ 啶栢ぞ啶侧 啶灌啷�",
    detailsTitle = "啶夃い啷嵿お啶距う 啶掂た啶掂ぐ啶�",
    playRead = "啶掂た啶掂ぐ啶� 啶膏啶ㄠ啶�",
    stopRead = "啶あ啶监え啶� 啶班啶曕啶�",
    orderWebsite = "啶掂啶じ啶距啶� 啶膏 啶戉ぐ啷嵿ぁ啶� 啶曕ぐ啷囙",
    addFav = "啶じ啶傕う啷�啶︵ぞ 啶啶� 啶溹啶∴ぜ啷囙",
    addedFav = "啶じ啶傕う啷�啶︵ぞ 啶啶� 啶溹啶∴ぜ啶� 啶椸く啶距イ",
    shareBtn = "啶多啶ぐ 啶曕ぐ啷囙",
    copyBtn = "啶曕啶 啶曕ぐ啷囙",
    copied = "啶曕啶侧た啶が啷嬥ぐ啷嵿ぁ 啶ぐ 啶曕啶 啶灌 啶椸く啶距イ",
    priceLabel = "啶曕啶い",
    storeLabel = "啶膏啶熰啶�",
    availLabel = "啶夃お啶侧が啷嵿ぇ啶むぞ",
    availCheck = "啶夃お啶侧が啷嵿ぇ 啶灌, 啶掂啶じ啶距啶� 啶ぐ 啶溹ぞ啶傕啷囙",
    warrantyLabel = "啶掂ぞ啶班啶熰 啶斷ぐ 啶ㄠ啶�",
    warrantyCheck = "啶ぞ啶ㄠ 啶掂ぞ啶班啶熰, 啶膏啶熰啶� 啶啶� 啶ぐ 啶溹ぞ啶傕啷囙",
    ramLabel = "啶班啶� (啶椸い啶�)",
    storageLabel = "啶膏啶熰啶班啶� (啶溹啶�)",
    batteryLabel = "啶啶熰ぐ啷� (啶啶曕啶�)",
    displayLabel = "啶膏啶曕啶班啶�",
    cameraLabel = "啶曕啶ぐ啶�",
    processorLabel = "啶啶班啶膏啶膏ぐ",
    osLabel = "啶戉お啶班啶熰た啶傕 啶膏た啶膏啶熰ぎ",
    highlightsLabel = "啶啶栢啶� 啶掂た啶掂ぐ啶�",
    ramExplain = "啶愢お啷嵿じ 啶曕 啶た啶ㄠぞ 啶班啶曕 啶む啶� 啶氞げ啶距え啷� 啶啶� 啶う啶� 啶曕ぐ啶むぞ 啶灌啷�",
    storageExplain = "啶啶熰, 啶掂啶∴た啶 啶斷ぐ 啶愢お啷嵿じ 啶膏す啷囙啶ㄠ 啶曕 啶溹啶灌イ",
    batteryExplain = "啶呧ぇ啶苦 啶忇ぎ啶忇啶� 啶膏 啶啶熰ぐ啷� 啶侧啶 啶膏ぎ啶� 啶む 啶氞げ啶む 啶灌啷�",
    cameraExplain = "啶呧ぇ啶苦 啶忇ぎ啶 啶膏 啶膏ぞ啶� 啶啶熰 啶嗋い啷� 啶灌啷�",
    dealWarningTitle = "啶栢ぐ啷�啶︵ぞ啶班 啶膏ぞ啶掂ぇ啶距え啷�",
    dealWarningUsed = "啶す 啶夃い啷嵿お啶距う 啶啶班ぞ啶ㄠぞ, 啶班た啶ぐ啷嵿が啶苦ざ啷嵿ぁ 啶ぞ 啶曕啶 啶灌 啶膏啶むぞ 啶灌啷� 啶戉ぐ啷嵿ぁ啶� 啶膏 啶す啶侧 啶溹ぞ啶傕 啶侧啶傕イ",
    dealWarningLow = "啶曕啶い 啶膏ぞ啶ぞ啶ㄠ啶� 啶膏 啶す啷佮い 啶曕ぎ 啶灌啷� 啶掂た啶曕啶班啶むぞ 啶曕 啶班啶熰た啶傕 啶斷ぐ 啶呧じ啶侧 啶灌啶ㄠ 啶曕 啶溹ぞ啶傕 啶曕ぐ啷囙啷�",
    compareTitle = "啶︵ 啶夃い啷嵿お啶距う啷嬥 啶曕 啶む啶侧え啶�",
    needTwo = "啶む啶侧え啶� 啶曕 啶侧た啶� 啶曕ぎ 啶膏 啶曕ぎ 2 啶ぐ啶苦ぃ啶距ぎ 啶嗋さ啶多啶 啶灌啶傕イ",
    selectFirst = "啶す啶侧ぞ 啶夃い啷嵿お啶距う 啶氞啶ㄠ啶�",
    selectSecond = "啶︵啶膏ぐ啶� 啶夃い啷嵿お啶距う 啶氞啶ㄠ啶�",
    compareNow = "啶む啶侧え啶� 啶︵啶栢啶�",
    comparing = "啶氞く啶ㄠた啶� 啶夃い啷嵿お啶距う啷嬥 啶曕 啶む啶侧え啶� 啶曕 啶溹ぞ 啶班す啷� 啶灌啷� 啶啶班い啷�啶曕啶粪ぞ 啶曕ぐ啷囙啷�",
    compareResultTitle = "啶む啶侧え啶� 啶ぐ啶苦ぃ啶距ぎ",
    cheaperSummary = "啶膏じ啷嵿い啶� 啶掂た啶曕げ啷嵿お: %s, 啶膏啶熰啶� %s, 啶曕啶い %s啷�",
    orderCheaper = "啶膏じ啷嵿い啶� 啶夃い啷嵿お啶距う 啶戉ぐ啷嵿ぁ啶� 啶曕ぐ啷囙",
    favTitle = "啶膏す啷囙啷� 啶椸 啶じ啶傕う啷�啶︵ぞ",
    favEmpty = "啶呧き啷� 啶曕啶� 啶じ啶傕う啷�啶︵ぞ 啶膏す啷囙啶� 啶ㄠす啷�啶� 啶椸く啶� 啶灌啷�",
    favHelp = "啶掂た啶掂ぐ啶� 啶︵啶栢え啷� 啶曕 啶侧た啶� 啶熰啶� 啶曕ぐ啷囙啷� 啶灌啶距え啷� 啶曕 啶侧た啶� 啶︵が啶距啶� 啶班啷囙啷�",
    delFavTitle = "啶じ啶傕う啷�啶︵ぞ 啶灌啶距啶�",
    delFavMsg = "啶曕啶ぞ 啶嗋お 啶囙じ 啶夃い啷嵿お啶距う 啶曕 啶じ啶傕う啷�啶︵ぞ 啶膏 啶灌啶距え啶� 啶氞ぞ啶灌い啷� 啶灌啶�?",
    cancel = "啶班う啷嵿う 啶曕ぐ啷囙",
    ok = "啶犩啶� 啶灌",
    deleted = "啶じ啶傕う啷�啶︵ぞ 啶膏 啶灌啶� 啶︵た啶ぞ 啶椸く啶距イ",
    recentTitle = "啶灌ぞ啶� 啶曕 啶栢啶溹啶�",
    recentEmpty = "啶呧き啷� 啶曕啶� 啶灌ぞ啶� 啶曕 啶栢啶� 啶ㄠす啷�啶� 啶灌啷�",
    clearBtn = "啶膏き啷� 啶膏ぞ啶� 啶曕ぐ啷囙",
    settingsTitle = "啶膏啶熰た啶傕啷嵿じ",
    langLabel = "啶忇啷嵿じ啶熰啶傕ざ啶� 啶ぞ啶粪ぞ",
    regLabel = "啶膏啶熰啶� 啶曕啶粪啶む啶�",
    speedLabel = "啶啶侧え啷� 啶曕 啶椸い啶�",
    saveBtn = "啶膏啶熰た啶傕啷嵿じ 啶膏す啷囙啷囙",
    saved = "啶膏啶熰た啶傕啷嵿じ 啶膏す啷囙啷� 啶椸啶傕イ",
    aboutHeadingDetails = "啶忇啷嵿じ啶熰啶傕ざ啶� 啶曕 啶ぞ啶班 啶啶�",
    aboutDetailsText = "啶啶侧ぞ啶囙啶� 啶啶班ぞ啶囙じ 啶ぞ啶囙啶∴ぐ 啶ぞ啶� 啶灌ぞ啶た啶� 啶溹啶多ぞ啶� 啶ㄠ啶む啶班す啷�啶� 啶斷ぐ 啶曕ぎ 啶︵啶粪啶熰た 啶掂ぞ啶侧 啶夃お啶啶椸啶班啶むぞ啶撪 啶曕 啶膏す啷� 啶曕啶い啷囙 啶栢啶溹え啷�, 啶む啶侧え啶� 啶曕ぐ啶ㄠ 啶斷ぐ 啶掂た啶掂ぐ啶� 啶膏啶ㄠえ啷� 啶啶� 啶う啶� 啶曕ぐ啶むぞ 啶灌啷�",
    aboutHeadingHowTo = "啶夃お啶啶� 啶曕啶膏 啶曕ぐ啷囙",
    aboutHowToText = "1. 啶夃い啷嵿お啶距う 啶多啶班啶｀ 啶氞啶ㄠ啶� 啶ぞ 啶膏き啷� 啶夃い啷嵿お啶距う 啶班啷囙啷n2. 啶ㄠぞ啶� 啶侧た啶栢啶�, 啶啶膏啶� 啶曕ぐ啷囙 啶ぞ 啶ぞ啶囙 啶膏 啶啶侧啶傕イ\n3. 啶曕ぎ 啶膏 啶呧ぇ啶苦 啶曕啶い 啶曕 啶ぐ啶苦ぃ啶距ぎ 啶︵啶栢え啷� 啶曕 啶侧た啶� 啶栢啶溹啶� 啶ぐ 啶熰啶� 啶曕ぐ啷囙啷n4. 啶掂た啶掂ぐ啶� 啶膏啶ㄠえ啷�, 啶じ啶傕う啷�啶︵ぞ 啶啶� 啶溹啶∴ぜ啶ㄠ 啶ぞ 啶掂啶じ啶距啶� 啶膏 啶戉ぐ啷嵿ぁ啶� 啶曕ぐ啶ㄠ 啶曕 啶侧た啶� 啶ぐ啶苦ぃ啶距ぎ 啶ぐ 啶熰啶� 啶曕ぐ啷囙啷n5. 啶む啶侧え啶� 啶曕ぐ啶ㄠ 啶曕 啶侧た啶� 啶む啶侧え啶� 啶啶� 啶曕ぞ 啶夃お啶啶� 啶曕ぐ啷囙啷�",
    aboutHeadingContact = "啶∴啶掂げ啶ぐ 啶膏 啶膏啶ぐ啷嵿 啶曕ぐ啷囙",
    contactDevBtn = "啶∴啶掂げ啶ぐ 啶膏 啶膏啶ぐ啷嵿 啶曕ぐ啷囙",
    contactMsg = "啶ㄠぎ啶膏啶む 啶灌ぞ啶た啶� 啶溹啶多ぞ啶�, 啶啶� 啶啶侧ぞ啶囙啶� 啶啶班ぞ啶囙じ 啶ぞ啶囙啶∴ぐ 啶忇啷嵿じ啶熰啶傕ざ啶� 啶曕ぞ 啶夃お啶啶� 啶曕ぐ 啶班す啶� 啶灌啶� 啶斷ぐ 啶嗋お啶膏 啶膏啶ぐ啷嵿 啶曕ぐ啶ㄠぞ 啶氞ぞ啶灌い啶� 啶灌啶傕イ",
    aboutHeadingCredits = "啶∴啶掂げ啶ぐ 啶曕啶班啶∴た啶熰啶�",
    devCreditsBtn = "啶∴啶掂げ啶ぐ 啶曕啶班啶∴た啶熰啶�",
    creditsTitle = "啶∴啶掂げ啶ぐ 啶曕啶班啶∴た啶熰啶�",
    creditsBody = "啶∴啶掂げ啶ぐ: 啶灌ぞ啶た啶� 啶溹啶多ぞ啶╘n啶嗋啶∴た啶ぞ: 啶啶灌ぎ啷嵿ぎ啶� 啶嗋か啶むぞ啶琝n啶灌啶侧啶ぐ: 啶灌ぞ啶た啶� 啶灌ざ啶い",
    categories = {
      "啶膏き啷� 啶夃い啷嵿お啶距う",
      "啶啶ぞ啶囙げ 啶斷ぐ 啶膏啶ぞ啶班啶熰か啷嬥え",
      "啶侧啶啷夃お 啶斷ぐ 啶曕啶啶啶熰ぐ",
      "啶熰啶げ啷囙 啶斷ぐ 啶嗋啶啶�",
      "啶膏啶ぞ啶班啶熰さ啷夃 啶斷ぐ 啶戉ぁ啶苦く啷�",
      "啶熰啶掂 啶斷ぐ 啶樴ぐ啷囙げ啷� 啶夃お啶曕ぐ啶�",
      "啶曕啶ぐ啶� 啶斷ぐ 啶椸啶た啶傕",
      "啶啶多え, 啶溹啶む 啶斷ぐ 啶樴ぁ啶监た啶ぞ啶�",
      "啶曕た啶班ぞ啶ㄠぞ 啶斷ぐ 啶班じ啷嬥",
      "啶曕た啶むぞ啶啶� 啶斷ぐ 啶膏啶熰啶多え啶班"
    },
    examples = {
      "Samsung Galaxy A55 啶ぞ Dell Laptop",
      "Infinix Smart 8 啶ぞ iPhone 15",
      "HP Core i5 12th Gen 啶ぞ MacBook Air",
      "Samsung Tab A9 啶ぞ iPad 10th Gen",
      "Apple Watch 啶ぞ JBL Earbuds",
      "TCL 43 Inch LED TV 啶ぞ Haier AC",
      "PlayStation 5 啶ぞ Canon Camera",
      "Men Running Shoes 啶ぞ Watch",
      "Tapal Tea 900g 啶ぞ Cooking Oil",
      "Oxford Dictionary 啶ぞ Geometry Box"
    }
  }
}

local function L()
  return STR[settings.lang] or STR.en
end

-- HTTP & URL Helpers
local function encodeURL(str)
  if not str then return "" end
  local s = tostring(str)
  s = s:gsub("\n", "\r\n")
  s = s:gsub("([^%w %-%_%.%~])", function(c)
    return string.format("%%%02X", string.byte(c))
  end)
  s = s:gsub(" ", "+")
  return s
end

local function fetchURL(urlStr, timeoutMs)
  local result = nil
  pcall(function()
    local url = URL(urlStr)
    local conn = url.openConnection()
    conn.setConnectTimeout(timeoutMs or 9000)
    conn.setReadTimeout(timeoutMs or 9000)
    conn.setRequestProperty("User-Agent", "Mozilla/5.0 (Linux; Android 13; Mobile) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36")
    conn.setRequestProperty("Accept-Language", "en-US,en;q=0.9")
    local code = conn.getResponseCode()
    if code >= 200 and code < 400 then
      local stream = conn.getInputStream()
      local reader = BufferedReader(InputStreamReader(stream, "UTF-8"))
      local sb = StringBuilder()
      local line = reader.readLine()
      local totalBytes = 0
      while line ~= nil and totalBytes < 450000 do
        sb.append(line).append("\n")
        totalBytes = totalBytes + #line
        line = reader.readLine()
      end
      reader.close()
      result = sb.toString()
    end
    conn.disconnect()
  end)
  return result
end

local function cleanHtml(s)
  if not s then return "" end
  local t = tostring(s)
  t = t:gsub("<script[^>]*>.-</script>", " ")
  t = t:gsub("<style[^>]*>.-</style>", " ")
  t = t:gsub("<[^>]+>", " ")
  t = t:gsub("&amp;", "&"):gsub("&quot;", '"'):gsub("&#39;", "'"):gsub("&#x27;", "'")
  t = t:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&nbsp;", " ")
  t = t:gsub("%s+", " ")
  t = t:gsub("^%s+", "")
  t = t:gsub("%s+$", "")
  return t
end

-- Currency Normalization to USD for accurate multi-store sorting
local RATE_TO_USD = {
  PKR = 0.0036,
  INR = 0.012,
  USD = 1.0,
  GBP = 1.27,
  EUR = 1.08
}

local function parsePriceNumber(priceStr)
  if not priceStr then return nil end
  local clean = tostring(priceStr):gsub(",", "")
  clean = clean:gsub("%s+", "")
  local matched = clean:match("(%d+%.?%d*)")
  if not matched then return nil end
  return tonumber(matched)
end

local function normalizePriceUSD(priceStr, currency)
  local num = parsePriceNumber(priceStr)
  if not num then return 99999999 end
  local rate = RATE_TO_USD[currency] or 1.0
  return num * rate
end

-- Accessory Filter so device searches aren't hijacked by covers/cases
local ACCESSORY_WORDS = {
  "cover", "case", "housing", "back cover", "back door", "protector", "glass",
  "tempered", "pouch", "skin", "sticker", "strap", "band", "charger", "cable",
  "adapter", "holder", "stand", "film", "screen guard"
}

local function isUnwantedAccessory(query, title)
  local ql = (query or ""):lower()
  local tl = (title or ""):lower()
  for _, w in ipairs(ACCESSORY_WORDS) do
    if ql:find(w, 1, true) then
      return false
    end
  end
  for _, w in ipairs(ACCESSORY_WORDS) do
    if tl:find(w, 1, true) then
      return true
    end
  end
  return false
end

local function checkDealWarning(title, priceUsd)
  local tl = (title or ""):lower()
  local lang = L()
  if tl:find("used") or tl:find("refurb") or tl:find("renewed") or tl:find("replica") or tl:find("copy") then
    return lang.dealWarningUsed
  end
  if priceUsd and priceUsd < 4 and (tl:find("phone") or tl:find("galaxy") or tl:find("iphone") or tl:find("laptop")) then
    return lang.dealWarningLow
  end
  return nil
end

-- Store Scrapers (No API Key)
local function searchPriceOye(query, out)
  local html = fetchURL("https://priceoye.pk/search?q=" .. encodeURL(query))
  if not html then return end
  local count = 0
  for block in html:gmatch('<div[^>]+class="[^"]*productBox[^"]*"(.-)</a>') do
    local href = block:match('href="([^"]+)"')
    local title = cleanHtml(block:match('class="[^"]*p%-title[^"]*"[^>]*>(.-)</div>') or block:match('alt="([^"]+)"') or "")
    local price = cleanHtml(block:match('class="[^"]*price%-box[^"]*"[^>]*>(.-)</div>') or "")
    if #title > 2 and #price > 0 and href and not isUnwantedAccessory(query, title) then
      if not href:match("^http") then href = "https://priceoye.pk" .. href end
      local usd = normalizePriceUSD(price, "PKR")
      table.insert(out, {
        title = title, price = price, store = "PriceOye.pk",
        currency = "PKR", priceNum = parsePriceNumber(price), priceUsd = usd,
        url = href
      })
      count = count + 1
      if count >= 6 then break end
    end
  end
end

local function searchMegaPk(query, out)
  local qSlug = encodeURL(query):gsub("%+", "%%20")
  local html = fetchURL("https://www.mega.pk/search/" .. qSlug .. "/")
  if not html then return end
  local count = 0
  for href, title, price in html:gmatch('<a[^>]+href="(https://www%.mega%.pk/[^"]-)"[^>]*>([^<]+)</a>.-Rs%.?%s*([%d,]+)') do
    local ct = cleanHtml(title)
    if #ct > 3 and price and not isUnwantedAccessory(query, ct) then
      local pStr = "PKR " .. price
      table.insert(out, {
        title = ct, price = pStr, store = "Mega.pk",
        currency = "PKR", priceNum = parsePriceNumber(price), priceUsd = normalizePriceUSD(price, "PKR"),
        url = href
      })
      count = count + 1
      if count >= 5 then break end
    end
  end
end

local function searchHomeShopping(query, out)
  local html = fetchURL("https://homeshopping.pk/search.php?search_query=" .. encodeURL(query))
  if not html then return end
  local count = 0
  for href, title in html:gmatch('<a[^>]+href="(https://homeshopping%.pk/products/[^"]-)"[^>]*title="([^"]+)"') do
    local ct = cleanHtml(title)
    if #ct > 3 and not isUnwantedAccessory(query, ct) then
      local after = html:sub(html:find(href, 1, true) or 1, (html:find(href, 1, true) or 1) + 600)
      local price = after:match("Rs%.?%s*([%d,]+)") or after:match("PKR%s*([%d,]+)")
      if price then
        local pStr = "PKR " .. price
        table.insert(out, {
          title = ct, price = pStr, store = "HomeShopping.pk",
          currency = "PKR", priceNum = parsePriceNumber(price), priceUsd = normalizePriceUSD(price, "PKR"),
          url = href
        })
        count = count + 1
        if count >= 5 then break end
      end
    end
  end
end

local function searchDaraz(query, out)
  local json = fetchURL("https://www.daraz.pk/catalog/?ajax=true&q=" .. encodeURL(query))
  if not json then return end
  local count = 0
  for name, price, purl in json:gmatch('"name":"(.-)","nid":.-"priceShow":"(.-)".-"itemUrl":"(.-)"') do
    local ct = cleanHtml(name:gsub("\\u002F", "/"))
    local cp = cleanHtml(price)
    local cu = purl:gsub("\\u002F", "/"):gsub("\\/", "/")
    if cu:match("^//") then cu = "https:" .. cu
    elseif not cu:match("^http") then cu = "https://www.daraz.pk" .. cu end
    if #ct > 3 and #cp > 0 and not isUnwantedAccessory(query, ct) then
      table.insert(out, {
        title = ct, price = cp, store = "Daraz.pk",
        currency = "PKR", priceNum = parsePriceNumber(cp), priceUsd = normalizePriceUSD(cp, "PKR"),
        url = cu
      })
      count = count + 1
      if count >= 6 then break end
    end
  end
end

local function searchEbay(query, out, domain, currency)
  local html = fetchURL("https://www." .. domain .. "/sch/i.html?_nkw=" .. encodeURL(query) .. "&_sop=15")
  if not html then return end
  local count = 0
  for href, title, price in html:gmatch('class="s%-item__link"[^>]+href="(https://www%.' .. domain:gsub("%.", "%%.") .. '/itm/[^"?]+).-class="s%-item__title"[^>]*>(.-)</span.-class="s%-item__price"[^>]*>(.-)</span>') do
    local ct = cleanHtml(title):gsub("^New Listing%s*", "")
    local cp = cleanHtml(price)
    if #ct > 3 and ct ~= "Shop on eBay" and #cp > 0 and not isUnwantedAccessory(query, ct) then
      table.insert(out, {
        title = ct, price = cp, store = domain,
        currency = currency, priceNum = parsePriceNumber(cp), priceUsd = normalizePriceUSD(cp, currency),
        url = href
      })
      count = count + 1
      if count >= 6 then break end
    end
  end
end

local function searchSnapdeal(query, out)
  local html = fetchURL("https://www.snapdeal.com/search?keyword=" .. encodeURL(query) .. "&sort=plth")
  if not html then return end
  local count = 0
  for href, title, price in html:gmatch('href="(https://www%.snapdeal%.com/product/[^"]+)"[^>]*title="([^"]+)".-class="lfloat product%-price"[^>]*>(.-)</span>') do
    local ct = cleanHtml(title)
    local cp = cleanHtml(price)
    if #ct > 3 and #cp > 0 and not isUnwantedAccessory(query, ct) then
      table.insert(out, {
        title = ct, price = cp, store = "Snapdeal.com",
        currency = "INR", priceNum = parsePriceNumber(cp), priceUsd = normalizePriceUSD(cp, "INR"),
        url = href
      })
      count = count + 1
      if count >= 6 then break end
    end
  end
end

-- Clean Model Name for GSMArena & DuckDuckGo Lookup
local function cleanModelName(title)
  local s = tostring(title or "")
  s = s:gsub("%b()", " "):gsub("%b[]", " ")
  s = s:gsub("[|,/%-]", " ")
  local words = {}
  local skip = {
    official = true, warranty = true, pta = true, approved = true,
    original = true, new = true, brand = true, sealed = true,
    global = true, version = true, dual = true, sim = true,
    ram = true, rom = true, storage = true, unlocked = true
  }
  for w in s:gmatch("%S+") do
    local wl = w:lower()
    if not skip[wl] and not wl:match("^%d+gb$") and not wl:match("^%d+tb$") then
      table.insert(words, w)
    end
    if #words >= 4 then break end
  end
  return table.concat(words, " ")
end

-- Comprehensive Spec Extraction
local function extractSpecsFromText(text, specs)
  if not text or #text == 0 then return end
  -- Combo RAM/Storage like 8GB/256GB or 8/128GB
  local r1, s1 = text:match("(%d+)%s*GB%s*/%s*(%d+%s*[GT]B)")
  if r1 and s1 then
    if not specs.ram then specs.ram = r1 .. " GB" end
    if not specs.storage then specs.storage = s1 end
  end
  local r2, s2 = text:match("(%d+)%s*/%s*(%d+)%s*GB")
  if r2 and s2 and tonumber(r2) and tonumber(r2) <= 64 then
    if not specs.ram then specs.ram = r2 .. " GB" end
    if not specs.storage then specs.storage = s2 .. " GB" end
  end

  if not specs.ram then
    specs.ram = text:match("(%d+%s*GB%s*RAM)") or text:match("RAM[:%s]+(%d+%s*GB)") or text:match("Memory[:%s]+(%d+%s*GB)")
  end
  if not specs.storage then
    specs.storage = text:match("(%d+%s*GB%s*ROM)") or text:match("(%d+%s*GB%s*Storage)") or text:match("(%d+%s*TB%s*SSD)") or text:match("(%d+%s*GB%s*SSD)") or text:match("Storage[:%s]+(%d+%s*[GT]B)") or text:match("Internal[:%s]+(%d+%s*[GT]B)")
  end
  if not specs.battery then
    specs.battery = text:match("(%d+,?%d*%s*mAh[^,%.\n]*)") or text:match("Battery[:%s]+(%d+,?%d*%s*mAh)")
  end
  if not specs.display then
    specs.display = text:match("(%d+%.%d+%s*[Ii]nch[^,%.\n]*)") or text:match("(%d+%.%d+%s*\"[^,%.\n]*)") or text:match("([%d%.]+%s*inches[^,%.\n]*)")
  end
  if not specs.camera then
    specs.camera = text:match("(%d+%s*MP%s*[%+%dMP%s]*[Cc]amera[^,%.\n]*)") or text:match("Camera[:%s]+(%d+%s*MP[^,%.\n]*)") or text:match("(%d+%s*MP)")
  end
  if not specs.processor then
    specs.processor = text:match("(Snapdragon%s*[%w%s%-]+)") or text:match("(MediaTek%s*[%w%s%-]+)") or text:match("(Helio%s*[%w%s%-]+)") or text:match("(Dimensity%s*[%w%s%-]+)") or text:match("(Exynos%s*[%w%s%-]+)") or text:match("(Unisoc%s*[%w%s%-]+)") or text:match("(Intel%s*Core%s*[%w%s%-]+)") or text:match("(AMD%s*Ryzen%s*[%w%s%-]+)") or text:match("(Apple%s*[AM]%d[%w%s]*)")
  end
  if not specs.os then
    specs.os = text:match("(Android%s*%d+[^,%.\n]*)") or text:match("(iOS%s*%d+[^,%.\n]*)") or text:match("(Windows%s*%d+[^,%.\n]*)")
  end
end

local function enrichSpecs(item)
  local specs = {}
  -- 1. Extract from title first
  extractSpecsFromText(item.title or "", specs)

  -- 2. Store product page (meta description + body specs)
  if item.url then
    local page = fetchURL(item.url, 8000)
    if page then
      local metaDesc = cleanHtml(page:match('<meta[^>]+name="description"[^>]+content="([^"]+)"') or page:match('<meta[^>]+content="([^"]+)"[^>]+name="description"') or "")
      if #metaDesc > 20 and #metaDesc < 450 then
        specs.highlights = metaDesc
      end
      extractSpecsFromText(metaDesc, specs)
      extractSpecsFromText(cleanHtml(page), specs)
    end
  end

  -- 3. GSMArena if any key phone spec is still missing
  if not specs.ram or not specs.storage or not specs.battery or not specs.camera or not specs.display or not specs.processor then
    local qModel = cleanModelName(item.title)
    if #qModel >= 3 then
      local gsmSearch = fetchURL("https://www.gsmarena.com/res.php3?sSearch=" .. encodeURL(qModel), 7000)
      if gsmSearch then
        local firstLink = gsmSearch:match('<div class="makers">.-<a href="([^"]+)"')
        if firstLink then
          local gsmPage = fetchURL("https://www.gsmarena.com/" .. firstLink, 7000)
          if gsmPage then
            local mem = cleanHtml(gsmPage:match('data%-spec="internalmemory"[^>]*>(.-)</td>') or "")
            local bat = cleanHtml(gsmPage:match('data%-spec="batdescription1"[^>]*>(.-)</td>') or "")
            local disp = cleanHtml(gsmPage:match('data%-spec="displaysize"[^>]*>(.-)</td>') or "")
            local res = cleanHtml(gsmPage:match('data%-spec="displayresolution"[^>]*>(.-)</td>') or "")
            local cam = cleanHtml(gsmPage:match('data%-spec="cam1modules"[^>]*>(.-)</td>') or "")
            local selfCam = cleanHtml(gsmPage:match('data%-spec="cam2modules"[^>]*>(.-)</td>') or "")
            local cpu = cleanHtml(gsmPage:match('data%-spec="chipset"[^>]*>(.-)</td>') or "")
            local osVal = cleanHtml(gsmPage:match('data%-spec="os"[^>]*>(.-)</td>') or "")

            if #mem > 0 then
              if not specs.ram then specs.ram = mem:match("(%d+%s*GB%s*RAM)") or mem end
              if not specs.storage then specs.storage = mem:match("(%d+%s*[GT]B)") or mem end
            end
            if #bat > 0 and not specs.battery then specs.battery = bat end
            if #disp > 0 and not specs.display then
              specs.display = disp .. (#res > 0 and (", " .. res) or "")
            end
            if #cam > 0 and not specs.camera then
              specs.camera = "Main " .. cam .. (#selfCam > 0 and (", Selfie " .. selfCam) or "")
            end
            if #cpu > 0 and not specs.processor then specs.processor = cpu end
            if #osVal > 0 and not specs.os then specs.os = osVal end
          end
        end
      end
    end
  end

  -- 4. DuckDuckGo HTML fallback if still missing key specs
  if not specs.ram or not specs.battery or not specs.processor or not specs.camera then
    local qClean = cleanModelName(item.title)
    local ddg = fetchURL("https://html.duckduckgo.com/html/?q=" .. encodeURL(qClean .. " full specifications"), 7000)
    if ddg then
      local ddgClean = cleanHtml(ddg)
      extractSpecsFromText(ddgClean, specs)
      if not specs.highlights then
        local snip = cleanHtml(ddg:match('class="result__snippet"[^>]*>(.-)</a>') or "")
        if #snip > 20 then specs.highlights = snip end
      end
    end
  end

  return specs
end

local function buildFullDetailsText(item, specs)
  local lang = L()
  local lines = {}
  table.insert(lines, item.title)
  table.insert(lines, lang.storeLabel .. ": " .. (item.store or ""))
  table.insert(lines, lang.priceLabel .. ": " .. (item.price or ""))
  table.insert(lines, lang.availLabel .. ": " .. lang.availCheck)
  table.insert(lines, lang.warrantyLabel .. ": " .. lang.warrantyCheck)

  local warn = checkDealWarning(item.title, item.priceUsd)
  if warn then
    table.insert(lines, lang.dealWarningTitle .. ": " .. warn)
  end

  if specs then
    if specs.ram then
      table.insert(lines, lang.ramLabel .. ": " .. specs.ram .. ". " .. lang.ramExplain)
    end
    if specs.storage then
      table.insert(lines, lang.storageLabel .. ": " .. specs.storage .. ". " .. lang.storageExplain)
    end
    if specs.battery then
      table.insert(lines, lang.batteryLabel .. ": " .. specs.battery .. ". " .. lang.batteryExplain)
    end
    if specs.display then
      table.insert(lines, lang.displayLabel .. ": " .. specs.display)
    end
    if specs.camera then
      table.insert(lines, lang.cameraLabel .. ": " .. specs.camera .. ". " .. lang.cameraExplain)
    end
    if specs.processor then
      table.insert(lines, lang.processorLabel .. ": " .. specs.processor)
    end
    if specs.os then
      table.insert(lines, lang.osLabel .. ": " .. specs.os)
    end
    if specs.highlights then
      table.insert(lines, lang.highlightsLabel .. ": " .. specs.highlights)
    end
  end
  return table.concat(lines, "\n")
end

-- External Intents (Auto-close all dialogs first)
local function openUrlInChrome(url)
  closeAllDialogs()
  stopTTS()
  pcall(function()
    local intent = Intent(Intent.ACTION_VIEW, Uri.parse(url))
    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    ctx.startActivity(intent)
  end)
end

local function shareText(txt)
  pcall(function()
    local intent = Intent(Intent.ACTION_SEND)
    intent.setType("text/plain")
    intent.putExtra(Intent.EXTRA_TEXT, txt)
    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    local chooser = Intent.createChooser(intent, "Share")
    chooser.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    ctx.startActivity(chooser)
  end)
end

local function copyToClipboard(txt)
  pcall(function()
    local cm = ctx.getSystemService(Context.CLIPBOARD_SERVICE)
    local clip = ClipData.newPlainText("BlindPriceFinder", txt)
    cm.setPrimaryClip(clip)
    showToast(L().copied)
  end)
end

-- Forward declaration for main dialog
local showMainDialog
local currentResults = {}

-- Product Detail Window
local function showProductDetailWindow(item)
  if not ctx then return end
  local lang = L()
  local loadBuilder = AlertDialog.Builder(ctx)
  loadBuilder.setTitle(lang.detailsTitle)
  loadBuilder.setMessage(lang.statusSearching)
  loadBuilder.setCancelable(true)
  showDialogSafe(loadBuilder, "specs")

  Thread(Runnable{
    run = function()
      local specs = {}
      pcall(function()
        specs = enrichSpecs(item)
      end)
      local fullText = buildFullDetailsText(item, specs)
      mainHandler.post(Runnable{
        run = function()
          dismissDialog("specs")
          local b = AlertDialog.Builder(ctx)
          b.setTitle(lang.detailsTitle)

          local scroll = ScrollView(ctx)
          local layout = LinearLayout(ctx)
          layout.setOrientation(LinearLayout.VERTICAL)
          layout.setPadding(36, 24, 36, 24)

          local tv = TextView(ctx)
          tv.setText(fullText)
          tv.setTextSize(16)
          tv.setPadding(0, 0, 0, 24)
          layout.addView(tv)

          local ttsBtn = Button(ctx)
          ttsBtn.setText(lang.playRead)
          ttsBtn.setContentDescription(lang.playRead)
          ttsBtn.setOnClickListener(View.OnClickListener{
            onClick = function()
              toggleTTS(fullText, ttsBtn, lang.playRead, lang.stopRead)
            end
          })
          layout.addView(ttsBtn)

          local orderBtn = Button(ctx)
          orderBtn.setText(lang.orderWebsite)
          orderBtn.setContentDescription(lang.orderWebsite)
          orderBtn.setOnClickListener(View.OnClickListener{
            onClick = function()
              openUrlInChrome(item.url)
            end
          })
          layout.addView(orderBtn)

          local favBtn = Button(ctx)
          favBtn.setText(lang.addFav)
          favBtn.setContentDescription(lang.addFav)
          favBtn.setOnClickListener(View.OnClickListener{
            onClick = function()
              table.insert(favorites, 1, {
                title = item.title,
                price = item.price,
                store = item.store,
                url = item.url,
                details = fullText
              })
              saveFavorites()
              showToast(lang.addedFav)
            end
          })
          layout.addView(favBtn)

          local shareBtn = Button(ctx)
          shareBtn.setText(lang.shareBtn)
          shareBtn.setContentDescription(lang.shareBtn)
          shareBtn.setOnClickListener(View.OnClickListener{
            onClick = function()
              shareText(fullText .. "\n" .. (item.url or ""))
            end
          })
          layout.addView(shareBtn)

          local copyBtn = Button(ctx)
          copyBtn.setText(lang.copyBtn)
          copyBtn.setContentDescription(lang.copyBtn)
          copyBtn.setOnClickListener(View.OnClickListener{
            onClick = function()
              copyToClipboard(fullText .. "\n" .. (item.url or ""))
            end
          })
          layout.addView(copyBtn)

          local closeBtn = Button(ctx)
          closeBtn.setText(lang.closeBtn)
          closeBtn.setContentDescription(lang.closeBtn)
          closeBtn.setOnClickListener(View.OnClickListener{
            onClick = function()
              stopTTS()
              dismissDialog("specs")
            end
          })
          layout.addView(closeBtn)

          scroll.addView(layout)
          b.setView(scroll)
          local dlg = showDialogSafe(b, "specs")
          dlg.setOnDismissListener(DialogInterface.OnDismissListener{
            onDismiss = function()
              stopTTS()
            end
          })
        end
      })
    end
  }).start()
end

-- Dedicated Compare 2 New-Window Flow
local function showCompareWindow()
  local lang = L()
  if #currentResults < 2 then
    showToast(lang.needTwo)
    return
  end

  local b = AlertDialog.Builder(ctx)
  b.setTitle(lang.compareTitle)

  local layout = LinearLayout(ctx)
  layout.setOrientation(LinearLayout.VERTICAL)
  layout.setPadding(36, 24, 36, 24)

  local names = ArrayList()
  for i, item in ipairs(currentResults) do
    names.add(i .. ". " .. item.title .. " (" .. item.price .. ")")
  end

  local lbl1 = TextView(ctx)
  lbl1.setText(lang.selectFirst)
  lbl1.setTextSize(15)
  layout.addView(lbl1)

  local sp1 = Spinner(ctx)
  sp1.setAdapter(ArrayAdapter(ctx, android.R.layout.simple_spinner_dropdown_item, names))
  sp1.setSelection(0)
  layout.addView(sp1)

  local lbl2 = TextView(ctx)
  lbl2.setText(lang.selectSecond)
  lbl2.setTextSize(15)
  lbl2.setPadding(0, 16, 0, 0)
  layout.addView(lbl2)

  local sp2 = Spinner(ctx)
  sp2.setAdapter(ArrayAdapter(ctx, android.R.layout.simple_spinner_dropdown_item, names))
  sp2.setSelection(1)
  layout.addView(sp2)

  local goBtn = Button(ctx)
  goBtn.setText(lang.compareNow)
  goBtn.setContentDescription(lang.compareNow)
  goBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      local idx1 = sp1.getSelectedItemPosition() + 1
      local idx2 = sp2.getSelectedItemPosition() + 1
      local item1 = currentResults[idx1]
      local item2 = currentResults[idx2]
      dismissDialog("compSelect")

      local lb = AlertDialog.Builder(ctx)
      lb.setTitle(lang.compareResultTitle)
      lb.setMessage(lang.comparing)
      showDialogSafe(lb, "compResult")

      Thread(Runnable{
        run = function()
          local s1 = enrichSpecs(item1)
          local s2 = enrichSpecs(item2)
          local cheaper = item1
          if (item2.priceUsd or 9999999) < (item1.priceUsd or 9999999) then
            cheaper = item2
          end
          local summary = string.format(lang.cheaperSummary, cheaper.title, cheaper.store, cheaper.price)
          local txt = summary .. "\n\n" ..
            lang.selectFirst .. ":\n" .. buildFullDetailsText(item1, s1) .. "\n\n" ..
            lang.selectSecond .. ":\n" .. buildFullDetailsText(item2, s2)

          mainHandler.post(Runnable{
            run = function()
              dismissDialog("compResult")
              local rb = AlertDialog.Builder(ctx)
              rb.setTitle(lang.compareResultTitle)

              local scroll = ScrollView(ctx)
              local rl = LinearLayout(ctx)
              rl.setOrientation(LinearLayout.VERTICAL)
              rl.setPadding(36, 24, 36, 24)

              local tv = TextView(ctx)
              tv.setText(txt)
              tv.setTextSize(16)
              tv.setPadding(0, 0, 0, 20)
              rl.addView(tv)

              local ttsBtn = Button(ctx)
              ttsBtn.setText(lang.playRead)
              ttsBtn.setContentDescription(lang.playRead)
              ttsBtn.setOnClickListener(View.OnClickListener{
                onClick = function()
                  toggleTTS(txt, ttsBtn, lang.playRead, lang.stopRead)
                end
              })
              rl.addView(ttsBtn)

              local ordBtn = Button(ctx)
              ordBtn.setText(lang.orderCheaper)
              ordBtn.setContentDescription(lang.orderCheaper)
              ordBtn.setOnClickListener(View.OnClickListener{
                onClick = function()
                  openUrlInChrome(cheaper.url)
                end
              })
              rl.addView(ordBtn)

              local clsBtn = Button(ctx)
              clsBtn.setText(lang.closeBtn)
              clsBtn.setContentDescription(lang.closeBtn)
              clsBtn.setOnClickListener(View.OnClickListener{
                onClick = function()
                  stopTTS()
                  dismissDialog("compResult")
                end
              })
              rl.addView(clsBtn)

              scroll.addView(rl)
              rb.setView(scroll)
              local dlg = showDialogSafe(rb, "compResult")
              dlg.setOnDismissListener(DialogInterface.OnDismissListener{
                onDismiss = function()
                  stopTTS()
                end
              })
            end
          })
        end
      }).start()
    end
  })
  layout.addView(goBtn)

  local clsBtn = Button(ctx)
  clsBtn.setText(lang.closeBtn)
  clsBtn.setContentDescription(lang.closeBtn)
  clsBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      dismissDialog("compSelect")
    end
  })
  layout.addView(clsBtn)

  b.setView(layout)
  showDialogSafe(b, "compSelect")
end

-- Favorites Window (Tap for details, Long Press to Delete)
local function showFavoritesWindow()
  local lang = L()
  local b = AlertDialog.Builder(ctx)
  b.setTitle(lang.favTitle)

  local layout = LinearLayout(ctx)
  layout.setOrientation(LinearLayout.VERTICAL)
  layout.setPadding(30, 20, 30, 20)

  if #favorites == 0 then
    local tv = TextView(ctx)
    tv.setText(lang.favEmpty)
    tv.setTextSize(16)
    tv.setPadding(0, 0, 0, 20)
    layout.addView(tv)
  else
    local helpTv = TextView(ctx)
    helpTv.setText(lang.favHelp)
    helpTv.setTextSize(14)
    helpTv.setPadding(0, 0, 0, 12)
    layout.addView(helpTv)

    local lv = ListView(ctx)
    local arr = ArrayList()
    for _, f in ipairs(favorites) do
      arr.add((f.title or "") .. ", " .. (f.price or "") .. ", " .. (f.store or ""))
    end
    lv.setAdapter(ArrayAdapter(ctx, android.R.layout.simple_list_item_1, arr))
    lv.setOnItemClickListener(AdapterView.OnItemClickListener{
      onItemClick = function(parent, view, pos, id)
        local item = favorites[pos + 1]
        if item then
          showProductDetailWindow(item)
        end
      end
    })
    lv.setOnItemLongClickListener(AdapterView.OnItemLongClickListener{
      onItemLongClick = function(parent, view, pos, id)
        local cb = AlertDialog.Builder(ctx)
        cb.setTitle(lang.delFavTitle)
        cb.setMessage(lang.delFavMsg)
        cb.setNegativeButton(lang.cancel, nil)
        cb.setPositiveButton(lang.ok, DialogInterface.OnClickListener{
          onClick = function()
            table.remove(favorites, pos + 1)
            saveFavorites()
            showToast(lang.deleted)
            dismissDialog("fav")
            showFavoritesWindow()
          end
        })
        showDialogSafe(cb, nil)
        return true
      end
    })
    local lp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 550)
    layout.addView(lv, lp)
  end

  local clsBtn = Button(ctx)
  clsBtn.setText(lang.closeBtn)
  clsBtn.setContentDescription(lang.closeBtn)
  clsBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      dismissDialog("fav")
    end
  })
  layout.addView(clsBtn)

  b.setView(layout)
  showDialogSafe(b, "fav")
end

-- Recent Searches Window
local function showRecentWindow(onSelectQuery)
  local lang = L()
  local b = AlertDialog.Builder(ctx)
  b.setTitle(lang.recentTitle)

  local layout = LinearLayout(ctx)
  layout.setOrientation(LinearLayout.VERTICAL)
  layout.setPadding(30, 20, 30, 20)

  if #recentSearches == 0 then
    local tv = TextView(ctx)
    tv.setText(lang.recentEmpty)
    tv.setTextSize(16)
    tv.setPadding(0, 0, 0, 20)
    layout.addView(tv)
  else
    local lv = ListView(ctx)
    local arr = ArrayList()
    for _, q in ipairs(recentSearches) do arr.add(q) end
    lv.setAdapter(ArrayAdapter(ctx, android.R.layout.simple_list_item_1, arr))
    lv.setOnItemClickListener(AdapterView.OnItemClickListener{
      onItemClick = function(parent, view, pos, id)
        local q = recentSearches[pos + 1]
        dismissDialog("recent")
        if q and onSelectQuery then onSelectQuery(q) end
      end
    })
    local lp = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 450)
    layout.addView(lv, lp)

    local clrBtn = Button(ctx)
    clrBtn.setText(lang.clearBtn)
    clrBtn.setContentDescription(lang.clearBtn)
    clrBtn.setOnClickListener(View.OnClickListener{
      onClick = function()
        recentSearches = {}
        writeFileSafe(RECENT_FILE, "")
        dismissDialog("recent")
      end
    })
    layout.addView(clrBtn)
  end

  local clsBtn = Button(ctx)
  clsBtn.setText(lang.closeBtn)
  clsBtn.setContentDescription(lang.closeBtn)
  clsBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      dismissDialog("recent")
    end
  })
  layout.addView(clsBtn)

  b.setView(layout)
  showDialogSafe(b, "recent")
end

-- Settings Window
local function showSettingsWindow()
  local lang = L()
  local b = AlertDialog.Builder(ctx)
  b.setTitle(lang.settingsTitle)

  local layout = LinearLayout(ctx)
  layout.setOrientation(LinearLayout.VERTICAL)
  layout.setPadding(36, 24, 36, 24)

  -- Language
  local l1 = TextView(ctx)
  l1.setText(lang.langLabel)
  l1.setTextSize(15)
  layout.addView(l1)

  local langCodes = { "en", "ur", "hi" }
  local langNames = ArrayList()
  langNames.add("English")
  langNames.add("Urdu")
  langNames.add("Hindi")
  local spLang = Spinner(ctx)
  spLang.setAdapter(ArrayAdapter(ctx, android.R.layout.simple_spinner_dropdown_item, langNames))
  for i, c in ipairs(langCodes) do
    if c == settings.lang then spLang.setSelection(i - 1) end
  end
  layout.addView(spLang)

  -- Region
  local l2 = TextView(ctx)
  l2.setText(lang.regLabel)
  l2.setTextSize(15)
  l2.setPadding(0, 16, 0, 0)
  layout.addView(l2)

  local regCodes = { "auto", "global", "pk", "in", "us", "uk" }
  local regNames = ArrayList()
  regNames.add("Auto (Detect Country + Global)")
  regNames.add("Global")
  regNames.add("Pakistan")
  regNames.add("India")
  regNames.add("USA")
  regNames.add("UK")
  local spReg = Spinner(ctx)
  spReg.setAdapter(ArrayAdapter(ctx, android.R.layout.simple_spinner_dropdown_item, regNames))
  for i, c in ipairs(regCodes) do
    if c == settings.region then spReg.setSelection(i - 1) end
  end
  layout.addView(spReg)

  -- Speech Speed
  local l3 = TextView(ctx)
  l3.setText(lang.speedLabel)
  l3.setTextSize(15)
  l3.setPadding(0, 16, 0, 0)
  layout.addView(l3)

  local spdCodes = { "slow", "normal", "fast" }
  local spdNames = ArrayList()
  spdNames.add("Slow")
  spdNames.add("Normal")
  spdNames.add("Fast")
  local spSpd = Spinner(ctx)
  spSpd.setAdapter(ArrayAdapter(ctx, android.R.layout.simple_spinner_dropdown_item, spdNames))
  for i, c in ipairs(spdCodes) do
    if c == settings.ttsSpeed then spSpd.setSelection(i - 1) end
  end
  layout.addView(spSpd)

  local saveBtn = Button(ctx)
  saveBtn.setText(lang.saveBtn)
  saveBtn.setContentDescription(lang.saveBtn)
  saveBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      settings.lang = langCodes[spLang.getSelectedItemPosition() + 1] or "en"
      settings.region = regCodes[spReg.getSelectedItemPosition() + 1] or "auto"
      settings.ttsSpeed = spdCodes[spSpd.getSelectedItemPosition() + 1] or "normal"
      saveSettings()
      applyTTSSettings(settings.lang, settings.ttsSpeed)
      showToast(L().saved)
      dismissDialog("settings")
      dismissDialog("main")
      showMainDialog()
    end
  })
  layout.addView(saveBtn)

  local clsBtn = Button(ctx)
  clsBtn.setText(lang.closeBtn)
  clsBtn.setContentDescription(lang.closeBtn)
  clsBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      dismissDialog("settings")
    end
  })
  layout.addView(clsBtn)

  b.setView(layout)
  showDialogSafe(b, "settings")
end

-- Developer Credits Window (3 Names, Zero Phone Numbers)
local function showDeveloperCreditsWindow()
  local lang = L()
  local b = AlertDialog.Builder(ctx)
  b.setTitle(lang.creditsTitle)

  local layout = LinearLayout(ctx)
  layout.setOrientation(LinearLayout.VERTICAL)
  layout.setPadding(36, 24, 36, 24)

  local tv = TextView(ctx)
  tv.setText(lang.creditsBody)
  tv.setTextSize(16)
  tv.setPadding(0, 0, 0, 24)
  layout.addView(tv)

  local clsBtn = Button(ctx)
  clsBtn.setText(lang.closeBtn)
  clsBtn.setContentDescription(lang.closeBtn)
  clsBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      dismissDialog("credits")
    end
  })
  layout.addView(clsBtn)

  b.setView(layout)
  showDialogSafe(b, "credits")
end

-- About Window (Clean Headings, No Details Button, No Symbols)
local function showAboutWindow()
  local lang = L()
  local b = AlertDialog.Builder(ctx)
  b.setTitle(lang.appTitle)

  local scroll = ScrollView(ctx)
  local layout = LinearLayout(ctx)
  layout.setOrientation(LinearLayout.VERTICAL)
  layout.setPadding(36, 24, 36, 24)

  local devTv = TextView(ctx)
  devTv.setText(lang.devStatus)
  devTv.setTextSize(16)
  devTv.setPadding(0, 0, 0, 20)
  layout.addView(devTv)

  local h1 = TextView(ctx)
  h1.setText(lang.aboutHeadingDetails)
  h1.setTextSize(18)
  h1.setPadding(0, 8, 0, 6)
  layout.addView(h1)

  local dTv = TextView(ctx)
  dTv.setText(lang.aboutDetailsText)
  dTv.setTextSize(15)
  dTv.setPadding(0, 0, 0, 18)
  layout.addView(dTv)

  local h2 = TextView(ctx)
  h2.setText(lang.aboutHeadingHowTo)
  h2.setTextSize(18)
  h2.setPadding(0, 8, 0, 6)
  layout.addView(h2)

  local howTv = TextView(ctx)
  howTv.setText(lang.aboutHowToText)
  howTv.setTextSize(15)
  howTv.setPadding(0, 0, 0, 18)
  layout.addView(howTv)

  local h3 = TextView(ctx)
  h3.setText(lang.aboutHeadingContact)
  h3.setTextSize(18)
  h3.setPadding(0, 8, 0, 6)
  layout.addView(h3)

  local contactBtn = Button(ctx)
  contactBtn.setText(lang.contactDevBtn)
  contactBtn.setContentDescription(lang.contactDevBtn)
  contactBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      local waUrl = "https://wa.me/923006151134?text=" .. encodeURL(lang.contactMsg)
      openUrlInChrome(waUrl)
    end
  })
  layout.addView(contactBtn)

  local h4 = TextView(ctx)
  h4.setText(lang.aboutHeadingCredits)
  h4.setTextSize(18)
  h4.setPadding(0, 16, 0, 6)
  layout.addView(h4)

  local credBtn = Button(ctx)
  credBtn.setText(lang.devCreditsBtn)
  credBtn.setContentDescription(lang.devCreditsBtn)
  credBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      showDeveloperCreditsWindow()
    end
  })
  layout.addView(credBtn)

  local clsBtn = Button(ctx)
  clsBtn.setText(lang.closeBtn)
  clsBtn.setContentDescription(lang.closeBtn)
  clsBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      dismissDialog("about")
    end
  })
  layout.addView(clsBtn)

  scroll.addView(layout)
  b.setView(scroll)
  showDialogSafe(b, "about")
end

-- Main Window
showMainDialog = function()
  if not ctx then return end
  local lang = L()
  local b = AlertDialog.Builder(ctx)
  b.setTitle(lang.appTitle)

  local root = LinearLayout(ctx)
  root.setOrientation(LinearLayout.VERTICAL)
  root.setPadding(24, 16, 24, 16)

  local regCode = getEffectiveRegion()
  local regDisplay = regCode:upper()
  if regCode == "pk" then regDisplay = "Pakistan"
  elseif regCode == "in" then regDisplay = "India"
  elseif regCode == "us" then regDisplay = "USA"
  elseif regCode == "uk" then regDisplay = "UK"
  else regDisplay = "Global" end

  local devTv = TextView(ctx)
  devTv.setText(lang.devStatus .. ", " .. lang.regionLabel .. regDisplay)
  devTv.setTextSize(14)
  devTv.setPadding(0, 0, 0, 12)
  root.addView(devTv)

  -- Tools Row: Favorites, Recent, Settings, About
  local toolsRow = LinearLayout(ctx)
  toolsRow.setOrientation(LinearLayout.HORIZONTAL)

  local function makeRowBtn(text, onClickFn)
    local btn = Button(ctx)
    btn.setText(text)
    btn.setContentDescription(text)
    btn.setTextSize(12)
    btn.setOnClickListener(View.OnClickListener{ onClick = onClickFn })
    local lp = LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1.0)
    toolsRow.addView(btn, lp)
  end

  local searchEt = EditText(ctx)
  local budgetEt = EditText(ctx)
  local statusTv = TextView(ctx)
  local resultsLv = ListView(ctx)

  local function runSearch(queryText)
    local q = tostring(queryText or "")
    q = q:gsub("^%s+", "")
    q = q:gsub("%s+$", "")
    if #q == 0 then
      statusTv.setText(lang.statusNoQuery)
      showToast(lang.statusNoQuery)
      return
    end
    addRecent(q)
    local rawBudget = tostring(budgetEt.getText().toString() or "")
    rawBudget = rawBudget:gsub("[^%d%.]", "")
    local maxBudget = nil
    if #rawBudget > 0 then
      maxBudget = tonumber(rawBudget)
    end
    statusTv.setText(lang.statusSearching)
    currentResults = {}
    resultsLv.setAdapter(nil)

    Thread(Runnable{
      run = function()
        local out = {}
        local eff = getEffectiveRegion()
        if eff == "pk" then
          pcall(searchPriceOye, q, out)
          pcall(searchMegaPk, q, out)
          pcall(searchHomeShopping, q, out)
          pcall(searchDaraz, q, out)
          pcall(searchEbay, q, out, "ebay.com", "USD")
        elseif eff == "in" then
          pcall(searchSnapdeal, q, out)
          pcall(searchEbay, q, out, "ebay.com", "USD")
        elseif eff == "uk" then
          pcall(searchEbay, q, out, "ebay.co.uk", "GBP")
          pcall(searchEbay, q, out, "ebay.com", "USD")
        else
          pcall(searchEbay, q, out, "ebay.com", "USD")
          pcall(searchPriceOye, q, out)
        end

        local filtered = {}
        for _, item in ipairs(out) do
          if maxBudget and item.priceNum then
            if item.priceNum <= maxBudget then
              table.insert(filtered, item)
            end
          else
            table.insert(filtered, item)
          end
        end

        table.sort(filtered, function(a, b2)
          return (a.priceUsd or 99999999) < (b2.priceUsd or 99999999)
        end)

        mainHandler.post(Runnable{
          run = function()
            currentResults = filtered
            if #currentResults == 0 then
              statusTv.setText(lang.statusNoResults)
              resultsLv.setAdapter(nil)
            else
              statusTv.setText(string.format(lang.statusFound, #currentResults))
              local arr = ArrayList()
              for _, r in ipairs(currentResults) do
                arr.add(r.title .. ", " .. r.price .. ", " .. r.store)
              end
              resultsLv.setAdapter(ArrayAdapter(ctx, android.R.layout.simple_list_item_1, arr))
            end
          end
        })
      end
    }).start()
  end

  makeRowBtn(lang.favBtn, function() showFavoritesWindow() end)
  makeRowBtn(lang.recentBtn, function()
    showRecentWindow(function(selectedQ)
      searchEt.setText(selectedQ)
      runSearch(selectedQ)
    end)
  end)
  makeRowBtn(lang.settingsBtn, function() showSettingsWindow() end)
  makeRowBtn(lang.aboutBtn, function() showAboutWindow() end)
  root.addView(toolsRow)

  -- 10 Categories Spinner with Dynamic Hint
  local catSpinner = Spinner(ctx)
  local catList = ArrayList()
  for _, c in ipairs(lang.categories) do catList.add(c) end
  catSpinner.setAdapter(ArrayAdapter(ctx, android.R.layout.simple_spinner_dropdown_item, catList))
  catSpinner.setOnItemSelectedListener(AdapterView.OnItemSelectedListener{
    onItemSelected = function(parent, view, pos, id)
      local ex = lang.examples[pos + 1] or lang.examples[1]
      local hintTxt = lang.searchHintPrefix .. ex
      searchEt.setHint(hintTxt)
      searchEt.setContentDescription(hintTxt)
    end,
    onNothingSelected = function(parent) end
  })
  root.addView(catSpinner)

  -- Search & Budget Inputs
  searchEt.setSingleLine(true)
  searchEt.setHint(lang.searchHintPrefix .. lang.examples[1])
  searchEt.setContentDescription(lang.searchHintPrefix .. lang.examples[1])
  root.addView(searchEt)

  budgetEt.setSingleLine(true)
  pcall(function()
    budgetEt.setInputType(InputType.TYPE_CLASS_NUMBER)
  end)
  budgetEt.setHint(lang.budgetHint)
  budgetEt.setContentDescription(lang.budgetHint)
  root.addView(budgetEt)

  -- Action Row: Paste, Voice Mic, Search
  local actRow = LinearLayout(ctx)
  actRow.setOrientation(LinearLayout.HORIZONTAL)

  local pasteBtn = Button(ctx)
  pasteBtn.setText(lang.pasteBtn)
  pasteBtn.setContentDescription(lang.pasteBtn)
  pasteBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      pcall(function()
        local cm = ctx.getSystemService(Context.CLIPBOARD_SERVICE)
        if cm and cm.hasPrimaryClip() then
          local txt = cm.getPrimaryClip().getItemAt(0).coerceToText(ctx).toString()
          if txt and #txt > 0 then
            searchEt.setText(txt)
            showToast(lang.pasted)
          else
            showToast(lang.emptyClip)
          end
        else
          showToast(lang.emptyClip)
        end
      end)
    end
  })
  actRow.addView(pasteBtn, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1.0))

  local voiceBtn = Button(ctx)
  voiceBtn.setText(lang.voiceBtn)
  voiceBtn.setContentDescription(lang.voiceBtn)
  voiceBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      pcall(function()
        local sr = SpeechRecognizer.createSpeechRecognizer(ctx)
        sr.setRecognitionListener(RecognitionListener{
          onReadyForSpeech = function(params) statusTv.setText(lang.listening) end,
          onBeginningOfSpeech = function() end,
          onRmsChanged = function(rmsdB) end,
          onBufferReceived = function(buffer) end,
          onEndOfSpeech = function() end,
          onError = function(err)
            statusTv.setText(lang.voiceError)
            pcall(function() sr.destroy() end)
          end,
          onResults = function(results)
            local list = results.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
            if list and list.size() > 0 then
              local spoken = tostring(list.get(0))
              searchEt.setText(spoken)
              runSearch(spoken)
            end
            pcall(function() sr.destroy() end)
          end,
          onPartialResults = function(partialResults) end,
          onEvent = function(eventType, params) end
        })
        local ri = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
        ri.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        sr.startListening(ri)
      end)
    end
  })
  actRow.addView(voiceBtn, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1.0))

  local searchBtn = Button(ctx)
  searchBtn.setText(lang.searchBtn)
  searchBtn.setContentDescription(lang.searchBtn)
  searchBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      runSearch(searchEt.getText().toString())
    end
  })
  actRow.addView(searchBtn, LinearLayout.LayoutParams(0, LinearLayout.LayoutParams.WRAP_CONTENT, 1.0))
  root.addView(actRow)

  -- Compare 2 Button
  local cmpBtn = Button(ctx)
  cmpBtn.setText(lang.compareBtn)
  cmpBtn.setContentDescription(lang.compareBtn)
  cmpBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      showCompareWindow()
    end
  })
  root.addView(cmpBtn)

  -- Status Label
  statusTv.setText(lang.statusReady)
  statusTv.setTextSize(14)
  statusTv.setPadding(0, 10, 0, 10)
  root.addView(statusTv)

  -- Results ListView
  resultsLv.setOnItemClickListener(AdapterView.OnItemClickListener{
    onItemClick = function(parent, view, pos, id)
      local item = currentResults[pos + 1]
      if item then
        showProductDetailWindow(item)
      end
    end
  })
  root.addView(resultsLv, LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, 460))

  -- Close Button
  local clsBtn = Button(ctx)
  clsBtn.setText(lang.closeBtn)
  clsBtn.setContentDescription(lang.closeBtn)
  clsBtn.setOnClickListener(View.OnClickListener{
    onClick = function()
      closeAllDialogs()
      stopTTS()
    end
  })
  root.addView(clsBtn)

  b.setView(root)
  showDialogSafe(b, "main")
end

-- Launch Extension
showMainDialog()