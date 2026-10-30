on openAtPath(directoryPath)
    set directoryArgument to quoted form of directoryPath
    with timeout of 10 seconds
        tell application id "com.apple.Terminal"
            do script ("cd -- " & directoryArgument)
            activate
        end tell
    end timeout
    return "submitted"
end openAtPath
