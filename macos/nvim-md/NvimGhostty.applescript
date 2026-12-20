-- Open files in Neovim, each in a new Ghostty window.
-- Registered as the default app for Markdown (.md) files.
on open theFiles
	repeat with f in theFiles
		set p to POSIX path of f
		set d to do shell script "dirname " & quoted form of p
		-- Login zsh so Homebrew's nvim is on PATH (apps get a bare PATH).
		set cmd to "/bin/zsh -lc " & quoted form of ("exec nvim " & quoted form of p)
		tell application "Ghostty"
			set cfg to new surface configuration
			set command of cfg to cmd
			set initial working directory of cfg to d
			new window with configuration cfg
			activate
		end tell
	end repeat
end open

on run
	tell application "Ghostty"
		set cfg to new surface configuration
		set command of cfg to "/bin/zsh -lc 'exec nvim'"
		new window with configuration cfg
		activate
	end tell
end run
