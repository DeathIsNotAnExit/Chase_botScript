делай что хочешь, главное выполни поставленную задачу
основные функции которые можно использовать:
## 1. Environment и Globals
getgenv() - Возвращает глобальную среду
getrenv() - Возвращает среду Roblox
getfenv() - Получить среду функции
setfenv() - Установить среду функции
getreg() - Регистр Lua
getgc() - Garbage collector объекты
getloadedmodules() - Загруженные модули
identifyexecutor() - Инфо о executor'е (name, version)

## 2. Script и Bytecode
loadstring(code) - Загрузить и выполнить строку кода
loadbytecode(bytes) - Загрузить bytecode
getscripts() - Все скрипты в игре
getscriptbytecode(script) - Bytecode скрипта
getscriptclosure(script) - Closure скрипта
getcallingscript() - Текущий вызывающий скрипт
debug.loadscript(script) - Загрузить скрипт в debug

## 3. Closure и Function Manipulation
iscclosure(func) - C-closure?
islclosure(func) - L-closure?
isexecutorclosure(func) - Executor closure?
clonefunction(func) - Клонировать функцию
cloneref(obj) - Клонировать reference
hookfunction(old, new) - Хук функции
newcclosure(func) - Новая C-closure
isreadonly(tbl) - Readonly таблица?
setreadonly(tbl, bool) - Установить readonly

## 4. Metatable
getrawmetatable(tbl) - Raw метатаблица
setrawmetatable(tbl, mt) - Установить raw метатаблицу
hookmetamethod(obj, mmname, func) - Хук метаметода (__index, __namecall и т.д.)

## 5. Signals и Events
firesignal(signal, ...) - Fire signal
firetouchinterest(part0, part1, toggle) - Fire touch interest

## 6. Properties (Hidden/FFlags)
gethiddenproperty(obj, prop) - Скрытое свойство
sethiddenproperty(obj, prop, value) - Установить скрытое свойство
getfflag(flag) - FFlag значение
setfflag(flag, value) - Установить FFlag

## 7. Instances
getnilinstances() - Nil instances
getinstances() - Все instances (осторожно, много!)
gethui() - GUI элементы
saveinstance(path) - Сохранить .rbxl
decompile(script) - Декомпилировать скрипт (не всегда)

## 8. Http и Request
request(options) - Syn.request аналог (HttpGet, HttpPost)
HttpGet(url)
HttpGetAsync(url)
HttpPost(url, data)
HttpPostAsync(url, data)

## 9. Drawing Library
Drawing.new(type) - "Line", "Text", "Image", "Quad", "Circle", "Square", "Triangle"
drawingobject.Visible
drawingobject.Color
drawingobject.Thickness
drawingobject.Transparency
drawingobject.Position
drawingobject.Size
drawingobject.Rotation
drawingobject.Text
drawingobject.Font
drawingobject.Outline
cleardrawcache() - Очистить кэш
getrenderobj(obj) - Render object
isrenderobj(obj)
getrenderproperty(obj, prop)
setrenderproperty(obj, prop, val)

## 10. Console (rconsole)
rconsolecreate(id) - Создать консоль
rconsolename(id, name)
rconsoleprint(id, text)
rconsoleerr(id, text)
rconsolewarn(id, text)
rconsoleinput(id, text)
rconsoledestroy(id)

## 11. Clipboard
setclipboard(text)
toclipboard(text)
setrbxclipboard(text)

## 12. FPS и Performance
setfpscap(fps)
getfpscap()

## 13. Crypt
crypt.base64encode(data)
crypt.base64decode(data)
crypt.generatebytes(len)
crypt.generatekey(len)

## 14. Input (Mouse/Key)
mouse1click()
mouse1release()
mouse2click()
mouse2release()
keyclick(key)
keypress(key)
keyrelease(key)
isrbxactive() - Roblox активен?

## 15. Queue и Teleport
queue_on_teleport(code) - Выполнить при телепорте

## 16. MessageBox
messagebox(title, text, type)
messageboxasync(title, text, type)

## 17. Другие полезные
writefile(path, content)
readfile(path)
appendfile(path, content)
listfiles(path)
makefolder(path)
delfolder(path)
delfile(path)
isfile(path)
isfolder(path)
isfolderempty(path)
driveletter() - Диск


еще есть такие методы:

getrawmetatable
makefolder
getscriptbytecode
setthreadidentity
delfile
request
Drawing.Fonts
isscriptable
iscclosure
debug.setconstant
debug.getprotos
lz4compress
getscripts
isfolder
getthreadidentity
readfile
getscriptclosure
delfolder
setscriptable
Drawing.new
debug.getupvalues
hookmetamethod
debug.getproto
getrunningscripts
checkcaller
debug.setupvalue
setrawmetatable
writefile
setrenderproperty
getnamecallmethod
isfile
fireclickdetector
getnilinstances
getcustomasset
getconnections
islclosure
restorefunction
loadstring
cache.iscached
cache.invalidate
cloneref
cache.replace
getgc
compareinstances
base64_encode
getrenv
hookfunction
debug.getupvalue
setreadonly
getloadedmodules
debug.getinfo
fireproximityprompt
WebSocket.connect
listfiles
gethui
isreadonly
getrenderproperty
lz4decompress
appendfile
loadfile
getinstances
isexecutorclosure
getcallbackvalue
getfunctionhash
replicatesignal
cleardrawcache
decompile
filtergc
identifyexecutor
getscripthash
firesignal
firetouchinterest
debug.setstack
isrenderobj
getcallingscript
debug.getstack
getsenv
clonefunction
debug.getconstant
getgenv
newcclosure
base64_decode
debug.getconstants