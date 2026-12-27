@echo off
rem n2wifi -- open the n2wifi interactive menu on the phone over SSH.
rem   n2wifi             -> interactive Wi-Fi menu (Up/Down, Enter, Esc, L = zh/en)
rem   n2wifi status ...  -> run any n2wifi subcommand remotely
rem Edit HOST / PORT / KEY below to match your device.
setlocal
set "KEY=%USERPROFILE%\.ssh\id_ed25519"
set "HOST=root@192.168.1.100"
set "PORT=8022"
ssh -tt -i "%KEY%" -p %PORT% -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -o LogLevel=ERROR %HOST% n2wifi %*
exit /b %ERRORLEVEL%
