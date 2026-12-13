-- Archive Browser -- two views over the run archive's purchases:
--   Overview : aggregated card grid per set (what vanilla's collection looks like)
--   By blind : run -> blind -> what was bought in that blind
-- Reads the recorder's shared API.

local Browser = rawget(_G, "BalatroArchiveBrowser") or {}
_G.BalatroArchiveBrowser = Browser

local PAGE_SIZE = 12
local COLS = 6
local DECK_COLS, DECK_PAGE_SIZE = 3, 15
local CARD_PANEL = HEX("739898")
local CONTROL = HEX("476881")
local ACTIVE = HEX("259C79")
local COUNT_PANEL = HEX("FFDA80")

local function is_zh()
    local lang = G and G.SETTINGS and (G.SETTINGS.real_language or G.SETTINGS.language) or ""
    return type(lang) == "string" and lang:sub(1, 2) == "zh"
end

local TEXT = {
    title      = { en = "Archive Browser", zh = "账本浏览器" },
    back       = { en = "Back", zh = "返回" },
    none       = { en = "None", zh = "无" },
    all        = { en = "All", zh = "全部" },
    overview   = { en = "Overview", zh = "概览" },
    by_blind   = { en = "By blind", zh = "按底注" },
    joker      = { en = "Jokers", zh = "小丑牌" },
    tarot      = { en = "Tarots", zh = "塔罗" },
    planet     = { en = "Planets", zh = "星球" },
    spectral   = { en = "Spectrals", zh = "幻灵" },
    voucher    = { en = "Vouchers", zh = "优惠券" },
    booster    = { en = "Boosters", zh = "补充包" },
    other      = { en = "Other", zh = "其他" },
    prev       = { en = "Prev", zh = "上一页" },
    next       = { en = "Next", zh = "下一页" },
    page       = { en = "Page %d/%d", zh = "第 %d/%d 页" },
    times      = { en = "x%d", zh = "×%d" },
    empty_run  = { en = "This run has no blinds recorded.", zh = "这局没有记录到盲注。" },
    no_buys    = { en = "Nothing bought in this blind.", zh = "这一注没有购买。" },
    not_vendor = { en = "Archive Recorder 1.0.1 or later is required.", zh = "缺少依赖：请安装对局记录器 1.0.1 或以上版本。" },
    pick_run   = { en = "Pick a run", zh = "选择一局" },
    aggregate  = { en = "All runs", zh = "合计" },
    per_run    = { en = "One run", zh = "选局" },
    pick_blind = { en = "Pick a blind", zh = "选择底注" },
    per_blind = { en = "By blind", zh = "各盲注明细" },
    pick_ante  = { en = "Pick an ante", zh = "选择底注序号" },
    ante       = { en = "Ante", zh = "底注" },
    all_decks  = { en = "All decks", zh = "全部卡组" },
    unknown_deck = { en = "Unknown deck", zh = "未知卡组" },
    overview_total = { en = "%d records  /  %d runs", zh = "%d 条记录  /  %d 局" },
    category_total = { en = "%d cards  /  %d records", zh = "%d 种牌  /  %d 条记录" },
    empty_overview = { en = "No transactions in this selection.", zh = "当前范围没有交易记录。" },
    deck_filter = { en = "Change deck", zh = "切换卡组" },
    collapse = { en = "Close list", zh = "收起列表" },
    missing = { en = "%d reports unavailable", zh = "%d 局明细无法读取" },
}

local function t(key, a, b)
    local entry = TEXT[key]
    local s = entry and (is_zh() and entry.zh or entry.en) or key
    if a then s = b and s:format(a, b) or s:format(a) end
    return s
end

local api_warned = false
local function api()
    local mod = rawget(_G, "BalatroArchiveRecorder")
    local a = mod and mod.api or nil
    if not a then return nil end
    if tonumber(a.version) ~= 2 or type(a.purchase_set) ~= "function" then
        if not api_warned then
            api_warned = true
            print("[BalatroArchiveBrowser] Archive Recorder 1.0.1 or later is required (API v2)")
        end
        return nil
    end
    return a
end

local function set_label(set)
    if set == "Joker" then return t("joker") end
    if set == "Tarot" then return t("tarot") end
    if set == "Planet" then return t("planet") end
    if set == "Spectral" then return t("spectral") end
    if set == "Voucher" then return t("voucher") end
    if set == "Booster" then return t("booster") end
    return t("other")
end

local function deck_name(key, fallback)
    local ok, name = pcall(function()
        return localize({ type = "name_text", set = "Back", key = key })
    end)
    if ok and type(name) == "string" and name ~= "" and name ~= "ERROR" then return name end
    return fallback or key
end

local function text_node(str, scale, colour, shadow)
    return { n = G.UIT.T, config = { text = str, scale = scale or 0.26, colour = colour or G.C.UI.TEXT_LIGHT, shadow = shadow } }
end

-- Balatro dispatches clicks through config.button, which must be a G.FUNCS name.
local function button(label, func_name, colour, minw, scale)
    return { n = G.UIT.C, config = {
        align = "cm", padding = 0.05, r = 0.08, hover = true, shadow = true,
        colour = colour or G.C.BLUE, button = func_name, minw = minw or 1.3, minh = 0.45
    }, nodes = { text_node(label, scale or 0.24, G.C.UI.TEXT_LIGHT, true) }}
end

local function row_button(label, func_name, minw)
    return { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = {
        button(label, func_name, CONTROL, minw or 1.6, 0.26)
    }}
end

local function pager(page, pages, prev_func, next_func)
    return { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = {
        button(t("prev"), prev_func, page > 1 and ACTIVE or G.C.UI.BACKGROUND_INACTIVE, 1.1),
        { n = G.UIT.C, config = { align = "cm", minw = 1.4, padding = 0.02 }, nodes = {
            text_node(t("page", page, pages), 0.24, G.C.UI.TEXT_LIGHT, true)
        }},
        button(t("next"), next_func, page < pages and ACTIVE or G.C.UI.BACKGROUND_INACTIVE, 1.1)
    }}
end

local function make_card(key, width, height)
    if not (key and Card and G.P_CENTERS and G.P_CENTERS[key]) then return nil end
    local center = G.P_CENTERS[key]
    local params = { bypass_discovery_center = true, bypass_discovery_ui = true, bypass_lock = true,
        bypass_back = G.P_CENTERS.b_red.pos }
    local card = Card(0, 0, width, height, nil, center, params)
    if not card then return nil end
    card.facing = "front"
    card.sprite_facing = "front"
    card.states.hover.can = true
    card.states.drag.can = false
    card.states.collide.can = true
    card.states.click.can = false
    return card
end

local function short_label(value, max_width)
    local width, last = 0, 0
    local label = tostring(value or "?")
    for char in label:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
        width = width + (#char > 1 and 2 or 1)
        if width > max_width then return label:sub(1, last) .. "…" end
        last = last + #char
    end
    return label
end

-- Give every entry its own slot so the count stays aligned with its card.
local function card_row_with_counts(items)
    local cols = {}
    local scale = Browser.mode == "blinds" and 0.65 or 0.82
    local card_w = G.CARD_W * scale
    local card_h = G.CARD_H * scale * 1.12
    for _, item in ipairs(items) do
        local card = make_card(item.key, card_w, G.CARD_H * scale)
        local preview
        if card then
            local area = CardArea(0, 0, card_w * 1.05, card_h, {
                card_limit = 1, type = "title_2", view_deck = true,
                highlight_limit = 0, card_w = card_w, draw_layers = { "card" },
            })
            area:emplace(card)
            preview = { n = G.UIT.O, config = { object = area } }
        else
            preview = { n = G.UIT.C, config = {
                align = "cm", r = 0.08, minw = card_w * 1.05, minh = card_h * 0.85,
                colour = CONTROL, on_demand_tooltip = { text = { item.name or item.key or "?" } },
            }, nodes = { text_node(short_label(item.name or item.key, 12), 0.18) } }
        end
        cols[#cols + 1] = { n = G.UIT.C, config = { align = "cm", padding = 0.03, minw = card_w * 1.22 }, nodes = {
            { n = G.UIT.R, config = { align = "cm", minh = card_h }, nodes = { preview } },
            { n = G.UIT.R, config = { align = "cm" }, nodes = {
                { n = G.UIT.C, config = { align = "cm", minw = 0.91, minh = 0.36, r = 0.08, colour = COUNT_PANEL },
                    nodes = { text_node(t("times", item.count or 1), 0.28, G.C.BLACK) } }
            }}
        }}
    end
    return { n = G.UIT.R, config = { align = "cm", padding = 0.05 }, nodes = cols }
end

local CATEGORIES = { "Joker", "Tarot", "Planet", "Spectral", "Voucher", "Booster", "Other" }
local SET_ORDER = {}
for rank, set in ipairs(CATEGORIES) do SET_ORDER[set] = rank end

local function filter_by_set(items, state_key)
    local set = Browser[state_key]
    if not set then return items end
    local out = {}
    for _, item in ipairs(items) do
        if item.set == set then out[#out + 1] = item end
    end
    return out
end

-- Same "all / jokers / tarots ..." row as the overview, for the paged card views.
local function set_tab_row(items, state_key, prefix)
    local present, order = {}, {}
    for _, item in ipairs(items) do
        if item.set and not present[item.set] then
            present[item.set] = true
            order[#order + 1] = item.set
        end
    end
    table.sort(order, function(a, b) return (SET_ORDER[a] or 99) < (SET_ORDER[b] or 99) end)

    local current = Browser[state_key]
    if current and not present[current] then
        current = nil
        Browser[state_key] = nil
    end

    if #order <= 1 then return nil end
    local nodes = {}
    G.FUNCS[prefix .. "_all"] = function()
        Browser[state_key] = nil
        Browser.reopen()
    end
    nodes[#nodes + 1] = button(t("all"), prefix .. "_all", current == nil and ACTIVE or CONTROL, 1.15, 0.22)
    for i, set in ipairs(order) do
        local func = prefix .. "_" .. tostring(i)
        G.FUNCS[func] = function()
            Browser[state_key] = set
            Browser.reopen()
        end
        nodes[#nodes + 1] = button(set_label(set), func, current == set and ACTIVE or CONTROL, 1.15, 0.22)
    end
    return { n = G.UIT.R, config = { align = "cm", padding = 0.03 }, nodes = nodes }
end

local function transaction(a, event)
    local card = event.card
    if card then
        event = {
            kind = event.kind, set = card.set, key = card.key or card.center_key,
            name = card.fallback or card.name,
        }
    end
    local set = a.purchase_set(event)
    if not set then return end
    local id = event.key or event.name or "?"
    return {set = set, key = event.key, name = event.name, count = 1}, id, event.kind
end

local function node_events(node)
    return node.items or (node.shop and node.shop.items) or {}
end

local function node_purchase_items(a, node)
    local items, seen = {}, {}
    for _, event in ipairs(node_events(node)) do
        local item, id = transaction(a, event)
        if item then
            id = item.set .. ":" .. id
            if seen[id] then
                seen[id].count = seen[id].count + 1
            else
                seen[id] = item
                items[#items + 1] = item
            end
        end
    end
    table.sort(items, function(x, y) return x.count > y.count end)
    return items
end

-- Legacy saves can contain both a rolling event log and copies of some actions
-- in blind summaries. The shop may already have cleared the blind name.
local function visit_transactions(a, report, visit)
    local legacy = report.events
    local copies = {}
    local function signature(ante, item, id, kind)
        return table.concat({ante or "", item.set, id, kind}, "\0")
    end
    for _, node in ipairs(report.nodes or {}) do
        for _, event in ipairs(node_events(node)) do
            local item, id, kind = transaction(a, event)
            if item then
                visit(item, id)
                if legacy then
                    local key = signature(node.ante, item, id, kind)
                    local names = copies[key] or {}
                    copies[key] = names
                    local blind = node.blind_name or node.blind_fallback or ""
                    names[blind] = (names[blind] or 0) + 1
                end
            end
        end
    end
    if not legacy then return end
    local unnamed = {}
    for _, event in ipairs(legacy) do
        local item, id, kind = transaction(a, event)
        if item then
            local key = signature(event.ante, item, id, kind)
            local names = copies[key]
            local blind = event.blind_name or event.blind_fallback or ""
            if not names then
                visit(item, id)
            elseif blind == "" then
                unnamed[#unnamed + 1] = {names = names, item = item, id = id}
            elseif (names[blind] or 0) > 0 then
                names[blind] = names[blind] - 1
            elseif (names[""] or 0) > 0 then
                names[""] = names[""] - 1
            else
                visit(item, id)
            end
        end
    end
    -- Resolve ambiguous actions last so they cannot consume exact matches.
    for _, event in ipairs(unnamed) do
        local matched = false
        for blind, count in pairs(event.names) do
            if count > 0 then
                event.names[blind] = count - 1
                matched = true
                break
            end
        end
        if not matched then visit(event.item, event.id) end
    end
end

local function deck_identity(summary, report)
    local key = summary.deck_key or (report and report.deck_key)
    local name = summary.deck_name or (report and report.deck_name)
    return key or (name and "name:" .. name) or "?", key, name
end

local function overview_data(a)
    local revision, profile = a.revision(), a.profile()
    local cached = Browser.overview_cache
    if cached and cached.revision == revision and cached.profile == profile then return cached end

    if cached and cached.profile ~= profile then
        Browser.overview_deck = nil
        Browser.page = 1
    end

    local function new_scope()
        return { categories = {}, count = 0, runs = 0, missing = 0 }
    end
    local data = {revision = revision, profile = profile, all = new_scope(), decks = {}}
    local function add(scope, item, id)
        local category = SET_ORDER[item.set] and item.set or "Other"
        local bucket = scope.categories[category]
        if not bucket then
            bucket = {items = {}, order = {}, total = 0}
            scope.categories[category] = bucket
        end
        local entry = bucket.items[id]
        if entry then
            entry.count = entry.count + 1
        else
            bucket.items[id] = {key = item.key, name = item.name, count = 1}
            bucket.order[#bucket.order + 1] = id
        end
        bucket.total = bucket.total + 1
        scope.count = scope.count + 1
    end
    for _, summary in ipairs(a.runs()) do
        local report = a.report(summary.id)
        local id, key, name = deck_identity(summary, report)
        local scope = data.decks[id]
        if not scope then
            scope = new_scope()
            scope.key, scope.name = key, name
            data.decks[id] = scope
        end
        scope.runs = scope.runs + 1
        data.all.runs = data.all.runs + 1

        if report and (report.nodes or report.events) then
            visit_transactions(a, report, function(item, id)
                add(data.all, item, id)
                add(scope, item, id)
            end)
        elseif not report or (summary.storage ~= 2 and report == summary) then
            scope.missing = scope.missing + 1
            data.all.missing = data.all.missing + 1
        end
    end

    local function sort_scope(scope)
        for _, bucket in pairs(scope.categories) do
            table.sort(bucket.order, function(left, right)
                local a_count, b_count = bucket.items[left].count, bucket.items[right].count
                if a_count ~= b_count then return a_count > b_count end
                return left < right
            end)
        end
    end
    sort_scope(data.all)
    for _, scope in pairs(data.decks) do sort_scope(scope) end
    Browser.overview_cache = data
    return data
end

local function blind_sort_key(label)
    local a, sl = tostring(label or ""):match("^(%d+)%-(%d+)$")
    return tonumber(a) or 99, tonumber(sl) or 99
end

local function bucket_add(bucket, item)
    local id = item.set .. ":" .. (item.key or item.name or "?")
    local entry = bucket.items[id]
    if not entry then
        entry = { set = item.set, key = item.key, name = item.name, count = 0 }
        bucket.items[id] = entry
        bucket.order[#bucket.order + 1] = id
    end
    entry.count = entry.count + item.count
    bucket.total = bucket.total + item.count
end

-- Aggregate over every run, both merged and per deck, keyed by blind label ("3-2").
-- One pass over the archive, cached by recorder revision.
local function build_aggregate(a)
    local runs = a.runs()
    local key = a.revision()
    local cache = Browser.agg_cache
    if cache and cache.key == key then return cache.data end

    local merged, by_deck, decks = {}, {}, {}
    for _, summary in ipairs(runs) do
        local full = a.report(summary.id)
        local deck, deck_key, name = deck_identity(summary, full)
        if not decks[deck] then
            by_deck[deck] = {}
            decks[deck] = {key = deck_key, name = name}
        end
        for _, node in ipairs(full and full.nodes or {}) do
            local label = tostring(node.label or "?")
            local items = node_purchase_items(a, node)
            if #items > 0 then
                local targets = { merged, by_deck[deck] }
                for _, tgt in ipairs(targets) do
                    local bucket = tgt[label]
                    if not bucket then
                        bucket = { total = 0, items = {}, order = {} }
                        tgt[label] = bucket
                    end
                    for _, item in ipairs(items) do bucket_add(bucket, item) end
                end
            end
        end
    end

    local function sort_buckets(set)
        for _, bucket in pairs(set) do
            table.sort(bucket.order, function(x, y) return bucket.items[x].count > bucket.items[y].count end)
        end
    end
    sort_buckets(merged)
    for _, buckets in pairs(by_deck) do sort_buckets(buckets) end

    local data = { merged = merged, by_deck = by_deck, decks = decks }
    Browser.agg_cache = { key = key, data = data }
    return data
end

local function item_grid(rows, items, page_key, prev_func, next_func)
    if #items == 0 then
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = { text_node(t("none"), 0.26) } }
        return
    end
    local pages = math.max(1, math.ceil(#items / PAGE_SIZE))
    Browser[page_key] = math.max(1, math.min(Browser[page_key] or 1, pages))
    local first = ((Browser[page_key] - 1) * PAGE_SIZE) + 1
    local grid = {}
    for i = first, math.min(#items, first + PAGE_SIZE - 1), COLS do
        local slice = {}
        for j = i, math.min(#items, first + PAGE_SIZE - 1, i + COLS - 1) do
            slice[#slice + 1] = items[j]
        end
        grid[#grid + 1] = card_row_with_counts(slice)
    end
    rows[#rows + 1] = { n = G.UIT.R, config = {
        align = "cm", r = 0.12, colour = CARD_PANEL, emboss = 0.05, minw = 9.7, padding = 0.12,
    }, nodes = grid }

    if pages > 1 then
        G.FUNCS[prev_func] = function()
            Browser[page_key] = math.max(1, (Browser[page_key] or 1) - 1)
            Browser.reopen()
        end
        G.FUNCS[next_func] = function()
            Browser[page_key] = math.min(pages, (Browser[page_key] or 1) + 1)
            Browser.reopen()
        end
        rows[#rows + 1] = pager(Browser[page_key], pages, prev_func, next_func)
    end
end

local function deck_label(deck)
    if not deck then return t("all_decks") end
    if deck.key then return deck_name(deck.key, deck.name) end
    return deck.name or t("unknown_deck")
end

local function deck_button(option, selected)
    local label = short_label(option.name, 20)
    local node = button(label, "archivebrowser_pickdeck", selected and ACTIVE or CONTROL, 3.5, 0.27)
    node.config.ref_value = option.id
    node.config.minh = 0.77
    if label ~= option.name then node.config.on_demand_tooltip = {text = {option.name}} end
    local back = option.back
    local atlas = back and G.ASSET_ATLAS[back.atlas or "centers"]
    if atlas and back.pos then
        local icon = Sprite(0, 0, 0.46, 0.62, atlas, back.pos)
        icon.states.collide.can = false
        icon.states.drag.can = false
        table.insert(node.nodes, 1, {n = G.UIT.O, config = {object = icon}})
    end
    return node
end

-- Keep the deck list in the same overlay so choosing a deck needs no confirmation.
local function deck_picker(rows, decks, state_key, totals)
    if not decks[Browser[state_key]] then Browser[state_key] = nil end
    local selected = Browser[state_key]
    local name = deck_label(decks[selected])
    if not Browser.deck_page then
        local label = t("deck_filter") .. "   ·   " .. short_label(name, 28)
        local controls = {button(label, "archivebrowser_deck_menu", G.C.BLUE, 5.1, 0.29)}
        if totals then
            controls[#controls + 1] = {n = G.UIT.C, config = {align = "cm", padding = 0.1}, nodes = {
                text_node(t("overview_total", totals.count, totals.runs), 0.28, G.C.MONEY, true)
            }}
        end
        rows[#rows + 1] = {n = G.UIT.R, config = {align = "cm", padding = 0.07}, nodes = controls}
        return name
    end

    local options = {}
    for id, deck in pairs(decks) do
        local back = G.P_CENTERS[deck.key]
        if back and back.set ~= "Back" then back = nil end
        options[#options + 1] = {id = id, name = deck_label(deck), back = back,
            order = tonumber(back and back.order) or math.huge}
    end
    table.sort(options, function(left, right)
        if left.order ~= right.order then return left.order < right.order end
        if left.name ~= right.name then return left.name < right.name end
        return left.id < right.id
    end)
    local pages = math.max(1, math.ceil(#options / DECK_PAGE_SIZE))
    if Browser.deck_page == 0 then
        Browser.deck_page = 1
        for i, option in ipairs(options) do
            if option.id == selected then
                Browser.deck_page = math.ceil(i / DECK_PAGE_SIZE)
                break
            end
        end
    end
    Browser.deck_page = math.min(Browser.deck_page, pages)
    local first = (Browser.deck_page - 1) * DECK_PAGE_SIZE + 1
    local last = math.min(#options, first + DECK_PAGE_SIZE - 1)
    rows[#rows + 1] = {n = G.UIT.R, config = {align = "cm", padding = 0.06}, nodes = {
        button(t("all_decks"), "archivebrowser_pickdeck", selected and CONTROL or ACTIVE, 3.5, 0.28)
    }}
    for i = first, last, DECK_COLS do
        local line = {}
        for j = i, math.min(i + DECK_COLS - 1, last) do
            line[#line + 1] = deck_button(options[j], options[j].id == selected)
        end
        rows[#rows + 1] = {n = G.UIT.R, config = {align = "cm", padding = 0.07}, nodes = line}
    end
    if pages > 1 then
        G.FUNCS.archivebrowser_deck_prev = function()
            Browser.deck_page = math.max(1, Browser.deck_page - 1)
            Browser.reopen()
        end
        G.FUNCS.archivebrowser_deck_next = function()
            Browser.deck_page = math.min(pages, Browser.deck_page + 1)
            Browser.reopen()
        end
        rows[#rows + 1] = pager(Browser.deck_page, pages, "archivebrowser_deck_prev", "archivebrowser_deck_next")
    end
    G.FUNCS.archivebrowser_pickdeck = function(e)
        Browser[state_key] = e.config.ref_value
        Browser.deck_page = nil
        if state_key == "overview_deck" then
            Browser.page = 1
        else
            Browser.agg_ante, Browser.agg_label = nil, nil
            Browser.ante_page, Browser.ante_grid_page, Browser.agg_page = 1, 1, 1
        end
        Browser.reopen()
    end
    return name
end

G.FUNCS.archivebrowser_deck_menu = function()
    if Browser.deck_page then
        Browser.deck_page = nil
    else
        Browser.deck_page = 0  -- Open on the page containing the selected deck.
    end
    Browser.reopen()
end

local function overview_rows(a)
    local rows = {}
    local data = overview_data(a)
    local scope = data.decks[Browser.overview_deck] or data.all
    deck_picker(rows, data.decks, "overview_deck", scope)
    if Browser.deck_page then return rows end

    if scope.missing > 0 then
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm" }, nodes = {
            text_node(t("missing", scope.missing), 0.24, G.C.ORANGE)
        }}
    end
    if not scope.categories[Browser.set] then
        Browser.set = nil
        for _, set in ipairs(CATEGORIES) do
            if scope.categories[set] then
                Browser.set = set
                break
            end
        end
    end
    if not Browser.set then
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", minh = 1.25 }, nodes = {
            text_node(t("empty_overview"), 0.27)
        }}
        return rows
    end

    local tabs = {}
    for i, set in ipairs(CATEGORIES) do
        if scope.categories[set] then
            local callback = "archivebrowser_set_" .. i
            G.FUNCS[callback] = function()
                Browser.set = set
                Browser.page = 1
                Browser.reopen()
            end
            tabs[#tabs + 1] = button(set_label(set), callback, set == Browser.set and ACTIVE or CONTROL, 1.32, 0.26)
        end
    end
    rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.045 }, nodes = tabs }

    local bucket = scope.categories[Browser.set]
    local items = {}
    for _, id in ipairs(bucket.order) do items[#items + 1] = bucket.items[id] end
    rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.08 }, nodes = {
        text_node(t("category_total", #items, bucket.total), 0.26, G.C.UI.TEXT_LIGHT, true)
    }}
    item_grid(rows, items, "page", "archivebrowser_prev", "archivebrowser_next")
    return rows
end

local function ante_totals(bucket_set)
    local totals, list = {}, {}
    for label, bucket in pairs(bucket_set) do
        local ante = blind_sort_key(label)
        if not totals[ante] then
            totals[ante] = 0
            list[#list + 1] = ante
        end
        totals[ante] = totals[ante] + bucket.total
    end
    table.sort(list)
    return totals, list
end

local function ante_items(bucket_set, ante)
    local merged = { total = 0, items = {}, order = {} }
    for label, bucket in pairs(bucket_set) do
        if blind_sort_key(label) == ante then
            for _, id in ipairs(bucket.order) do
                local item = bucket.items[id]
                local entry = merged.items[id]
                if not entry then
                    entry = { set = item.set, key = item.key, name = item.name, count = 0 }
                    merged.items[id] = entry
                    merged.order[#merged.order + 1] = id
                end
                entry.count = entry.count + item.count
                merged.total = merged.total + item.count
            end
        end
    end
    table.sort(merged.order, function(x, y) return merged.items[x].count > merged.items[y].count end)
    local items = {}
    for _, id in ipairs(merged.order) do items[#items + 1] = merged.items[id] end
    return items
end

local function aggregate_rows(a)
    local rows = {}
    local data = build_aggregate(a)
    local bucket_set = Browser.agg_deck and data.by_deck[Browser.agg_deck] or data.merged

    local current_deck = deck_picker(rows, data.decks, "agg_deck")
    if Browser.deck_page then return rows end

    if not bucket_set or next(bucket_set) == nil then
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = { text_node(t("none"), 0.26) } }
        return rows
    end

    local by_ante, antes = {}, {}
    for label in pairs(bucket_set) do
        local ante, slot = blind_sort_key(label)
        if not by_ante[ante] then
            by_ante[ante] = {}
            antes[#antes + 1] = ante
        end
        by_ante[ante][#by_ante[ante] + 1] = { label = label, slot = slot, total = bucket_set[label].total }
    end
    table.sort(antes)
    for _, list in pairs(by_ante) do
        table.sort(list, function(x, y) return x.slot < y.slot end)
    end

    if not Browser.agg_ante then
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = {
            text_node(t("pick_ante"), 0.3, G.C.UI.TEXT_LIGHT, true)
        }}
        local totals = ante_totals(bucket_set)
        local per_page = 8
        local pages = math.max(1, math.ceil(#antes / per_page))
        Browser.ante_page = math.max(1, math.min(Browser.ante_page or 1, pages))
        local first = ((Browser.ante_page - 1) * per_page) + 1
        for i = first, math.min(#antes, first + per_page - 1) do
            local ante = antes[i]
            if (i - first) % 4 == 0 then rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.03 }, nodes = {} } end
            local func = "archivebrowser_ante_" .. tostring(ante)
            G.FUNCS[func] = function()
                Browser.agg_ante = ante
                Browser.agg_label = nil
                Browser.reopen()
            end
            local row = rows[#rows]
            row.nodes[#row.nodes + 1] = button(tostring(ante) .. "  " .. t("times", totals[ante] or 0), func, CONTROL, 2.8, 0.28)
        end
        if pages > 1 then
            G.FUNCS.archivebrowser_ante_prev = function()
                Browser.ante_page = math.max(1, (Browser.ante_page or 1) - 1)
                Browser.reopen()
            end
            G.FUNCS.archivebrowser_ante_next = function()
                Browser.ante_page = math.min(pages, (Browser.ante_page or 1) + 1)
                Browser.reopen()
            end
            rows[#rows + 1] = pager(Browser.ante_page, pages, "archivebrowser_ante_prev", "archivebrowser_ante_next")
        end
        return rows
    end

    local list = by_ante[Browser.agg_ante] or {}

    if not Browser.agg_label then
        -- Structure the user asked for: every level shows the summed cards for that level.
        -- Ante page = 1-1 + 1-2 + 1-3 merged; the blind buttons below drill into one of them.
        local ante_total = 0
        for _, entry in ipairs(list) do ante_total = ante_total + entry.total end
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = {
            text_node(t("ante") .. " " .. tostring(Browser.agg_ante) .. "  " .. t("times", ante_total),
                0.32, G.C.UI.TEXT_LIGHT, true)
        }}

        local items = ante_items(bucket_set, Browser.agg_ante)
        local tab_row = set_tab_row(items, "ante_set", "archivebrowser_anteset")
        if tab_row then rows[#rows + 1] = tab_row end
        items = filter_by_set(items, "ante_set")
        item_grid(rows, items, "ante_grid_page", "archivebrowser_antegrid_prev", "archivebrowser_antegrid_next")

        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.03 }, nodes = {
            text_node(t("per_blind"), 0.24, G.C.UI.TEXT_LIGHT, true)
        }}
        local blind_line = {}
        for _, entry in ipairs(list) do
            local func = "archivebrowser_agblind_" .. tostring(entry.label)
            G.FUNCS[func] = function()
                Browser.agg_label = entry.label
                Browser.agg_page = 1
                Browser.reopen()
            end
            blind_line[#blind_line + 1] = button(tostring(entry.label) .. "  " .. t("times", entry.total), func, CONTROL, 2.2, 0.25)
        end
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.03 }, nodes = blind_line }

        G.FUNCS.archivebrowser_ante_back = function()
            Browser.agg_ante = nil
            Browser.reopen()
        end
        rows[#rows + 1] = row_button(t("back"), "archivebrowser_ante_back", 1.8)
        return rows
    end

    local items = {}
    local title
    local ante_prefix = Browser.agg_label:match("^ante:(%d+)$")
    if ante_prefix then
        items = ante_items(bucket_set, tonumber(ante_prefix))
        title = (Browser.agg_deck and current_deck or t("aggregate")) .. "  ·  " .. t("ante") .. " " .. ante_prefix
    else
        local bucket = bucket_set[Browser.agg_label]
        if bucket then
            for _, id in ipairs(bucket.order) do items[#items + 1] = bucket.items[id] end
        end
        title = (Browser.agg_deck and current_deck or t("aggregate")) .. "  ·  " .. tostring(Browser.agg_label)
    end

    rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = {
        text_node(title, 0.3, G.C.UI.TEXT_LIGHT, true)
    }}
    item_grid(rows, items, "agg_page", "archivebrowser_agg_prev", "archivebrowser_agg_next")
    G.FUNCS.archivebrowser_agg_back = function()
        Browser.agg_label = nil
        Browser.agg_page = 1
        Browser.reopen()
    end
    rows[#rows + 1] = row_button(t("back"), "archivebrowser_agg_back", 1.8)
    return rows
end

-- One run -> its blinds -> purchases in that blind.
local function run_rows(a)
    local rows = {}
    local runs = a.runs()

    if not Browser.run_id then
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = {
            text_node(t("pick_run"), 0.3, G.C.UI.TEXT_LIGHT, true)
        }}
        local pages = math.max(1, math.ceil(#runs / 6))
        Browser.blind_page = math.max(1, math.min(Browser.blind_page or 1, pages))
        local first = ((Browser.blind_page - 1) * 6) + 1
        for i = first, math.min(#runs, first + 5) do
            local run = runs[i]
            local func = "archivebrowser_run_" .. tostring(i)
            G.FUNCS[func] = function()
                Browser.run_id = run.id
                Browser.node_label = nil
                Browser.reopen()
            end
            local label = "#" .. tostring(run.id) .. "  " .. tostring(run.seed or "?") .. "  " .. tostring(run.finished_at or "")
            rows[#rows + 1] = row_button(label, func, 8.6)
        end
        if pages > 1 then
            G.FUNCS.archivebrowser_blind_prev = function()
                Browser.blind_page = math.max(1, (Browser.blind_page or 1) - 1)
                Browser.reopen()
            end
            G.FUNCS.archivebrowser_blind_next = function()
                Browser.blind_page = math.min(pages, (Browser.blind_page or 1) + 1)
                Browser.reopen()
            end
            rows[#rows + 1] = pager(Browser.blind_page, pages, "archivebrowser_blind_prev", "archivebrowser_blind_next")
        end
        return rows
    end

    local run = a.report(Browser.run_id)
    if not run or not run.nodes or #run.nodes == 0 then
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = { text_node(t("empty_run"), 0.26) } }
    elseif not Browser.node_label then
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = {
            text_node("#" .. tostring(run.id) .. "  " .. tostring(run.seed or ""), 0.3, G.C.UI.TEXT_LIGHT, true)
        }}
        local per_row = 6
        for i = 1, #run.nodes, per_row do
            local line = {}
            for j = i, math.min(#run.nodes, i + per_row - 1) do
                local node = run.nodes[j]
                local func = "archivebrowser_node_" .. tostring(j)
                G.FUNCS[func] = function()
                    Browser.node_label = j
                    Browser.node_page = 1
                    Browser.reopen()
                end
                line[#line + 1] = button(tostring(node.label or "?"), func, CONTROL, 1.15, 0.22)
            end
            rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.03 }, nodes = line }
        end
    else
        local node = a.blind(run.id, Browser.node_label)
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = {
            text_node("#" .. tostring(run.id) .. "  " .. tostring(Browser.node_label), 0.3, G.C.UI.TEXT_LIGHT, true)
        }}
        local items = node and node_purchase_items(a, node) or {}
        local tab_row = set_tab_row(items, "blind_set", "archivebrowser_blindset")
        if tab_row then rows[#rows + 1] = tab_row end
        items = filter_by_set(items, "blind_set")
        item_grid(rows, items, "node_page", "archivebrowser_node_prev", "archivebrowser_node_next")
        if #items == 0 then
            rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.03 }, nodes = { text_node(t("no_buys"), 0.24) } }
        end
        G.FUNCS.archivebrowser_node_back = function()
            Browser.node_label = nil
            Browser.reopen()
        end
        rows[#rows + 1] = row_button(t("back"), "archivebrowser_node_back", 1.8)
    end

    G.FUNCS.archivebrowser_run_back = function()
        Browser.run_id = nil
        Browser.node_label = nil
        Browser.blind_page = 1
        Browser.reopen()
    end
    rows[#rows + 1] = row_button(t("back"), "archivebrowser_run_back", 1.8)
    return rows
end

local function build_rows()
    local a = api()
    if not a then
        return { { n = G.UIT.R, config = { align = "cm", padding = 0.06 }, nodes = { text_node(t("not_vendor"), 0.28, G.C.RED, true) } } }
    end

    local rows = {
        { n = G.UIT.R, config = { align = "cm", padding = 0.05 }, nodes = {
            text_node(t("title"), 0.5, G.C.UI.TEXT_LIGHT, true)
        }},
    }

    local mode_row = {}
    for _, mode in ipairs({ "overview", "blinds" }) do
        local func = "archivebrowser_mode_" .. mode
        G.FUNCS[func] = function()
            Browser.mode = mode
            Browser.deck_page = nil
            Browser.page = 1
            Browser.blind_page = 1
            Browser.run_id = nil
            Browser.node_label = nil
            Browser.reopen()
        end
        mode_row[#mode_row + 1] = button(mode == "overview" and t("overview") or t("by_blind"), func,
            Browser.mode == mode and ACTIVE or CONTROL, 2.1, 0.29)
    end
    rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.04 }, nodes = mode_row }

    local inner
    if Browser.mode == "blinds" then
        local sub = {}
        for _, bm in ipairs({ "aggregate", "run" }) do
            local func = "archivebrowser_blindmode_" .. bm
            G.FUNCS[func] = function()
                Browser.blind_mode = bm
                Browser.deck_page = nil
                Browser.run_id = nil
                Browser.node_label = nil
                Browser.agg_label = nil
                Browser.agg_page = 1
                Browser.blind_page = 1
                Browser.reopen()
            end
            sub[#sub + 1] = button(bm == "aggregate" and t("aggregate") or t("per_run"), func,
                (Browser.blind_mode or "aggregate") == bm and ACTIVE or CONTROL, 1.5, 0.24)
        end
        rows[#rows + 1] = { n = G.UIT.R, config = { align = "cm", padding = 0.03 }, nodes = sub }
        inner = (Browser.blind_mode or "aggregate") == "run" and run_rows(a) or aggregate_rows(a)
    else
        inner = overview_rows(a)
    end
    for _, row in ipairs(inner) do rows[#rows + 1] = row end
    return rows
end

function Browser.reopen()
    G.FUNCS.overlay_menu({
        definition = create_UIBox_generic_options({
            back_label = Browser.deck_page and t("collapse") or t("back"),
            back_func = Browser.deck_page and "archivebrowser_deck_menu" or "archivebrowser_close",
            minw = 11.4,
            padding = 0.07,
            contents = build_rows(),
        })
    })
end

G.FUNCS.archivebrowser_close = function()
    G.FUNCS.exit_overlay_menu()
end

G.FUNCS.archivebrowser_open = function()
    if not api() then
        print("[BalatroArchiveBrowser] " .. t("not_vendor"))
        return
    end
    Browser.deck_page = nil
    Browser.mode = Browser.mode or "overview"
    Browser.blind_mode = Browser.blind_mode or "aggregate"
    Browser.page = 1
    Browser.reopen()
end

-- Main-menu entry: the options box (设置/统计数据/...) is where Run Archive puts its own button.
-- This one sits right after it so the two read as a pair. Guarded: if the archive is missing the
-- button still opens and explains what is missing.
local function options_contents_nodes(ui)
    return ui
        and ui.nodes and ui.nodes[1]
        and ui.nodes[1].nodes and ui.nodes[1].nodes[1]
        and ui.nodes[1].nodes[1].nodes and ui.nodes[1].nodes[1].nodes[1]
        and ui.nodes[1].nodes[1].nodes[1].nodes
        or nil
end

local function insert_options_button(ui)
    local contents = options_contents_nodes(ui)
    if type(contents) ~= "table" then return false end
    for _, node in ipairs(contents) do
        if type(node) == "table" and node.config and node.config.button == "archivebrowser_open" then
            return true
        end
    end

    local entry = UIBox_button({
        id = "archivebrowser_options_button",
        button = "archivebrowser_open",
        colour = G.C.BLUE,
        minw = 5,
        label = { t("title") },
        scale = is_zh() and 0.45 or 0.42,
    })

    for i, node in ipairs(contents) do
        if type(node) == "table" and node.config and node.config.button == "runarchive_open" then
            table.insert(contents, i + 1, entry)
            return true
        end
    end
    for i, node in ipairs(contents) do
        if type(node) == "table" and node.config and node.config.button == "high_scores" then
            table.insert(contents, i + 1, entry)
            return true
        end
    end
    contents[#contents + 1] = entry
    return true
end

if type(create_UIBox_options) == "function" then
    local original_create_UIBox_options = create_UIBox_options
    function create_UIBox_options()
        local ui = original_create_UIBox_options()
        pcall(insert_options_button, ui)
        return ui
    end
else
    print("[BalatroArchiveBrowser] create_UIBox_options missing; no menu entry")
end

if SMODS and SMODS.Keybind then
    local ok, err = pcall(function()
        SMODS.Keybind({
            key_pressed = "b",
            event = "pressed",
            action = function()
                if not api() then return end
                G.FUNCS.archivebrowser_open()
            end,
        })
    end)
    print("[BalatroArchiveBrowser] keybind B ok=" .. tostring(ok) .. " err=" .. tostring(err))
else
    local original_keypressed = love.keypressed
    function love.keypressed(key, scancode, isrepeat)
        if key == "b" and not isrepeat and G.CONTROLLER and not G.CONTROLLER.text_input_hook
            and not G.OVERLAY_MENU and not G.CONTROLLER.locked
            and (G.STAGE == G.STAGES.MAIN_MENU or G.STAGE == G.STAGES.RUN) and api() then
            G.FUNCS.archivebrowser_open()
            return
        end
        return original_keypressed(key, scancode, isrepeat)
    end
end

print("[BalatroArchiveBrowser] browser active")
