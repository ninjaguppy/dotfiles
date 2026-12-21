-- Open files in Neovim, each in a new window of the default terminal (the
-- app macOS uses for .command scripts). The work is in the nvim-term script
-- that install.sh copies into this app's Resources.
on open theFiles
	set args to ""
	repeat with f in theFiles
		set args to args & " " & quoted form of (POSIX path of f)
	end repeat
	do shell script quoted form of runner() & args
end open

on run
	do shell script quoted form of runner()
end run

on runner()
	return (POSIX path of (path to me)) & "Contents/Resources/nvim-term"
end runner
