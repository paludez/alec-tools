-- Runs one Alec Tools test inside Max and returns only the non-PASS lines it printed.
-- Usage through MCP: fileIn "<this file>" then AlecTest_run "<absolute path of tests/x_test.ms>"
global AlecTest_readFrom = fn readFrom logFile offset =
(
	local fs = dotNetObject "System.IO.FileStream" logFile (dotNetClass "System.IO.FileMode").Open \
		(dotNetClass "System.IO.FileAccess").Read (dotNetClass "System.IO.FileShare").ReadWrite
	fs.Seek offset (dotNetClass "System.IO.SeekOrigin").Begin
	local text = (dotNetObject "System.IO.StreamReader" fs).ReadToEnd()
	fs.Close()
	text
)

global AlecTest_libFile = pathConfig.normalizePath (getFilenamePath (getThisScriptFilename()) + "../../../tests/testLib.ms")  -- shared test helpers

-- Saves a copy of the open scene to the temp folder and returns its path, "" for an empty scene. The user's Hold is not touched.
global AlecTest_copyScene = fn copyScene =
(
	if objects.count == 0 and maxFileName == "" then "" else
	(
		local file = getDir #temp + "/AlecTest_scene_" + (timeStamp() as string) + "_" + (random 1000 9999 as string) + ".max"
		if not (saveMaxFile file useNewFile:false clearNeedSaveFlag:false quiet:true) or not (doesFileExist file) do
			throw "could not copy the open scene, nothing was run"
		file
	)
)

-- Refuses a scene with unsaved changes. Otherwise the test runs in an empty scene, which is reset again at the end; the user
-- reopens their own file. A tool still running (startTool) would hold the test until a right click: max select ends it.
global AlecTest_run = fn run testFile =
(
	if getSaveRequired() do return "REFUSED: the open scene has unsaved changes, nothing was run"
	local sceneFile = maxFilePath + maxFileName
	local sceneCopy = AlecTest_copyScene()
	max select
	resetMaxFile #noPrompt
	AlecTools_reload()
	local logFile = getDir #userScripts + "/AlecTools.listener.log"
	local offset = if doesFileExist logFile then getFileSize logFile else 0
	local crash = undefined
	try (fileIn AlecTest_libFile; fileIn testFile) catch (crash = getCurrentException())
	flushLog()
	local out = ""
	for line in filterString (AlecTest_readFrom logFile offset) "\r\n" splitEmptyTokens:false \
		where not (matchPattern line pattern:"PASS*") do out += line + "\n"
	resetMaxFile #noPrompt
	if sceneCopy != "" do out += "SCENE was " + sceneFile + ", copy: " + sceneCopy + "\n"
	if crash != undefined do out += "EXCEPTION " + crash + "\n"
	if out == "" then "no output" else out
)
