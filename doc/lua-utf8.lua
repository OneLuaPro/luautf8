-- Pandoc filter for lua-utf8.html. It replaces each line {{name}} of
-- doc/lua-utf8.md.in by the section of README.md that describes the function
-- and compares the page with lutf8lib.c. A dead link, a section of README.md
-- that is not used, an undocumented function or value and the documentation of
-- one that does not exist are errors and stop the build.
--
-- README.md is the unchanged file of starwing/luautf8. It describes the
-- functions known from string and utf8 only in the text of its chapter
-- "Usage", so doc/lua-utf8.md.in has its own sections for them. Look at this
-- chapter when changes of the original are merged.
--
-- Metadata: readme = README.md, source = lutf8lib.c

local stringify = pandoc.utils.stringify

local function readFile (name)
   local file = assert(io.open(name, "r"))
   local text = file:read("a")
   file:close()
   return text
end

-- Name of the function or value in a heading such as utf8.next(s [, i])
local function nameOf (block)
   if block.t == "Header" and block.level == 3 then
      return stringify(block):match("^utf8%.[%a_][%w_]*")
   end
end

-- Turns the headings with signatures into a short heading, followed by the
-- signatures in a box. Several headings in a row become one.
local function shortHeadings (blocks)
   local result = pandoc.Blocks({})
   local i = 1
   while i <= #blocks do
      if nameOf(blocks[i]) then
         local names, signatures = pandoc.List(), pandoc.List()
         repeat
            local name = nameOf(blocks[i])
            if not names:includes(name) then
               names:insert(name)
            end
            signatures:insert(stringify(blocks[i]))
            i = i + 1
         until not blocks[i] or not nameOf(blocks[i])
         result:insert(pandoc.Header(2, pandoc.Code(table.concat(names, ", ")),
                                     pandoc.Attr(names[1])))
         if signatures[1]:find("(", 1, true) then
            result:insert(pandoc.CodeBlock(table.concat(signatures, "\n"),
                                           pandoc.Attr("", { "signature" })))
         end
      else
         result:insert(blocks[i])
         i = i + 1
      end
   end
   return result
end

-- Sections of README.md that describe functions, by the name of the first one
local function readmeSections (readme)
   local sections, current = {}, nil
   for i, block in ipairs(readme.blocks) do
      local name = nameOf(block)
      if name then
         if not (current and nameOf(readme.blocks[i - 1])) then
            assert(not sections[name],
                   "lua-utf8 docs: two sections in README.md for " .. name)
            current = pandoc.Blocks({})
            sections[name] = current
         end
      elseif block.t == "Header" and block.level <= 3 then
         current = nil
      end
      if current then
         current:insert(block)
      end
   end
   return sections
end

local function insertSections (blocks, sections)
   local result = pandoc.Blocks({})
   for _, block in ipairs(blocks) do
      local name = block.t == "Para" and stringify(block):match("^{{(.+)}}$")
      if name then
         assert(sections[name],
                "lua-utf8 docs: no section in README.md for " .. name)
         result:extend(sections[name])
         sections[name] = nil
      else
         result:insert(block)
      end
   end
   local name = next(sections)
   assert(not name, "lua-utf8 docs: section of README.md not used: "
          .. tostring(name))
   return result
end

-- Functions and values of the module table in luaopen_utf8()
local function compareNames (blocks, source)
   local documented = {}
   for _, block in ipairs(blocks) do
      if block.t == "Header" then
         for name in stringify(block):gmatch("utf8%.([%a_][%w_]*)") do
            documented[name] = true
         end
      end
   end

   local missing = pandoc.List()
   local function check (name)
      if not documented[name] then
         missing:insert(name)
      end
      documented[name] = nil
   end
   local body = assert(source:match("\nLUALIB_API int luaopen_utf8%b() (%b{})"),
                       "lua-utf8 docs: no luaopen_utf8() in lutf8lib.c")
   local count = 0
   for name in body:gmatch("[%s,]ENTRY%(([%w_]+)%),") do
      check(name)
      count = count + 1
   end
   assert(count > 0, "lua-utf8 docs: no function table in lutf8lib.c")
   for name in body:gmatch('lua_setfield%(L, %-2, "([%w_]+)"%)') do
      check(name)
   end
   for name in pairs(documented) do
      missing:insert(name .. " (only in the documentation)")
   end
   if #missing > 0 then
      missing:sort()
      error("lua-utf8 docs: not documented: " .. table.concat(missing, ", "))
   end
end

local function checkLinks (doc)
   local ids = {}
   doc:walk({
      Header = function (header)
         assert(not ids[header.identifier],
                "lua-utf8 docs: two headings with the id " .. header.identifier)
         ids[header.identifier] = true
      end
   })
   doc:walk({
      Link = function (link)
         local id = link.target:match("^#(.+)$")
         assert(not id or ids[id], "lua-utf8 docs: no heading for the link #"
                .. tostring(id))
      end
   })
end

function Pandoc (doc)
   local readme = pandoc.read(readFile(stringify(doc.meta.readme)), "gfm")
   doc.blocks = insertSections(doc.blocks, readmeSections(readme))
   doc.blocks = shortHeadings(doc.blocks)
   compareNames(doc.blocks, readFile(stringify(doc.meta.source)))
   checkLinks(doc)
   doc.meta.readme, doc.meta.source = nil, nil
   return doc
end
