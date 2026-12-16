-- Helpers for the session.view layout tree.
-- Leaves are { block_id, rect }; splits are { split = { direction, before, after } }.
local M = {}

-- First block in a subtree (a block to anchor against).
function M.first_block(node)
  if node.block_id then return node.block_id end
  if node.split then return M.first_block(node.split.before) end
end

-- The split directly holding block `id`, which side it's on, and the other side.
function M.find_parent(node, id)
  local s = node and node.split
  if not s then return nil end
  if s.before.block_id == id then return s, "before", s.after end
  if s.after.block_id == id then return s, "after", s.before end
  local p, side, sib = M.find_parent(s.before, id)
  if p then return p, side, sib end
  return M.find_parent(s.after, id)
end

-- Every leaf (block) in a subtree, in layout order.
function M.leaves(node, out)
  out = out or {}
  if not node then return out end
  if node.block_id then table.insert(out, node) end
  if node.split then M.leaves(node.split.before, out); M.leaves(node.split.after, out) end
  return out
end

-- The layout that holds block `id`, its leaf, and its split parent/side/sibling.
function M.locate(id)
  local view, err = rex.session.view{}
  if err ~= nil then error(err, 0) end
  for _, w in ipairs(view.windows) do
    for _, layer in ipairs(w.layers) do
      for _, leaf in ipairs(M.leaves(layer.layout)) do
        if leaf.block_id == id then
          local split, side, sibling = M.find_parent(layer.layout, id)
          return layer.layout, leaf, split, side, sibling
        end
      end
    end
  end
end

-- A terminal block's current directory, or nil if it doesn't report one.
function M.block_cwd(block_id)
  if not block_id then return nil end
  local ok, r = pcall(rex.block.call, "com.superlogical.terminal", "pwd", { block_id = block_id })
  if not ok or not r or not r.pwd then return nil end
  local cwd = r.pwd:gsub("^file://[^/]*", "")
  cwd = cwd:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
  return cwd
end

-- The active window (tab) in a session.view result.
function M.active_window(view)
  for _, w in ipairs(view.windows) do
    if w.window_id == view.active_window_id then return w end
  end
end

return M
