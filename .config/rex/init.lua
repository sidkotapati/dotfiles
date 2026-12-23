-- Forward Command-P to Telescope in Neovim.
rex.bind("cmd+p", "pane.send_key", { key = "f9" })

-- Forward Command-F to the existing in-file finder.
rex.bind("cmd+f", "pane.send_key", { key = "f12" })


-- Forward Command-L to the Neovim Codex sidebar.
rex.bind("cmd+l", "pane.send_key", { key = "f8" })

-- On-demand inline Codex suggestions in Neovim.
rex.bind("alt+space", "pane.send_key", { key = "f6" })

-- Option+1/2/3 sets the column count in the active tab.
local function tiled_layout(window_id)
  local view = assert(rex.session.view{})
  for _, window in ipairs(view.windows) do
    if window.window_id == (window_id or view.active_window_id) then
      for _, layer in ipairs(window.layers) do
        if layer.kind == "tiled" then
          return layer.layout, window.window_id, view.session_id
        end
      end
    end
  end
  error("No tiled layout in this tab")
end

-- Each divider's ratio is relative to its own subtree.
local function balance(node)
  if node.block_id then return 1, node.block_id, node.block_id end
  local split = node.split
  local left, first, before = balance(split.before)
  local right, after, last = balance(split.after)
  local ratio = left / (left + right)
  if math.abs(split.ratio - ratio) > 0.000001 then
    assert(rex.session.resize_pane{
      direction = "horizontal", before_block_id = before,
      after_block_id = after, ratio = ratio,
    })
  end
  return left + right, first, last
end

local function arrange(count)
  local root, window, session = tiled_layout()
  local panes, stacked = {}, false
  local function collect(node)
    if node.block_id then
      panes[#panes + 1] = node
    else
      if node.split.direction == "vertical" then stacked = true end
      collect(node.split.before)
      collect(node.split.after)
    end
  end
  collect(root)
  table.sort(panes, function(a, b)
    if a.rect[1] == b.rect[1] then return a.rect[2] < b.rect[2] end
    return a.rect[1] < b.rect[1]
  end)

  for i = #panes, count + 1, -1 do
    assert(rex.call("block.close", {
      session_id = session, block_id = panes[i].block_id,
      keep_last = true, undoable = true,
    }))
  end
  if stacked then
    for i = 2, math.min(count, #panes) do
      assert(rex.session.move_block{
        block_id = panes[i].block_id, anchor_block_id = panes[i-1].block_id,
        direction = "horizontal", side = "after",
      })
    end
  end
  local anchor = panes[#panes].block_id
  for i = #panes + 1, count do
    local result = assert(rex.session.new_split{
      anchor_id = anchor, direction = "horizontal", side = "after",
      layout = rex.layout.block{ flavor = "com.superlogical.terminal.shell" },
    })
    anchor = result.block_ids[1]
  end
  balance(tiled_layout(window))
end

for n = 1, 3 do
  local name = "arrange_columns_" .. n
  rex.action{
    name = name, title = "Arrange into " .. n .. (n == 1 and " column" or " columns"),
    run = function() arrange(n) end,
  }
  rex.bind("alt+" .. n, name)
end
