# Razor-Blade-2024-Linux-Sound-Fix
Fixes issues with sound for those running linux on their Razor

#  What the installer does:                                                                                                                             
  - Root-check + apt/dnf/pacman detection for alsa-tools (provides hda-verb).                                                                          
  - Copies scripts to /usr/local/share/razer-blade-audio-fix/ (so it's system-wide, no /home/<user> baked in — works for anyone who clones the repo).  
  - Writes the systemd unit with the install path substituted in.                                                                                      
  - Installs the udev rule, reloads systemd + udev, enables the service, and runs it once so users get sound without rebooting.                        
  - Supports sudo bash install.sh --uninstall.                                                                                                         
                                                                                                                                                       
# To install:                                                                                                      
  `git clone https://github.com/malstor/Razor-Blade-2024-Linux-Sound-Fix.git`                                                                                                                                    
  `cd razer-blade-audio-fix`                                                                                                                           
  `sudo bash install.sh`                                                                                                                                 
                                                                                                                                                     
  The verbs in hda-verbs.txt were captured on my specific codec (Realtek ALC on a Razer Blade 15
  RZ09-0485). They'll likely work on the same model/codec, but applying random HDA verbs to a different codec is risky — at minimum it won't help, at  
  worst it can mute things or push unsafe register values. Tested on RZ09-0485 only, verify your codec vars with `cat /proc/asound/card*/codec#0 | grep -i codec` first!

# Use at your own risk, read the code first, or ask AI for help tailoring this to your device and validating. 
