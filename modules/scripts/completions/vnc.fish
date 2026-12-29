complete -c vnc -f
complete -c vnc -f -a stop -d "Stop background VNC"
complete -c vnc -s h -l help -d "Show help"
complete -c vnc -s d -l detach -d "Keep running in the background (for SSH)"
complete -c vnc -l display -r -a "virtual primary" -d "Display to capture"
complete -c vnc -l resolution -r -a "1280x720@30 1920x1080@60" -d "Virtual display resolution"
complete -c vnc -l position -r -a "auto-center-up auto-center-down auto-left auto-right" -d "Virtual display position"
complete -c vnc -l scale -r -a "1 1.25 1.5 2" -d "Virtual display scale"
complete -c vnc -l address -r -a "tailscale localhost" -d "Bind address"
