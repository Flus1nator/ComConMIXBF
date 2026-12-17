class_name UpdateScript
extends RefCounted
## Erzeugt das kleine Hilfsskript, das nach dem Beenden des Spiels die Dateien
## austauscht und das Spiel neu startet. (Eine laufende .exe kann sich unter
## Windows nicht selbst überschreiben.)


## Windows-Batch: wartet auf das Ende des Spiels (PID), kopiert die entpackten
## Dateien über die Installation und startet das Spiel neu.
static func windows_batch(pid: int, staging_dir: String, install_dir: String, exe_name: String) -> String:
	var staging := staging_dir.replace("/", "\\")
	var install := install_dir.replace("/", "\\")
	var lines := PackedStringArray([
		"@echo off",
		"setlocal",
		":wait",
		"tasklist /FI \"PID eq %d\" 2>NUL | find \"%d\" >NUL" % [pid, pid],
		"if not errorlevel 1 (",
		"  timeout /t 1 /nobreak >NUL",
		"  goto wait",
		")",
		"xcopy /E /Y /I /Q \"%s\\*\" \"%s\\\" >NUL" % [staging, install],
		"if errorlevel 1 (",
		"  echo Update fehlgeschlagen. Bitte das Spiel neu herunterladen.",
		"  pause",
		"  exit /b 1",
		")",
		"start \"\" \"%s\\%s\"" % [install, exe_name],
		"rmdir /S /Q \"%s\"" % staging,
		"endlocal",
	])
	return "\r\n".join(lines) + "\r\n"


## Linux-Shell: wartet auf das Ende des Spiels, entpackt das Archiv über die
## Installation und startet das Spiel neu.
static func linux_shell(pid: int, archive_path: String, install_dir: String, exe_name: String) -> String:
	var lines := PackedStringArray([
		"#!/bin/sh",
		"while kill -0 %d 2>/dev/null; do sleep 1; done" % pid,
		"tar -xzf '%s' -C '%s' || exit 1" % [archive_path, install_dir],
		"chmod +x '%s/%s'" % [install_dir, exe_name],
		"rm -f '%s'" % archive_path,
		"nohup '%s/%s' >/dev/null 2>&1 &" % [install_dir, exe_name],
	])
	return "\n".join(lines) + "\n"
