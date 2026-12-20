-- Photo Cleaner
-- Strips hidden metadata from photos and videos.
-- Originals are never touched. Cleaned copies go to ~/Documents/Zecer Tools.

on run
	try
		set theChoice to button returned of (display dialog "Choose photos, videos or folders to clean. Originals are left untouched; copies go to Documents/Zecer Tools." with title "Photo Cleaner" buttons {"Cancel", "Folders", "Files"} default button "Files")
		if theChoice is "Files" then
			set theItems to (choose file with prompt "Choose photos or videos to clean:" with multiple selections allowed)
		else
			set theItems to (choose folder with prompt "Choose folders to clean:" with multiple selections allowed)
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
	
	set listFile to do shell script "mktemp /tmp/photo-cleaner-XXXX"
	do shell script "printf '%s' " & quoted form of pathList & " > " & quoted form of listFile
	
	try
		set theResult to do shell script "/bin/bash " & quoted form of (my helperPath()) & " " & quoted form of listFile
		do shell script "rm -f " & quoted form of listFile
	on error errMsg
		try
			do shell script "rm -f " & quoted form of listFile
		end try
		display dialog "Cleaning failed:" & return & return & (text -400 thru -1 of ("                                                                                                                                                                                                                                                                                                                                                                                                                " & errMsg)) with title "Photo Cleaner" buttons {"OK"} default button "OK" with icon caution
		return
	end try
	
	set cleaned to 0
	set errorLines to {}
	set inErrors to false
	repeat with rawLine in paragraphs of theResult
		set aLine to rawLine as text
		if aLine starts with "CLEANED=" then
			try
				set cleaned to (text 9 thru -1 of aLine) as integer
			end try
		else if aLine starts with "ERRORS=" then
			set inErrors to true
		else if inErrors and aLine is not "" then
			set end of errorLines to aLine
		end if
	end repeat
	
	if cleaned is 1 then
		set msg to "1 file cleaned"
	else
		set msg to (cleaned as text) & " files cleaned"
	end if
	
	if cleaned is 0 and (count of errorLines) is 0 then
		display notification "No supported files found" with title "Photo Cleaner" sound name "Glass"
	else
		display notification msg with title "Photo Cleaner" sound name "Glass"
		if cleaned is greater than 0 then
			do shell script "open \"$HOME/Documents/Zecer Tools\""
		end if
	end if
	
	if (count of errorLines) is greater than 0 then
		set errText to ""
		repeat with e in errorLines
			set errText to errText & e & return
		end repeat
		display dialog "Some files could not be cleaned:" & return & return & errText with title "Photo Cleaner" buttons {"OK"} default button "OK" with icon caution
	end if
end processItems

on helperPath()
	return (POSIX path of (path to resource "photo-cleaner.sh"))
end helperPath


