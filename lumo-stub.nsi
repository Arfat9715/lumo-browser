; ============================================================================
; Lumo Browser — ছোট stub installer (NSIS)
; Company: Arafat Labs
;
; কাজ: এই ছোট EXE (3-4 MB) চালালে আসল full installer package
; (lumo.nsi দিয়ে তৈরি Lumo-Browser-Setup-<version>.exe) GitHub Release
; থেকে download হয়, SHA-256 hash মিলিয়ে দেখা হয়, তারপর install চালু হয়।
; Browser-এর আসল ফাইল এই stub-এর ভেতরে নেই — তাই stub এত ছোট।
;
; সৎ অবস্থা (2026-12-31): আসল browser package এখনো তৈরি হয়নি, GitHub
; repo-ও ঠিক হয়নি। তাই default মানগুলো placeholder — placeholder দিয়ে
; compile করা EXE চালালে installer UI (welcome + showcase) দেখা যাবে,
; কিন্তু Install চাপলে download শুরু না হয়ে পরিষ্কার বার্তা দেখাবে
; ("এখনো তৈরি নয়", exit code 2)। আসল package GitHub Release-এ উঠলে
; নিচের config বসিয়ে আবার compile করলেই চলবে। কিছুই upload হয়নি।
;
; আকার 3-4 MB কেন (আরাফাতের চাওয়া, ফাঁকা padding নয়): ভেতরে installer
; UI-এর আসল সম্পদ আছে (assets/, make-showcase-assets.py দিয়ে তৈরি) —
; hi-res welcome/header ছবি, 5টা showcase slide (design preview + credit),
; Noto Sans + Noto Sans Bengali font (installer UI + বাংলা), new-tab
; background ছবি আর logo pack (install সফল হলে বসে যায়)।
;
; Compile (আসল release-এর সময়):
;   makensis /DVERSION=0.1.0 /DVERSION4=0.1.0.0 ^
;     /DGITHUB_OWNER=<owner> /DGITHUB_REPO=<repo> ^
;     /DEXPECTED_SHA256=<full installer-এর SHA-256, 64 hex অক্ষর> ^
;     lumo-stub.nsi
;   প্রয়োজনে /DRELEASE_TAG=v0.1.0 /DPACKAGE_FILE=... /DDOWNLOAD_URL=...
;   /DPACKAGE_SIZE_TEXT="about 120 MB" দিয়ে বদলানো যায়।
;
; সিদ্ধান্ত — pinned version, "সবসময় latest" নয়:
;   Stub নির্দিষ্ট একটা version-ই নামাবে, আর সেই ফাইলের SHA-256 hash
;   stub-এর ভেতরেই বসানো থাকবে। কারণ: hash যাচাই করতে হলে আগে থেকে
;   সঠিক hash জানতে হয়; "latest" নামালে কোন ফাইল আসবে তা আগে জানা
;   যায় না, ফলে যাচাই অর্থহীন হয়ে যায়। নতুন browser version এলে
;   নতুন stub compile করতে হবে (ছোট কাজ, automate করা যায়)।
;   ভবিষ্যতে code-signing certificate এলে signed manifest দিয়ে
;   "latest" করা যেতে পারে — তখন manifest-এর signature যাচাই হবে।
;
; সীমা (সৎভাবে):
;   - Download-এ progress bar + status দেখায় (NSIS-এর built-in NSISdl
;     plugin), Cancel কাজ করে। Pause/resume নেই — NSISdl তা পারে না।
;     ব্যর্থ হলে Retry আছে, কিন্তু download শুরু থেকে আবার হবে।
;     ধীর internet-এ resume দরকার হলে পরে NScurl plugin ভাবা যাবে
;     (বাইরের plugin, বিশ্বাস/hash যাচাই করে তবেই)।
;   - শুধু 64-bit Windows (full installer-ও 64-bit প্রথম; plan দেখো)।
;   - Code-signing certificate নেই বলে SmartScreen warning আসতে পারে
;     (installer/README.md-তে সৎ ব্যাখ্যা)। Hash যাচাই download করা
;     ফাইলটা ঠিক ফাইল কিনা তা নিশ্চিত করে, publisher কে তা নয়।
;   - Offline full installer আলাদা করে সবসময় দেওয়া থাকবে — internet
;     ছাড়া install বা একই ফাইল অনেক PC-তে ব্যবহারের জন্য।
;
; Exit code: 0 = সফল, 1 = user cancel / download বা install ব্যর্থ,
;            2 = placeholder config (এখনো release-এর জন্য তৈরি নয়),
;            3 = 32-bit Windows (সমর্থিত নয়)
; ============================================================================

Unicode True
RequestExecutionLevel user
SetCompressor /SOLID lzma

; --- Config (compile-এর সময় /D দিয়ে বদলানো যায়) ---------------------------
!ifndef VERSION
  !define VERSION "0.0.0-placeholder"
!endif
!ifndef VERSION4
  !define VERSION4 "0.0.0.0"
!endif
; GitHub repo এখনো ঠিক হয়নি — placeholder ইচ্ছে করেই এমন রাখা,
; যাতে ভুল করে placeholder EXE release হয়ে না যায় (নিচে guard আছে)।
!ifndef GITHUB_OWNER
  !define GITHUB_OWNER "OWNER-PLACEHOLDER"
!endif
!ifndef GITHUB_REPO
  !define GITHUB_REPO "REPO-PLACEHOLDER"
!endif
!ifndef RELEASE_TAG
  !define RELEASE_TAG "v${VERSION}"
!endif
!ifndef PACKAGE_FILE
  !define PACKAGE_FILE "Lumo-Browser-Setup-${VERSION}.exe"
!endif
; Full installer ফাইলের আসল SHA-256। Release-এর সময় হিসাব করে বসাতে হবে:
;   PowerShell: Get-FileHash .\Lumo-Browser-Setup-<version>.exe -Algorithm SHA256
!ifndef EXPECTED_SHA256
  !define EXPECTED_SHA256 "0000000000000000000000000000000000000000000000000000000000000000"
!endif
; Download ঠিকানা: GitHub Release-এর সরাসরি ফাইল link।
; GitHub এই link থেকে আসল ফাইলে redirect করে; NSISdl (WinINet) তা অনুসরণ করে।
!ifndef DOWNLOAD_URL
  !define DOWNLOAD_URL "https://github.com/${GITHUB_OWNER}/${GITHUB_REPO}/releases/download/${RELEASE_TAG}/${PACKAGE_FILE}"
!endif
; Welcome পেজে দেখানো আকার — আসল ফাইলের আকার দেখে release-এ বদলাতে হবে।
!ifndef PACKAGE_SIZE_TEXT
  !define PACKAGE_SIZE_TEXT "about 100 MB"
!endif

!define APP_NAME "Lumo Browser"
!define COMPANY "Arafat Labs"
; Full installer (lumo.nsi) যেখানে বসায় — finish পেজে চালু করার জন্য।
; lumo.nsi-র InstallDir বদলালে এটাও বদলাতে হবে।
!define INSTALLED_EXE "$LOCALAPPDATA\Programs\${APP_NAME}\lumo.exe"

Name "${APP_NAME} Setup"
OutFile "${__FILEDIR__}\Lumo-Browser-Setup-Stub-${VERSION}.exe"
InstallDir "$TEMP\LumoStub" ; stub নিজে কিছু install করে না; NSIS-এর জন্য dummy
BrandingText "${APP_NAME} by ${COMPANY}"

VIProductVersion "${VERSION4}"
VIAddVersionKey "FileDescription" "${APP_NAME} Setup (online installer)"
VIAddVersionKey "ProductName" "${APP_NAME}"
VIAddVersionKey "CompanyName" "${COMPANY}"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "Copyright ${COMPANY}. Chromium portions BSD-3-Clause."

!include "MUI2.nsh"
!include "LogicLib.nsh"
!include "x64.nsh"
!include "nsDialogs.nsh"
!include "WinMessages.nsh"

!define MUI_ICON "${__FILEDIR__}\lumo.ico"
!define MUI_ABORTWARNING
; Hi-res (2x) installer artwork — assets/make-showcase-assets.py
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "${__FILEDIR__}\assets\header.bmp"
!define MUI_WELCOMEFINISHPAGE_BITMAP "${__FILEDIR__}\assets\welcome.bmp"

!define MUI_WELCOMEPAGE_TITLE "Install ${APP_NAME}"
!define MUI_WELCOMEPAGE_TEXT "This small setup program will download ${APP_NAME} ${VERSION} (${PACKAGE_SIZE_TEXT}) from the official GitHub release page and install it for your user account. No administrator password is needed.$\r$\n$\r$\nThe downloaded file is checked with a SHA-256 fingerprint before installing. If the check fails, nothing is installed.$\r$\n$\r$\nYou need an internet connection. If you have no internet, use the offline full installer instead.$\r$\n$\r$\nClick Install to begin."
!insertmacro MUI_PAGE_WELCOME
Page custom ShowcasePageCreate
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "${APP_NAME} is ready"
!define MUI_FINISHPAGE_TEXT "${APP_NAME} ${VERSION} has been installed.$\r$\n$\r$\nThank you for trying ${APP_NAME} by ${COMPANY}."
!define MUI_FINISHPAGE_RUN "${INSTALLED_EXE}"
!define MUI_FINISHPAGE_RUN_FUNCTION "LaunchLumo"
!define MUI_FINISHPAGE_RUN_TEXT "Start ${APP_NAME}"
!define MUI_FINISHPAGE_ABORTHEADER_TEXT "Installation did not finish"
!define MUI_FINISHPAGE_ABORTSUBTEXT "${APP_NAME} was not installed. You can run this setup again, or use the offline full installer."
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_LANGUAGE "English"

Var PkgPath
Var DownloadUrl
Var ExpectedHash
Var DlResult
Var Attempt
Var InstallExit
Var HashOK
Var HashDetail
Var CertExit
Var CertOutput
Var Run
Var RunLen
Var OutLen
Var Idx
Var J
Var Char
Var HexChar
Var HexPos
Var UpperChar
Var IsPlaceholder
Var Slide
Var ShowBmp
Var ShowImg
Var Caption
Var HeadingFont
Var BengaliFont

; --- শুরুর যাচাই -------------------------------------------------------------
Function .onInit
  ; Installer UI সম্পদ বের করে font চালু করা (showcase পেজের জন্য)।
  InitPluginsDir
  SetOutPath $PLUGINSDIR
  File "${__FILEDIR__}\assets\showcase-1.bmp"
  File "${__FILEDIR__}\assets\showcase-2.bmp"
  File "${__FILEDIR__}\assets\showcase-3.bmp"
  File "${__FILEDIR__}\assets\showcase-4.bmp"
  File "${__FILEDIR__}\assets\showcase-5.bmp"
  File "${__FILEDIR__}\assets\NotoSans-Regular.ttf"
  File "${__FILEDIR__}\assets\NotoSans-Bold.ttf"
  File "${__FILEDIR__}\assets\NotoSansBengali-Regular.ttf"
  File "${__FILEDIR__}\assets\NotoSansBengali-Bold.ttf"
  File "${__FILEDIR__}\assets\FONTS-LICENSE.txt"
  System::Call 'GDI32::AddFontResource(t "$PLUGINSDIR\NotoSans-Regular.ttf")'
  System::Call 'GDI32::AddFontResource(t "$PLUGINSDIR\NotoSans-Bold.ttf")'
  System::Call 'GDI32::AddFontResource(t "$PLUGINSDIR\NotoSansBengali-Regular.ttf")'
  System::Call 'GDI32::AddFontResource(t "$PLUGINSDIR\NotoSansBengali-Bold.ttf")'
  StrCpy $IsPlaceholder "0"
  StrCpy $ShowImg ""
  StrCpy $PkgPath "$TEMP\${PACKAGE_FILE}"
  StrCpy $DownloadUrl "${DOWNLOAD_URL}"
  StrCpy $ExpectedHash "${EXPECTED_SHA256}"

  ; Placeholder guard: আসল repo/hash না বসিয়ে compile করা EXE যেন
  ; চুপচাপ ব্যর্থ download না করে পরিষ্কার কথা বলে।
  StrLen $0 $ExpectedHash
  ${If} "${GITHUB_OWNER}" == "OWNER-PLACEHOLDER"
  ${OrIf} "${GITHUB_REPO}" == "REPO-PLACEHOLDER"
  ${OrIf} $ExpectedHash == "0000000000000000000000000000000000000000000000000000000000000000"
  ${OrIf} $0 != 64
    ; Placeholder: UI দেখা যাবে, কিন্তু Install ধাপে পরিষ্কার বার্তা দিয়ে
    ; থামবে (Section দেখো) — ভুল করে release হয়ে যাওয়া আটকাতে।
    StrCpy $IsPlaceholder "1"
  ${EndIf}

  ${IfNot} ${RunningX64}
    IfSilent arch_silent
    MessageBox MB_OK|MB_ICONEXCLAMATION "${APP_NAME} needs 64-bit Windows.$\r$\n$\r$\nThis computer appears to be running 32-bit Windows, so ${APP_NAME} cannot be installed here."
    arch_silent:
    SetErrorLevel 3
    Abort
  ${EndIf}
FunctionEnd

; --- SHA-256 যাচাই (Windows-এর built-in certutil দিয়ে) ----------------------
; certutil-এর output থেকে 64 অক্ষরের hex hash খুঁজে বের করে মেলানো হয়।
; ফাইলের মাঝে space থাকলেও (পুরনো Windows) চলবে। Hash না মিললে
; $HashOK = "0" থাকবে এবং install হবে না।
Function VerifyPackageHash
  StrCpy $HashOK "0"
  StrCpy $HashDetail ""
  nsExec::ExecToStack 'certutil -hashfile "$PkgPath" SHA256'
  Pop $CertExit
  Pop $CertOutput
  ${If} $CertExit != "0"
    StrCpy $HashDetail "certutil exit code: $CertExit"
    Return
  ${EndIf}

  StrCpy $Run ""
  StrLen $OutLen $CertOutput
  StrCpy $Idx 0
  verify_loop:
    ${If} $Idx >= $OutLen
      Goto verify_done
    ${EndIf}
    StrCpy $Char $CertOutput 1 $Idx
    IntOp $Idx $Idx + 1
    ; Space উপেক্ষা (byte-এর মাঝে space থাকা hash জোড়া লাগবে)
    ${If} $Char == " "
      Goto verify_loop
    ${EndIf}
    ; অক্ষরটা hex কিনা খোঁজা (StrCmp case-insensitive, তাই a/A দুটোই মিলবে)
    StrCpy $HexPos -1
    StrCpy $J 0
    hex_loop:
      ${If} $J >= 16
        Goto hex_done
      ${EndIf}
      StrCpy $HexChar "0123456789abcdef" 1 $J
      ${If} $Char == $HexChar
        StrCpy $HexPos $J
        Goto hex_done
      ${EndIf}
      IntOp $J $J + 1
      Goto hex_loop
    hex_done:
    ${If} $HexPos == -1
      StrCpy $Run ""
      Goto verify_loop
    ${EndIf}
    StrCpy $UpperChar "0123456789ABCDEF" 1 $HexPos
    StrCpy $Run "$Run$UpperChar"
    StrLen $RunLen $Run
    ${If} $RunLen > 64
      StrCpy $Run $Run "" 1
      StrLen $RunLen $Run
    ${EndIf}
    ${If} $RunLen == 64
      ${If} $Run == $ExpectedHash
        StrCpy $HashOK "1"
        Goto verify_done
      ${EndIf}
    ${EndIf}
    Goto verify_loop
  verify_done:
FunctionEnd

; --- Showcase পেজ: design preview slide + credit ---------------------------
Function ShowSlide
  ${If} $ShowImg != ""
    ${NSD_FreeImage} $ShowImg
    StrCpy $ShowImg ""
  ${EndIf}
  StrCpy $4 "showcase-$Slide.bmp"
  ${If} $Slide == 1
    StrCpy $5 "1 / 5  ·  AI agent sidebar (design preview)"
  ${ElseIf} $Slide == 2
    StrCpy $5 "2 / 5  ·  New tab with Lumo Search (design preview)"
  ${ElseIf} $Slide == 3
    StrCpy $5 "3 / 5  ·  AI model picker and settings (design preview)"
  ${ElseIf} $Slide == 4
    StrCpy $5 "4 / 5  ·  Ad blocker shield (design preview)"
  ${Else}
    StrCpy $5 "5 / 5  ·  Lumo Browser by Arafat Labs"
  ${EndIf}
  ${NSD_SetImage} $ShowBmp "$PLUGINSDIR\$4" $ShowImg
  ${NSD_SetText} $Caption $5
FunctionEnd

Function ShowNext
  IntOp $Slide $Slide + 1
  ${If} $Slide > 5
    StrCpy $Slide 1
  ${EndIf}
  Call ShowSlide
FunctionEnd

Function ShowPrev
  IntOp $Slide $Slide - 1
  ${If} $Slide < 1
    StrCpy $Slide 5
  ${EndIf}
  Call ShowSlide
FunctionEnd

Function ShowcasePageCreate
  !insertmacro MUI_HEADER_TEXT "Meet ${APP_NAME}" "A quick look at Lumo before installing."
  nsDialogs::Create 1018
  Pop $0
  ${If} $0 == error
    Abort
  ${EndIf}
  CreateFont $HeadingFont "Noto Sans" 13 700
  CreateFont $BengaliFont "Noto Sans Bengali" 10 400
  ${NSD_CreateLabel} 0 0 100% 13u "${APP_NAME} by ${COMPANY}"
  Pop $1
  SendMessage $1 ${WM_SETFONT} $HeadingFont 1
  ${NSD_CreateLabel} 0 13u 100% 11u "বাংলা ঠিকমতো দেখাবে — Bengali font ভেতরেই আছে।"
  Pop $1
  SendMessage $1 ${WM_SETFONT} $BengaliFont 1
  ${NSD_CreateBitmap} 45u 26u 210u 118u ""
  Pop $ShowBmp
  ${NSD_CreateLabel} 0 147u 68% 12u ""
  Pop $Caption
  ${NSD_CreateButton} 70% 145u 14% 14u "< Back"
  Pop $2
  ${NSD_OnClick} $2 ShowPrev
  ${NSD_CreateButton} 85% 145u 15% 14u "Next >"
  Pop $3
  ${NSD_OnClick} $3 ShowNext
  StrCpy $Slide 1
  Call ShowSlide
  nsDialogs::Show
FunctionEnd

Function LaunchLumo
  IfFileExists "${INSTALLED_EXE}" 0 launch_missing
    Exec '"${INSTALLED_EXE}"'
    Return
  launch_missing:
    MessageBox MB_OK|MB_ICONEXCLAMATION "${APP_NAME} could not be found after install.$\r$\n$\r$\nPlease run the setup again, or use the offline full installer."
FunctionEnd

; --- Download + যাচাই + install ----------------------------------------------
Section "Download and install" SecMain
  SetDetailsPrint both
  ${If} $IsPlaceholder == "1"
    IfSilent placeholder_silent
    MessageBox MB_OK|MB_ICONINFORMATION "${APP_NAME} is not ready to download yet.$\r$\n$\r$\nThis is a test setup file. The real browser package has not been published yet, so there is nothing to download or install.$\r$\n$\r$\nPlease wait for the official release from ${COMPANY}."
    placeholder_silent:
    SetErrorLevel 2
    Abort "${APP_NAME} is not ready to download yet."
  ${EndIf}
  StrCpy $Attempt 0

  download_retry:
    IntOp $Attempt $Attempt + 1
    Delete "$PkgPath"
    DetailPrint "Downloading ${APP_NAME} ${VERSION} (${PACKAGE_SIZE_TEXT})..."
    DetailPrint "From: $DownloadUrl"
    ${If} $Attempt > 1
      DetailPrint "Attempt $Attempt"
    ${EndIf}
    ; NSISdl progress bar ও status দেখায়; Cancel চাপলে "cancel" ফেরত আসে।
    NSISdl::download /TIMEOUT=30000 "$DownloadUrl" "$PkgPath"
    Pop $DlResult

    ${If} $DlResult == "cancel"
      Delete "$PkgPath"
      DetailPrint "Download cancelled."
      SetErrorLevel 1
      Abort "Download cancelled. ${APP_NAME} was not installed."
    ${EndIf}
    ${If} $DlResult != "success"
      DetailPrint "Download failed: $DlResult"
      Delete "$PkgPath"
      IfSilent download_failed_silent
      MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "The download did not finish.$\r$\n$\r$\nPlease check your internet connection and try again.$\r$\n$\r$\nDetails: $DlResult" IDRETRY download_retry
      download_failed_silent:
      SetErrorLevel 1
      Abort "Download failed. ${APP_NAME} was not installed."
    ${EndIf}

    DetailPrint "Download finished. Checking the file (SHA-256)..."
    Call VerifyPackageHash
    ${If} $HashOK != "1"
      DetailPrint "SHA-256 check failed. $HashDetail"
      Delete "$PkgPath"
      IfSilent hash_failed_silent
      MessageBox MB_RETRYCANCEL|MB_ICONSTOP "The downloaded file did not pass the safety check, so it will not be installed.$\r$\n$\r$\nThis can happen if the download was damaged. Please try downloading again. If it keeps failing, do not install this file — get the offline full installer from the official release page instead." IDRETRY download_retry
      hash_failed_silent:
      SetErrorLevel 1
      Abort "Safety check failed. ${APP_NAME} was not installed."
    ${EndIf}
    DetailPrint "Safety check passed."

  install_retry:
    DetailPrint "Installing ${APP_NAME}..."
    ; Full installer চুপচাপ (/S) চলবে; default-browser প্রস্তাব প্রথমবার
    ; Lumo খুললে popup-এ আসবে (patches/default-browser/ দেখো)।
    ExecWait '"$PkgPath" /S' $InstallExit
    ${If} $InstallExit != 0
      DetailPrint "Install failed with code $InstallExit."
      IfSilent install_failed_silent
      MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "The install did not finish (code $InstallExit).$\r$\n$\r$\nYou can try installing again. The downloaded file is kept here:$\r$\n$PkgPath" IDRETRY install_retry
      install_failed_silent:
      SetErrorLevel 1
      Abort "Install failed. ${APP_NAME} was not installed."
    ${EndIf}

    ; সফল হলে download করা package মুছে ফেলা হয় (জায়গা বাঁচাতে)।
    ; আবার ব্যবহারের জন্য offline full installer আলাদা করে নামানো যাবে।
    Delete "$PkgPath"

    ; ভেতরে থাকা আসল সম্পদ বসানো: new-tab background, logo pack, font।
    DetailPrint "Adding Lumo backgrounds, logo and fonts..."
    SetOutPath "$LOCALAPPDATA\${APP_NAME}\backgrounds"
    File "${__FILEDIR__}\assets\backgrounds\lumo-background-1.jpg"
    File "${__FILEDIR__}\assets\backgrounds\lumo-background-2.jpg"
    File "${__FILEDIR__}\assets\backgrounds\lumo-background-3.jpg"
    File "${__FILEDIR__}\assets\backgrounds\lumo-background-4.jpg"
    SetOutPath "$LOCALAPPDATA\${APP_NAME}\logo"
    File "${__FILEDIR__}\assets\logo\*.png"
    CreateDirectory "$LOCALAPPDATA\Microsoft\Windows\Fonts"
    CopyFiles /SILENT "$PLUGINSDIR\NotoSans-Regular.ttf" "$LOCALAPPDATA\Microsoft\Windows\Fonts\"
    CopyFiles /SILENT "$PLUGINSDIR\NotoSans-Bold.ttf" "$LOCALAPPDATA\Microsoft\Windows\Fonts\"
    CopyFiles /SILENT "$PLUGINSDIR\NotoSansBengali-Regular.ttf" "$LOCALAPPDATA\Microsoft\Windows\Fonts\"
    CopyFiles /SILENT "$PLUGINSDIR\NotoSansBengali-Bold.ttf" "$LOCALAPPDATA\Microsoft\Windows\Fonts\"
    WriteRegStr HKCU "Software\Microsoft\Windows NT\CurrentVersion\Fonts" "Noto Sans (TrueType)" "NotoSans-Regular.ttf"
    WriteRegStr HKCU "Software\Microsoft\Windows NT\CurrentVersion\Fonts" "Noto Sans Bold (TrueType)" "NotoSans-Bold.ttf"
    WriteRegStr HKCU "Software\Microsoft\Windows NT\CurrentVersion\Fonts" "Noto Sans Bengali (TrueType)" "NotoSansBengali-Regular.ttf"
    WriteRegStr HKCU "Software\Microsoft\Windows NT\CurrentVersion\Fonts" "Noto Sans Bengali Bold (TrueType)" "NotoSansBengali-Bold.ttf"
    DetailPrint "${APP_NAME} ${VERSION} installed successfully."
SectionEnd
