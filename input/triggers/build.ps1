# Rebuilds triggers.exe with the compiler that comes with Windows.
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /optimize /target:winexe "/out:$PSScriptRoot\triggers.exe" "$PSScriptRoot\triggers.cs"
