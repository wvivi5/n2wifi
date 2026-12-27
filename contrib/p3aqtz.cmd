@echo off
rem p3aqtz -- open the p3aqtz interactive menu on the Note 2 (A) over SSH.
rem   p3aqtz             -> interactive Wi-Fi menu (Up/Down, Enter, Esc, L = zh/en)
rem   p3aqtz status ...  -> run any p3aqtz subcommand remotely
rem Tries LAN first, falls back to the frp tunnel.
setlocal
set "KEY=%USERPROFILE%\.ssh\id_ed25519"
set "HOST=root@192.168.1.100"
set "PORT=8022"
ssh -o BatchMode=yes -o ConnectTimeout=2 -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -i "%KEY%" -p 8022 root@192.168.1.100 true >NUL 2>&1
if errorlevel 1 (
    set "HOST=root@frp.example.com"
    set "PORT=11221"
)
ssh -tt -i "%KEY%" -p %PORT% -o StrictHostKeyChecking=no -o UserKnownHostsFile=NUL -o LogLevel=ERROR %HOST% p3aqtz %*
exit /b %ERRORLEVEL%
