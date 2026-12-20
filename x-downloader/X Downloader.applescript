set clip to ""
try
	set clip to (the clipboard as text)
end try
if clip does not contain "x.com/" and clip does not contain "twitter.com/" then set clip to ""
set theURL to text returned of (display dialog "Paste the X post link:" default answer clip with title "X Downloader" buttons {"Cancel", "Download"} default button "Download")
if theURL is "" then return
display notification "Downloading…" with title "X Downloader"
-- Homebrew lives in /opt/homebrew on Apple silicon and /usr/local on Intel Macs.
set brewBin to "/opt/homebrew/bin"
if (do shell script "test -x /opt/homebrew/bin/yt-dlp && echo yes || echo no") is "no" and (do shell script "test -x /usr/local/bin/yt-dlp && echo yes || echo no") is "yes" then set brewBin to "/usr/local/bin"
try
	set cmd to brewBin & "/yt-dlp --no-progress --ffmpeg-location " & brewBin & "/ffmpeg -f \"bv*+ba/b\" --merge-output-format mp4 -P ~/Downloads/X -o \"%(uploader_id)s-%(id)s-%(autonumber)s.%(ext)s\" " & quoted form of theURL
	do shell script cmd
	display notification "Saved to Downloads/X" with title "X Downloader" sound name "Glass"
	do shell script "open ~/Downloads/X"
on error errMsg
	display dialog "Download failed:" & return & return & (text -400 thru -1 of ("                                                                                                                                                                                                                                                                                                                                                                                                                " & errMsg)) with title "X Downloader" buttons {"OK"} default button "OK" with icon caution
end try
