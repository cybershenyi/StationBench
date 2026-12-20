on run argv
 set codeText to read (POSIX file (item 1 of argv)) as «class utf8»
 with timeout of 600 seconds
  tell application id "com.adobe.Photoshop" to do javascript codeText
 end timeout
end run
