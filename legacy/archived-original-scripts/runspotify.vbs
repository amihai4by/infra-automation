Set WshShell = WScript.CreateObject("WScript.Shell")
Comandline = "C:\Users\oneman\AppData\Roaming\Spotify\Spotify.exe"
WScript.sleep 500
CreateObject("WScript.Shell").Run("spotify:user:yaya:playlist:59DZsMJaq6KybpUEgvtvWG")
WScript.sleep 3000
WshShell.SendKeys " "
