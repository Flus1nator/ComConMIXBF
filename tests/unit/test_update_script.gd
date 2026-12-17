extends GutTest
## Tests für UpdateScript (Hilfsskripte zum Dateitausch).


func test_windows_batch_waits_copies_and_restarts() -> void:
	var bat := UpdateScript.windows_batch(4242, "C:/Users/r/AppData/update/staging", "D:/Spiele/CCM", "ComConMIXBF.exe")
	assert_string_contains(bat, "PID eq 4242")
	assert_string_contains(bat, "xcopy /E /Y /I /Q \"C:\\Users\\r\\AppData\\update\\staging\\*\" \"D:\\Spiele\\CCM\\\"")
	assert_string_contains(bat, "start \"\" \"D:\\Spiele\\CCM\\ComConMIXBF.exe\"")
	assert_true(bat.find("goto wait") < bat.find("xcopy"), "erst warten, dann kopieren")
	assert_true(bat.find("xcopy") < bat.find("start \"\""), "erst kopieren, dann starten")
	assert_string_contains(bat, "\r\n")


func test_linux_shell_waits_extracts_and_restarts() -> void:
	var sh := UpdateScript.linux_shell(77, "/home/r/.local/share/x/update/a.tar.gz", "/opt/ccm", "ComConMIXBF.x86_64")
	assert_true(sh.begins_with("#!/bin/sh"))
	assert_string_contains(sh, "kill -0 77")
	assert_string_contains(sh, "tar -xzf '/home/r/.local/share/x/update/a.tar.gz' -C '/opt/ccm'")
	assert_string_contains(sh, "nohup '/opt/ccm/ComConMIXBF.x86_64'")
	assert_true(sh.find("kill -0") < sh.find("tar -xzf"))
