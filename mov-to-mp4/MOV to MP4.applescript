-- MOV to MP4
-- Converts iPhone .MOV videos to H.264 + AAC .MP4.
-- Originals are never touched. Converted MP4s go to ~/Documents/Zecer Tools, with location and device metadata removed.

on run
	try
		set theChoice to button returned of (display dialog "Choose MOV videos or folders to convert to MP4. Originals are left untouched; MP4 copies go to Documents/Zecer Tools." with title "MOV to MP4" buttons {"Cancel", "Folders", "Files"} default button "Files")
		if theChoice is "Files" then
			set theItems to (choose file with prompt "Choose MOV videos to convert:" with multiple selections allowed)
		else
			set theItems to (choose folder with prompt "Choose folders with MOV videos:" with multiple selections allowed)
		end if
	on error number -128
		return
	end try
	processItems(theItems)
end run

on open droppedItems
	processItems(droppedItems)
end open

on processItems(theItems)
	set itemList to {}
	if class of theItems is list then
		set itemList to theItems
	else
		set itemList to {theItems}
	end if
	
	set pathList to ""
	repeat with anItem in itemList
		set pathList to pathList & POSIX path of anItem & linefeed
	end repeat
	
	set listFile to do shell script "mktemp /tmp/mov-to-mp4-XXXX"
	do shell script "printf '%s' " & quoted form of pathList & " > " & quoted form of listFile
	
	display notification "Converting to MP4…" with title "MOV to MP4"
	
	try
		with timeout of 86400 seconds
			set theResult to do shell script "/bin/bash " & quoted form of (my helperPath()) & " " & quoted form of listFile
		end timeout
		do shell script "rm -f " & quoted form of listFile
	on error errMsg
		try
			do shell script "rm -f " & quoted form of listFile
		end try
		display dialog "Conversion failed:" & return & return & (text -400 thru -1 of ("                                                                                                                                                                                                                                                                                                                                                                                                                " & errMsg)) with title "MOV to MP4" buttons {"OK"} default button "OK" with icon caution
		return
	end try
	
	set converted to 0
	set firstOutput to ""
	set errorLines to {}
	set inErrors to false
	repeat with rawLine in paragraphs of theResult
		set aLine to rawLine as text
		if aLine starts with "CONVERTED=" then
			try
				set converted to (text 11 thru -1 of aLine) as integer
			end try
		else if aLine starts with "OUTPUT=" then
			if firstOutput is "" then set firstOutput to text 8 thru -1 of aLine
		else if aLine starts with "ERRORS=" then
			set inErrors to true
		else if inErrors and aLine is not "" then
			set end of errorLines to aLine
		end if
	end repeat
	
	if converted is 1 then
		set msg to "1 video converted to MP4"
	else
		set msg to (converted as text) & " videos converted to MP4"
	end if
	
	if converted is 0 and (count of errorLines) is 0 then
		display notification "No MOV videos found" with title "MOV to MP4" sound name "Glass"
	else if converted is 0 then
		display notification "No videos converted" with title "MOV to MP4" sound name "Glass"
	else
		display notification msg with title "MOV to MP4" sound name "Glass"
		do shell script "open \"$HOME/Documents/Zecer Tools\""
	end if
	
	if (count of errorLines) is greater than 0 then
		set errText to ""
		repeat with e in errorLines
			set errText to errText & e & return
		end repeat
		display dialog "Some videos could not be converted:" & return & return & errText with title "MOV to MP4" buttons {"OK"} default button "OK" with icon caution
	end if
end processItems

on helperPath()
	return (POSIX path of (path to resource "mov-to-mp4.sh"))
end helperPath



