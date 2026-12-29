COC Studio v4.8 (Multiplayer Fix)

COC Studio v4.8 is an automation and scripting suite built with AutoHotkey (AHK) featuring integrated OCR (Optical Character Recognition) and customizable profile management. This release includes the Multiplayer Fix, improving stability and detection during multiplayer matchmaking and attack sequences.

📁 Repository Structure

COC_Studio_v4_8_Multiplayer_Fix/
└── COC_Studio_v4_8/
    ├── COC_Studio_v4_8.ahk      # Main automation script
    ├── OCR.ahk                  # Integrated Optical Character Recognition library
    ├── profiles/
    │   └── Default.ini          # Default configuration profile
    ├── preview_attack.png       # Visual preview / reference screenshot for attack phase
    ├── COC_Studio.log           # Runtime execution log file
    └── README_PANDUAN.txt       # Local guide (Bahasa Indonesia)


✨ Key Features

Multiplayer Fix: Improved navigation and screen detection reliability for multiplayer attack flows.

Integrated OCR Engine (OCR.ahk): Reads on-screen text/numbers directly without relying solely on static pixel matching.

Profile Management: Save and load custom settings via .ini configuration files inside the profiles/ directory.

Activity Logging: Tracks bot states, actions, and troubleshooting events inside COC_Studio.log.

Attack Preview Reference: Includes preview_attack.png for verifying screen alignment and detection regions.

🛠️ Prerequisites

OS: Windows 10 / 11

Runtime: AutoHotkey installed on your system

Display: Recommended to run the target window at a consistent resolution and 100% display scaling for accurate OCR and coordinate detection.

🚀 Installation & Usage

Clone or Download this repository:

git clone https://github.com/<your-username>/<your-repo-name>.git


(Or extract COC_Studio_v4_8_Multiplayer_Fix.zip directly to a local folder.)

Navigate into the script directory:

COC_Studio_v4_8_Multiplayer_Fix/COC_Studio_v4_8/


Review Configuration (Optional):

Open profiles/Default.ini with any text editor to adjust thresholds, delays, or preferences.

Read README_PANDUAN.txt for specific Indonesian setup instructions included with the package.

Run the Script:

Double-click COC_Studio_v4_8.ahk (ensure OCR.ahk stays in the same directory).

Monitor execution details in COC_Studio.log if debugging is needed.

📝 Troubleshooting & Notes

OCR Not Detecting Properly: Make sure Windows display scaling is set to 100% and the game/emulator window is not obscured or minimized.

Logs & Privacy: Before pushing your own changes to a public GitHub repository, consider adding *.log to a .gitignore file if COC_Studio.log contains local session details or paths.

Attack Preview: preview_attack.png (~5 MB) is included as a visual reference; you can keep it in the repo or move it to a docs/ folder if you want a cleaner root directory.

⚠️ Disclaimer

This project is intended for educational and personal automation research purposes only. Use automation tools responsibly and in accordance with the terms of service of any game or platform you interact with.

📄 License

Distributed under the MIT License (or update this section with your preferred license).
