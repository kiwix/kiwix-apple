# 3.21.0
- NEW:
    - Reading history of the visited pages, grouped by day, with search, filtering by book and clearing (#1919)
    - Reopen recently closed tabs with their back / forward list, CMD+SHIFT+T on macOS (#1919)

# 3.20.0
- NEW:
    - Add a camera usage description so Take Photo does not close the app on iOS (@jasontitus #1853)
    - Open a file picker for file inputs in ZIM content on macOS (@jasontitus #1857)
- FIX:
    - Fix premature return in DownloadService.restartHeartbeatIfNeeded (#1851) (@shubham-x06 #1852)
    - Set release file as read-only before upload to prevent overwrites (@rgaudin #1869)
    - Fix smallest currency unit calculations (@BPerlakiH #1871)
    - Fix UI tests on CI (@BPerlakiH #1841)
    - Add missing return in DownloadSessionDelegate moveItem catch (#1879) (@shubham-x06 #1880)
    - Fix downloading items vs catalog refresh (@BPerlakiH #1889)
    - Avoid auto-select donation amount after user selection (@BPerlakiH #1893)
    - Fix crash on open-ended range requests in ZIM content (@arjunfrog #1882)
- UPDATED:
    - Add icons to categories (@BPerlakiH #1890)
    - Update download space alert and warning, showing remaining space (@BPerlakiH #1864)
    - Remove the legacy bookmark URL scheme migration (@shubham-x06 #1875)
    - Do not hide language filter during searching (@BPerlakiH #1894)
    - Use system prefered languages on fresh install (@BPerlakiH #1895)
    - Localisation updates from https://translatewiki.net (@translatewiki #1850, #1865, #1872)

# 3.19.0
- NEW:
  - Categories and content discovery (@BPerlakiH #1834)
- FIX:
  - Auto restart downloads that were cancelled in force quit (@BPerlakiH #1844, #1846)
  - Fix iPad closing active tab (@BPerlakiH #1821)
  - Fix DB migration crash (@BPerlakiH #1827)
  - Increase time-out for download time on iPad tests (@BPerlakiH #1823)
  - Fix app killed downloads on relaunch (@BPerlakiH #1840)
  - Fix calculation for ongoing download size (@BPerlakiH #1845)
  - Fix donation view for iPhone Duo (@BPerlakiH #1812)
  - 1837 icon background color (@BPerlakiH #1842)
- UPDATED:
  - Switch to Xcode 27.1 (@BPerlakiH #1815)
  - Use python3 to run localizations.py in the setup steps (@nu11waredev #1831)
  - Use action cache as a build step (@BPerlakiH #1830)
  - Rename Opened to Library (@BPerlakiH #1829)
  - Remove New section (@BPerlakiH #1776)
  - Rename categories to explore (@BPerlakiH #1814)
  - Update Defaults package (@BPerlakiH #1816)
  - Update swift-systems dependency (@BPerlakiH #1809)
  - Localisation updates from https://translatewiki.net (@translatewiki #1817, #1832, #1836, #1839)

# 3.18.0
- NEW:
  - Use alternative browser URL when Apple Pay is not supported (@BPerlakiH #1764)
  - Search catalog by name OR description (@BPerlakiH #1772)
  - Smooth tab switch animation (@BPerlakiH #1783)
- FIX:
  - Fix 1 GB headroom in pre-download free-space check (@rps #1760)
  - Fix warnings (@BPerlakiH #1766)
  - Stop parsing snippets after search cancellation (@ivan-magda #1792)
  - Fix tab animation side-effect (@BPerlakiH #1790)
  - Fix iPad UI tests (@BPerlakiH #1786)
  - Fix: harden OPDS parser against malformed ids (crash fix) (@awaisdev5765 #1795)
  - Fix immerse reading by reset after navigation (@BPerlakiH #1804)
  - Calculate freespace according to in progress downloads (@BPerlakiH #1807)
- UPDATED:
  - Remove translation from Flavor tags (@BPerlakiH #1754)
  - Remove Hotspot selection explanation from branded apps (@BPerlakiH #1758)
  - Change DonationCell background color, and simplify it (@BPerlakiH #1759)
  - 1739 display tags in details view (@BPerlakiH #1761)
  - Donation cell alignment (@BPerlakiH #1769)
  - Deactivate donation cell (@BPerlakiH #1767)
  - Set User-Agent HTTP headers (@BPerlakiH #1781)
  - Enable UI tests (@BPerlakiH #1782)
  - Pick user locale currency by default (@BPerlakiH #1798)
  - Localisation updates from https://translatewiki.net (@translatewiki #1756, #1770, #1778, #1785, #1793, #1799, #1802)

# 3.17.1

- FIX:
    - ZIM maps data loading (@BPerlakiH #1743)

- UPDATED:
    - Localisation updates from https://translatewiki.net (@translatewiki #1740)

# 3.17.0

- NEW:
    - Support web cookies: document.cookies and CookieStoreAPI (@BPerlakiH #1679, #1680, #1681)
    - Accessibility improvements (@BPerlakiH #1688, #1689, #1690)

- FIX:
    - Update the logic for catalog sync (@BPerlakiH #1644)
    - Fix crash on accessing fileID after download cancellation (@BPerlakiH #1672)
    - Hide orphaned bookmarks on New Tab (@Rozerxshashank #1676)
    - Immerse reading based on webview scroll (@BPerlakiH #1687)
    - Fix search result navigation on macOS (@BPerlakiH #1697)
    - Fix title to id js conversion (@BPerlakiH #1704, #1705)
    - Double block external iframe content (@BPerlakiH #1702)
    - Block external URLs and not first-party content (@BPerlakiH #1700)
    - Clean outlineItems on navigating away (@BPerlakiH #1708)
    - Fix and test Table of Contents (@BPerlakiH #1710)
    - Fix language selection and settings (@BPerlakiH #1719)
    - Navigation fix (@BPerlakiH #1725)

- UPDATED:
    - Upload command method to app-store-connect (@BPerlakiH #1655)
    - Trail align language switcher on iPad under categories (@BPerlakiH #1661)
    - Persist hotspot selection (@BPerlakiH #1662)
    - Save menu selection on iPad (@BPerlakiH #1663)
    - Fix branded apps navigation to hotspot settings (@BPerlakiH #1669)
    - Unify language toggle for news and categories (@BPerlakiH #1721)
    - Unify ZIM categories to grid listing (@BPerlakiH #1717)
    - Replace phrase Article with Page (@BPerlakiH #1722)
    - Exclude downloaded ZIM files from catalog listings (@BPerlakiH #1723)
    - Inline donation link for compact screens (@BPerlakiH #1730)
    - Update Flavor handling, partial revert (@BPerlakiH #1731)
    - 1592 update UI tests (@BPerlakiH #1735)
    - Localisation updates from https://translatewiki.net (@translatewiki #1654, #1664, #1691, #1692, #1706, #1727)

# 3.16.1

- FIX:
    - Apple pay button crash on unsupported platforms (@BPerlakiH #1653)

# 3.16.0

- NEW:
    - Recurring donation payments using apple pay email (@BPerlakiH #1579)
    - macOS window restoration (@BPerlakiH #1603)
    - Persist state of tabs when backgrounding the app (@BPerlakiH #1606)
    - Sort and filter opened ZIM files (@BPerlakiH #1609)
    - Make languages searchable (@BPerlakiH #1625, @BPerlakiH #1634)
    - Donation redesign (@BPerlakiH #1642, @BPerlakiH #1645)
    - Multi-language category filtering (@BPerlakiH #1647)
- FIX:
    - Stop using pull_request_target trigger in CI (@kelson42 #1590)
    - iPad initial navigation issues (@BPerlakiH #1608)
    - Center welcome screen (@BPerlakiH #1611)
    - BrowserTab and content preloading for quicker switching (@BPerlakiH #1587)
    - Fix disappearing toolbars on iPad (@BPerlakiH #1616)
    - Block external resources earlier - fix (@BPerlakiH #1617)
    - Update tab bar menu for iOS, replace crashing overlay sheets (@BPerlakiH #1623)
    - Enforce a single empty tab always on iOS (@BPerlakiH #1622)
- UPDATED:
    - Rename from custom apps to branded apps (@BPerlakiH #1581)
    - Move location capability to Kiwix target only (@BPerlakiH #1582)
    - Update dependencies (@BPerlakiH #1586)
    - Use libkiwix_xcframework-14.2.1-2 (@BPerlakiH #1594)
    - Update OPDS URL (@rgaudin #1599)
    - Update README (@BPerlakiH #1612)
    - Release each night testflight (@kelson42 #1615)
    - Change photos permission to write only (@BPerlakiH #1626)
    - Add PR template (@BPerlakiH #1635)
    - Add subtitle to Hotspot service (@BPerlakiH #1638)
    - Localisation updates from https://translatewiki.net (@translatewiki #1578, #1591, #1596, #1602, #1619, #1627, #1630, #1640)

# 3.15.1

- UPDATED:
    - To libkiwix 14.2.1 (@BPerlakiH #1576)
- FIX:
    - Table of contents not accessible (@BPerlakiH #1568)
    - Web content placement issues on iPad (@BPerlakiH #1574)

# 3.15.0

- NEW:
    - Add geolocation api (@BPerlakiH, @jasontitus #1562)
- UPDATED:
    - Do not display missing ZIM files in search options (@BPerlakiH #1559)
    - Use native immersive experience (@BPerlakiH #1555)
    - Localisation updates from https://translatewiki.net (@translatewiki #1551, #1553, #1564)
- FIX:
    - Remember side bar state on iPad (@BPerlakiH #1563)
    - Add macOS Downloads settings (@BPerlakiH #1546)

# 3.14.0

- NEW:
    - Add bug report template (@BPerlakiH #1488)
- UPDATED:
    - Use a shared date formatter for parsing data (@BPerlakiH #1499)
    - Udpate to Swift 6 (@BPerlakiH #1495)
    - Settings order (@BPerlakiH #1487)
    - Update to libkiwix-14.2.0 (@BPerlakiH #1506)
    - Remove bird from dark mode logo (@BPerlakiH #1507)
    - Replace uikit splitview (@BPerlakiH #1509)
    - Swift 6 update to stripe-apple 25.7.2, fix payment sheet (@BPerlakiH #1511)
    - Update LICENSE file (@BPerlakiH #1517)
    - Replace search for compact view (@BPerlakiH #1518)
    - Update diagnostic state to run in background (@BPerlakiH #1524)
    - libkiwix-14.2.0-1 (with libzim 9.6.0) (@kelson42 #1535)
    - Update diagnostics report labels (@BPerlakiH #1539)
    - Localisation updates from https://translatewiki.net (@translatewiki #1491, #1505, #1508, #1512)
- FIX:
    - Fix button text tinting on macOS 26 in Light mode (@william-laverty #1501)
    - Fix deeplink handling for invalid file (@BPerlakiH #1504)
    - Fix search bar in compact mode (@BPerlakiH #1514)
    - Fix macOS autolayout including video fullscreen as well (@BPerlakiH #1516)
    - Fix slow app start (@BPerlakiH #1526)
    - Fix bookmark links to open in tab (@BPerlakiH #1528)
    - Fix nav sidebar title updates on iPad (@BPerlakiH #1530)
    - Save split view sidebar state (@BPerlakiH #1534)
    - Move diagnostics start task to async (@BPerlakiH #1532)

# 3.13.0

- NEW:
    - Add .editorconfig file (@BPerlakiH #1485)
- UPDATED:
    - Update project to version 3.13.0 (@BPerlakiH #1458)
    - Update to libkiwix 14.1.1-1 and libzim 9.5.0 (@BPerlakiH #1469)
    - Localisation updates from https://translatewiki.net (@translatewiki #1464, #1474, #1477)
- FIX:
    - Preserve category selection (@BPerlakiH #1460)
    - Fix macOS 26 cell backgrounds (@BPerlakiH #1462)
    - Use full keyboard for hotspot port input on iPad (@BPerlakiH #1463)
    - Apply resource filtering by zim namespace (@BPerlakiH #1468)
    - Auto increment build number (@BPerlakiH #1471)
    - Do not mark ZimFile as not downloaded in case of an unexpected error (@BPerlakiH #1475)
    - Download waiting for WiFi (@BPerlakiH #1478, #1482)
    - Filename for shared PDF (@codiearyan #1476)
    - Concurrent search and validation (@BPerlakiH #1484)

# 3.12.0

- NEW:
    - ZIM file validation feature (@BPerlakiH #1379, #1394, #1404)
- UPDATED:
    - Update project and version numbers (@BPerlakiH #1378, #1431)
    - Bump up build version to be 3.12.0 (@BPerlakiH )
    - Increase the macOS build number (@BPerlakiH #1393)
    - Update build settings to Xcode 26.1.1 (@BPerlakiH #1448)
    - Use libkiwix 14.1.1 (@BPerlakiH #1389)
    - Extend Download diagnostics (@BPerlakiH #1386)
    - Rename diagnostic title and button (@BPerlakiH #1398)
    - Use date in kiwix diagnostic output file name (@BPerlakiH #1396)
    - 1412 diagnostics UI improvements (@BPerlakiH #1414)
    - SSH private key secret has changed its name (@kelson42 #1423)
    - UI-pause downloads when offline (@BPerlakiH #1424)
    - Remove URL from download description (@BPerlakiH #1441)
    - Remember selected category (@BPerlakiH #1444)
    - Localisation updates from https://translatewiki.net (@translatewiki #1377, #1381, #1392, #1395, #1405, #1411, #1415, #1428, #1445, #1449)
- FIX:
    - Fix log values to be included in the diagnostics report (@BPerlakiH #1382)
    - Fix download task out of sync with zimFile (@BPerlakiH #1383)
    - Disable download pause for mid-state (@BPerlakiH #1385)
    - Fix reopening app with zim files from crashing (@BPerlakiH #1401)
    - Fix concurent spellings db creation (@BPerlakiH #1407)
    - Fix nil value search crashes (@BPerlakiH #1408)
    - UFT-8 sanitize user input for search, and contentPath (@BPerlakiH #1410)
    - Display progress while searching (@BPerlakiH #1427)
    - Improve download error handling (@BPerlakiH #1418)
    - Search in page label (@BPerlakiH #1443)
    - Use our localisation for search input (@BPerlakiH #1442)
    - Fix Hotspot button and text positioning (@BPerlakiH #1451)
    - Limit memory usage (@BPerlakiH #1454)

# 3.11.1

- NEW:
    - ZIM file validation feature(@BPerlakiH #1379)
- FIX:
    - macOS crash when opening downloads tab (@BPerlakiH #1383)
    - Immediate pause of downloads (@BPerlakiH #1385)
- UPDATED:
    - Extended download diagnostics (@BPerlakiH #1386)

# 3.11.0

- NEW:
    - Hotspot for custom apps (@BPerlakiH #1331)
    - Spellchecked search results (@BPerlakiH #1326, #1362)
    - Confirmation of download when file already exists (@BPerlakiH #1364)
    - Diagnostics feature (@BPerlakiH #1313)

- UPDATED:
    - Update project and build version to be 3.11.0 (@BPerlakiH #1291)
    - Update Apple-Pay to 24.23.0 (@BPerlakiH #1294)
    - Set default Hotspot port to 80 (@BPerlakiH #1298)
    - Update swift logging (@BPerlakiH #1309)
    - Add detailed download errors (@BPerlakiH #1314)
    - Update to macOS-15 runner and Xcode 26 (@BPerlakiH #1319)
    - Update to libkiwix 14.1.0 (@BPerlakiH #1351)
    - Use libkiwix provided hotspot server address (@vighnesh-sawant @BPerlakiH #1353)
    - Update min version to iOS17.6 macOS14.6 (@BPerlakiH #1365)
    - Clean up after min OS version bump, remove #availables (@BPerlakiH #1366)
    - Localisation updates from https://translatewiki.net (@translatewiki #1285, #1296, #1316, #1323, #1334, #1343, #1346, #1363, #1370)
    - Reverse tab order (@BPerlakiH #1375)

- FIX:
    - Fix blinking on appDidBecomeActive (@BPerlakiH #1292)
    - Fix tabs overlay for iOS 26 (@BPerlakiH #1306)
    - Fix state for unreachable ZIM files (@BPerlakiH #1301)
    - Fix toolbar spacing for iOS 26 (@BPerlakiH #1303)
    - Fix empty search side panel for custom apps (@BPerlakiH #1321)
    - Exclude missing ZIM files from search options (@BPerlakiH #1328)
    - Don't display no search results, if there's no search input (@BPerlakiH #1355)
    - Search dismiss fixes (@BPerlakiH #1358)
    - Avoid crashes on macOS (@BPerlakiH #1354, #1373)
    - Search results loader on top (@BPerlakiH #1356)
    - Fix extreme time trying to load favicon data (@BPerlakiH #1359)
    - Disable favicon fetching during catalog parsing (@BPerlakiH #1360)
    - Trim search input for comparison (@BPerlakiH #1327)
    - Fix favicons performance scrolling (@BPerlakiH #1367)
    - Fix webview background in dark mode (@BPerlakiH #1372)

# 3.10.1

- UPDATE
    - Localisation updates (@translatewiki #1269, #1284)
    - Kiwix Hotspot (@BPerlakiH #1278, #1279, #1280, #1281, #1282, #1283, #1286)

# 3.10.0

- NEW
    - Custom Light/Dark theme settings (@BPerlakiH #1226, #1230, #1232)
    - Kiwix Hotspot (@BPerlakiH #1231, #1234, #1238, #1240, #1245, #1246, #1252, #1253, #1257, #1264)

- UPDATE
    - iPhone, iPad UI tests (@BPerlakiH #1218)
    - Localisation updates (@translatewiki #1206, #1223, #1233, #1239, #1242, #1248, #1254, #1263)
    - Unified naming for catalog / library (@BPerlakiH #1224)
    - Support button in iOS settings moved above the fold (@BPerlakiH #1227)
    - Open ZIM file details when importing a single file (@BPerlakiH #1258)
    - Removed Tabs header in iOS side bar menu (@BPerlakiH #1268)

- FIX
    - sidebar item selection on app restart (@BPerlakiH #1211)
    - PhET initial webpage to be on screen for html canvas calculations (@BPerlakiH #1210)
    - CI tests (@BPerlakiH #1217, #1220, #1236)
    - PhET initial webView sizing (@BPerlakiH #1221)

# 3.9.0

- NEW
    - macOS keyboard navigation in search (@BPerlakiH #1154, #1159)
    - macOS support multi selection of zimfiles for unlinking, and selection fixes (@BPerlakiH #1157, #1176)
    - macOS easy way to copy the current URL (@BPerlakiH #1199)
    - iOS re-arranged navigation buttons, making the randomizer button more accessible (@BPerlakiH #1200)
    - UITests added (@BPerlakiH #1195)

- UPDATE
    - Localisation updates (@translatewiki #1131, #1143, #1156, #1160, #1165, #1173, #1196, #1202)
    - iPad Re-arrange donation button (@BPerlakiH #1139, #1151, #1187)
    - Delete/unlink buttons were moved to the bottom of detail pages (@BPerlakiH #1158)
    - Add feature flag to turn off immersive reading (custom apps) (@BPerlakiH #1153)
    - Make random button optional for (custom apps) (@BPerlakiH #1180)
    - Library endpoint changes (BPerlakiH #1198)
    - Optionally disable TOC Button, Share button, Find in Page (custom apps) (@BPerlakiH #1185)

- FIX
    - Performance improvements (@BPerlakiH #1168)
    - iPad Remember side menu selection after background / foreground (@BPerlakiH #1141)
    - macOS side menu optimalization (@BPerlakiH #1135)
    - Memory issues by cleaning up browser instances (@BPerlakiH #1148)
    - Search results crashes (@BPerlakiH #1162, #1164)
    - Opening external ZIM in race condition with recent tab (@BPerlakiH #1174)
    - Content outlines (@BPerlakiH #1171)
    - macos loading ZIM files in split screen window (@BPerlakiH #1188)
    - macOS deeplink to window behaviour (@BPerlakiH #1191)

# 3.8.0

- UPDATE:
    - Localisations (@translatewiki #1095, #1102, #1108)
    - Keyboard navigation improvements for macOS (@BPerlakiH #1084)
    - Safety measures for translations (@BPerlakiH #1089)
    - Change url type to for copy paste on macOS, removed id from context menu (@BPerlakiH #1103)
    - README.md (@anupulu, @BPerlakiH #1109, #1110)
    - Github Actions to macOS 14, XCode 16.2 (@BPerlakiH #1120, #1121, #1123, #1127, #1128)
    - SPM Dependency "Defaults" to 8.2 (@BPerlakiH #1111)
- FIX:
    - Inlining the Kiwix side menu title on iPad (@BPerlakiH #1069)
    - Localisation for donation button (@BPerlakiH #1087)
    - CI unit tests on macOS (@BPerlakiH #1082)
    - Search result persistence when switching apps (@BPerlakiH #1094)
    - iPad split mode scroll to make bottom bar appear (@BPerlakiH #1098)
    - ZimFile state in download details right after download (@BPerlakiH #1113)
    - Scroll performance in Library (@BPerlakiH #1117, #1118)
    - Side menu performance improvements (@BPerlakiH #1125)

# 3.7.1

- UPDATE:
    - Localisations (@translatewiki #1056, #1070)
    - CI to Xcode 15.2 (@BPerlakiH #1062)
    - Removed unused parts from CI / CD (@BPerlakiH #1066)
- FIX:
    - Opening deeplinks (@BPerlakiH #1048)
    - Open new tab via http blank link (@BPerlakiH #1064)
    - Removed empty help menu from macOS (@BPerlakiH #1078)
    - Sandbox issue for macOS CI unit tests (@BPerlakiH #1076)
    - "Flaky" unit-tests (@BPerlakiH #1072)
    - Removed support / donation for macOS FTP builds, as it's not supported outside of AppStore (@BPerlakiH #1074)

# 3.7.0

- NEW:
    - Support Kiwix with Apple Pay donation (@BPerlakiH @rgaudin #1022, #1045, #1046, #1049)
- UPDATE:
    - Localisations (@translatewiki #1043, #1051)
      -FIX:
    - Opening deeplinks (@BPerlakiH #1048)

## 3.6.0

- NEW:
    - App launch sequence (@BPerlakiH #1019, #1014, #1008)
- UPDATE:
    - Kiwix logo icons (@BPerlakiH #1021, #1017)
    - Optimised Catalog fetching (@BPerlakiH #1034)
    - Hiding navigation bar for full screen reading on iPad (@BPerlakiH #995)
    - Improved book opening and start up time (@BPerlakiH #974, #987, #1000)
    - LibKiwix version 14.0.0 (@BPerlakiH #1004)
    - URL scheme change from kiwix:// to zim:// (@BPerlakiH #961)
- FIX:
    - Reader support for iFrames with srcdoc attribute (@BPerlakiH #1028)
    - Deleting ZIM file should close the opened tab (@BPerlakiH #1005, #999)
    - Large downloads do not show completion in UI (@BPerlakiH #998)
    - Duplicate entries in search results (@HiroyasuNishiyama @BPerlakiH #980)
    - Video continues to play briefly when backgrounding / foregrounding (@BPerlakiH #982)
    - Opening external ZIM file (@BPerlakiH #968, #1030)

## 3.5.2

- FIX:
    - Opening ZIM file from macOS Finder (@BPerlakiH #968)

## 3.5.1

- FIX:
    - Leaving or entering PIP pause the video (@BPerlakiH #948)
    - Fix search bar inconsistencies on iPhone (@BPerlakiH #947)

## 3.5.0

- NEW:
    - Implement „Find in page" (@BPerlakiH #849 #872)
    - Support range requests for video content (@BPerlakiH @rgaudin #894)
    - Integrate Codecov to the CI (@BPerlakiH #907)
    - Download error feedback (@BPerlakiH #912)
- UPDATE:
    - Remove bookmark image and snippets (@BPerlakiH #830)
    - Change search snippets settings to be a toggle (@BPerlakiH #873)
    - Resolve Swift Package Dependencies Automatically on checkout (@BPerlakiH #864)
    - Remove BackPorts dependency (@BPerlakiH #867)
    - Search in descriptions of ZIM files as well (@BPerlakiH #904 #910)
    - Auto update of library, remove iOS background processing (@BPerlakiH #926)
- FIX:
    - After resuming iOS app video displayed black (@BPerlakiH #801 #846)
    - ZIM metadata „illustration“ is not read properly (@BPerlakiH #811)
    - Export of a PDF fails iOS (@BPerlakiH #820 #840)
    - Content default positioning is not always correct (@BPerlakiH #841)
    - Nightly CD build (@BPerlakiH #845)
    - Double-clicking on a ZIM in mac finder opens a new Kiwix window (@BPerlakiH #860)
    - Crash Library Parsing (@BPerlakiH #868)
    - Crash by removing html parsed snippets (@BPerlakiH #865)
    - Search crash and improve efficiency (@BPerlakiH #862)
    - Pop over crash by removing modal style (@BPerlakiH #876)
    - Multiple language ZIM files to show up (@BPerlakiH #870)
    - UTF-8 checking before parsing library data (@BPerlakiH #884)
    - DB Crash with Single background contex (@BPerlakiH #879)
    - Fix DB leading to mac UI crash on listing downloads (@BPerlakiH #882)
    - iOS Accessibility of icons when large text is set (@BPerlakiH #886)
    - mac video fullscreen sizing when paused (@BPerlakiH #893)
    - mac video sound kept playing after tab is closed (@BPerlakiH #891)
    - WebKitHandler concurrency fix (@BPerlakiH #896)
    - mac window closing should stop video (@BPerlakiH #899)
    - Library language count for multi-language ZIM files (@HiroyasuNishiyama @BPerlakiH #906)
    - mac Video playing right click problems (@BPerlakiH #918)
    - video starting with a black screen on iOS 17 iPhone (@BPerlakiH #924)
    - iPhone backgrounding makes the inline video black (@BPerlakiH #937)
    - On fresh install opening a ZIM file directly after download crashes the app on iPad (@BPerlakiH #921)
    - iOS double sheet for Library (@BPerlakiH 925)
    - Translation issues with help buttons (@HiroyasuNishiyama @BPerlakiH #929 #930)
    - iOS Add space in article count label (@BPerlakiH #932)
    - Blank search results (@BPerlakiH #943)

## 3.4.0

- FIX:
    - Empty screen after re-opening ZIM home page (@BPerlakiH #834)
    - tab reconfiguration, improve the look of icons (@BPerlakiH #832)
    - bookmark titles for non html content (@BPerlakiH #826)
    - javascript console errors (@BPerlakiH #825)
    - html offset and animation issues (@BPerlakiH #823)
    - exporting PDF content (@BPerlakiH #820)
    - ZIM fav icons of opened files (not added via catalog download) (@BPerlakiH #811)
    - macOS tab update after unlinkning a ZIM file (@BPerlakiH #810)
    - video display is black after resuming app on iOS (@BPerlakiH #801)
    - stop video when a tab is closed (@BPerlakiH #806)
    - mailto links for iOS (@BPerlakiH #802 #792)
    - support ZIM entries ending in "/" (@BPerlakiH #797)
    - open links in new tab (@BPerlakiH #800 #783)
    - macOS webView full-screen mode (@BPerlakiH #791)
    - video full screen mode for macOS (@BPerlakiH #763)
    - CI/CD target FTP folder for release (@rgaudin #757)
- NEW:
    - stream data in chunks for compressed data via libzim (@BPerlakiH #790)
    - stream uncompressed data in chunks (@BPerlakiH #778 #774)
    - full screen reading mode for iOS (@TheRealAnt @BPerlakiH #771 #764)
- UPDATE:
    - Translations (#833, #821, #813, #777, #770, #761)
    - to libkiwix 13.1.0-4 (@BPerlakiH #836)
    - readme on how to debug webviews (@BPerlakiH #822)
    - video readme (@BPerlakiH #812)
    - minimum version to mac 13 and iOS 16 (@BPerlakiH #796 #794)
    - Release notes (@BPerlakiH #758)

## 3.3.0

- NEW: Introduce CI & CD (@rgaudin #538 #544 #546 #560 #568 @BPerlakiH #606 #610 #614 #625 #646 #648 #671)
- NEW: Introduce localisation with help of Translatewiki (@tvision251 #537 #574 @BPerlakiH #585 #605 #628 #670 #672 #684)
- NEW: Introduce ability to build custom apps (@BPerlakiH #550 #554 #555 #565 #573 #576 #584 #595)
- NEW: Build nightlies (@rgaudin #560)
- NEW: Migrate bookmarks - in custom apps (@BPerlakiH #688)
    - Multiple fixes around 'wicked' download (@BPerlakiH #563 #686)
    - Default language content filtering (@BPerlakiH #652)
    - Stop display empty categories (@BPerlakiH #657)
    - One search crashing scenario (@BPerlakiH #637)
- UPDATE: Introduce libkiwix 13 support (@rgaudin #534)
- UPDATE: Improved README file (@kelson42 #533 #683 @BPerlakiH #658)
- UPDATE: Use latest feed from library.kiwix.org (@BPerlakiH #653)
- DEL: Old Wikimed related code - is now a proper custom app (@BPerlakiH #636)
    - iOS tab selection after the selected tab is deleted (@BPerlakiH #692)
- UPDATE: Add background processing and audio capabilities for video playback (@BPerlakiH #738)
- NEW: Print an article on macOS (@BPerlakiH #736)
    - Exception handling in corrupted ZIM files (@BPerlakiH #622)
- NEW: Export and share an article (@BPerlakiH #729)
- UPDATE: LibKiwix 13.1.0-1 (@BPerlakiH #731)
    - Dismiss iOS modals (@BPerlakiH #728)
    - Invalid tab state after unlinking ZIM file on macOS (@BPerlakiH #723)
- UPDATE: Readme on XCode white space settings (@BPerlakiH #722)
- UPDATE: File headers and new file template to GPL-3 (@kelson42 @BPerlakiH #719)
- NEW: Add support menu item on macOS (@DobleV55 @BPerlakiH #705)
    - Custom apps should request only necessary permissions (@BPerlakiH #712)
    - UTF-8 encoding for HTTP headers for text/plain type (@BPerlakiH #707)
- NEW: Remove long press from bookmarks menu item (@BPerlakiH #695)
- NEW: Re-arrange menu items, remove long press functionality (@BPerlakiH #694)
    - Tab selection after deleting a tab (@BPerlakiH #693)
- DELETE: Support menu item on macOS (@BPerlakiH #752)

## 3.2

- Browse with multiple tabs on iOS and iPadOS
- On iPadOS, table of contents is now displayed as popover instead of menu
- Dropped support for iOS 14 & iPadOS 14

## 3.1.1

- Reverted a change around HTTP partial content handling that resulted in worse video playback experience for iOS / iPadOS

## 3.1

- Notification for when a download task complete
- Improved handling and error surfacing for failed download tasks
- Fixed an issue where tasks are not labeled as failed when app is force quit (iOS & iPadOS)
- Implemented HTTP partial content response, which may help with video playback

## 3.0

- Kiwix for iOS & iPadOS is now also on macOS
- Library now has opened, categories, downloads, and new sections
- Zim file list in library and bookmark list has new design

## 1.16

- Tabbed library UI with opened, categories, download tasks and new zim files section
- Articles also have a new look in bookmark and search results
- Streamlined settings UI
- Add iOS 16 compatibility and remove iOS 13 support

## 1.15.5

- libkiwix 10 & libzim 7 compatibility

## 1.15.4

- Attempt to address some crash reports

## 1.15.3

- Revert libkiwix and libzim to the last known stable release (9.4.1 and 6.3.2 respectively)
- Added version notation of libkiwix and libzim to the about page

## 1.15.2

- Fixed an issue where press random button could lead to app crash

## 1.15.1

- Fixed an issue where open in places zim files are identified as corrupted.

## 1.15

- Half sheet table of contents (iOS 15 & horizontally compact interfaces)
- Using quicklook to preview zim files in the files app
- Bookmark UI is made consistent with other article list UI (e.g. search results)

## 1.14.5

- Fixed crashes that could happen during search result snippet parsing

## 1.14.4

- Added iOS 15 compatibility and dropped iOS 12 support
- Performance improvements and optimization for library search and category list

## 1.14.3

- Library zim file detail now show file descriptions
- Technical implementation improvements for library on iOS 13 & 14 (Mostly SwiftUI)
- Fixed an issue where recent search button doesn't do anything if the search text contains spaces
- Note: we will drop support for iOS 12 once iOS 15 is released, we support the last three major iOS versions

## 1.14.2

- Search result UI tweaks
- Stability Improvements & crash fixes

Technical:

- Search result UI is rewritten with SwiftUI on iOS 13 & 14

## 1.14.1

- Hides zim files that requires service worker to function
- The zim file detail view now show progress on iOS 14 when downloading

Technical:

- The zim file detail view is rewrote with SwiftUI on iOS 14

## 1.14

- iPad: a new design with all UI controls at the top bar
- Random Article Button: tap to load a random article in the current zim file
- Main Page Button: tap to go to main page of the current article
- Long press on random article or main page button to choose from all on device zim files (not available on iOS 12 & 13)
- Link Preview: tap and hold on a link to see preview of the article (not available on iOS 12)
- UI updates in app settings (not available on iOS 12)
- Remove support for iOS 11 (We are committed to support last three major OS)
    - library related crashings
    - zim file icon transluency

Technical:

- use html parsing to extract table of content hierarchy

## 1.13.7

- Disabled gesture that reveals the sidebar (iPad)
- populate group ID (aka name) when refresh the library
- tweak to the favicon, which IMO looks much nicer, especially on dark mode
- fixed an issue where unlink file could result in app crashes
- this will be the last version that supports iOS 11

## 1.13.6

- add TED category
- fixed an issue where it could lead to app launch crashes on iOS 12 (iPhone or iPad horizontally compact interface)

## 1.13.5

- added alert for when zim file of a bookmarked article is missing
- article loading speed improvements (especially on articles with a lot of images and on more recent devices)
- updated libkiwix version
- iOS 14 compatibility

## 1.13.4

- bookmark snippets are now using the first sentence (iOS 12 and above) or the first paragraph (iOS 11)
- small tweaks of sidebar and outline for a better UX
    - now use zim file title as bookmark title when the article doesn't have a title

## 1.13.3

- stability improvements to the under the hood file download sub-system
- stability improvements to search filters

## 1.13.2

- updated version of libkiwix and dependencies to resolve an issue where the app couldn't open some of the latest zim files
- updated version of realm to 5.2

## 1.13.1

- Resource unavailable alert: shown when a link was taped on, but the zim file is deleted.
- Fixed an issue where app is launched into the incorrect view for iPhones / iPod touch on iOS 11 and 12
- Prevent the snippet from showing up if all it contains is empty chars or new lines

## 1.13

- article outline improvements:
    - show article title in the navigation bar if available
    - prevent too much indentation when there is only one `h1` element in the article
    - list row separators now indent together with the text (so that it is easier to figure out the structure)
    - iPad: fixed an issue where search is not hidden if already visible when tapping on a outline row
    - for MediaWiki based zim files, sections are expanded when reading on horizontally narrow interface; if a section is already collapsed, tap on a outline item will expand that section
- iPad users can customize how side bar is displayed -- automatic, side by side or overlay
- setting for excluding zim files in backup is moved inside the library info interface
- bring back title based search results
- (iOS 13) some UI improvement / updates in search filter interface
    - the "All" button would now change to "None" if all zim files are included in search

Technical:

- Migrated database to Realm 5.0.2. Note once you install the beta app, you will be upgrade to the new database version, which is incompatible with the App Store production version.
- Migrated usage of SwiftyUserDefaults to Defaults. Tester should see if their old settings like external load policy, selected language filter, etc. are persisted after upgrading from App Store production version to 1.13 beta.
- The search filter interface is rewritten with SwiftUI. I have recently seen an uptick of crashes in this area. The old solution is rather hacky anyway, so I just rewrote this in SwiftUI so that issue would be fixed for most users. This is also the first SwiftUI interface in the app.

## 1.12

Speed improvements and more options for search snippets:

- Disabled: no search snippet, fastest
- First Paragraph: first paragraph of the article, max four lines
- First Sentence: from first paragraph, further extract the first sentence with iOS natural language processing engine
- Matches: highlight search term matches in the article (slowest, what we offer before)

Other New Stuff:

- updated app icon
- new design of search result list

Bug fixes:

- swipe back gesture was not working due to conflict with gesture to show sidebar
- favicon would disappear for existing zim files after library manual refresh
- sometimes the search filters fails to update when a zim file has been added or removed
- Incorrect alphabetical ordering for library lanugage selector

## 1.11.1 (May 7, 2020)

- font size not applied after article is loaded
- snippet text color is too dark to read in dark mode
- sometimes the font size setting prview becomes too tall
- app launching issue for iOS 11 & 12 users
- new: integration with OPDS API for library catalog refreshing

## 1.11 (Jan 12, 2020)

A redesigned iPad interface
Fixing an issue where app creashed when attempting to save image to photo library

## 1.10 (Aug 10, 2019)

Now you can importing zim files by:

- open a zim file in the Files app
- use "open in" feature from any app
  Better Files app integration:
- manage files stored in kiwix in Files app

## 1.9.7 (Jul 7, 2019)

- memory usage issue when performing searches
- maintance updates:
    - swift 5.2, version bump of libkiwix, realm and SwiftyUserDefaults
    - removed third party library ProcedureKit, now use Foundation.OperationQueue to handle async tasks

## 1.9.6 (May 10, 2019)

- updated user feedback email address to `contact.kiwix.org`
- dropped support for external indexes
- improved iOS 12 support
- new version of libkiwix and Swift 4.2

## 1.9.4 (August 22, 2018)

- NEW: sort languages in library language filter both by count or alphabetically
- NEW: search for a zim file by name in library online catalog

## 1.9.1 (June 10, 2018)

- Use Realm in replace of CoreData as database
- Added Wiktionary, Wikiquote and Wikisource categories
    - unable to detect embedded index in some situations
    - unable to cancel erroneous download tasks

## 1.9.0 (May 09, 2018)

- New Library Design:
    - ZIM files are grouped by topic categories
    - ZIM file detail view
    - Downloading content and catalog are displayed in one place
    - On iPads, using a split view with ZIM file / categories on the left and detail on the right
- Bookmark
    - Now displayed as a side panel on iPad
    - Add / remove bookmark interface is now presented as a HUD and does not cover up all the screen space
- Reading
    - Now ask users for confirmation when opening external links. Can be turned on or off in settings
- Core
    - Massive multiple improvement of the ZIM file mgmt through introduction of Kiwix lib 2.0.
- An effort has been made to keep compatibility with iOS 10.

## 1.8.0 (March 03, 2017)

- Library has a new look
- Support zim files with build in index
- Performance optimization
- Now in Swift 3.1

## 1.7.1 (September 14, 2016)

- Improved iOS 10 compatibility

## 1.7.0 (August 05, 2016)

- Informative bookmarks
- New add / remove bookmarks interface
- Bookmarks Today Widget
- Bug fixes and performance improvements

## 1.6.0 (July 07, 2016)

### New

- show recent search terms
- search system now fetch result from both title search and index search and use a new ranking system to sort them
- table of content
- enhanced layout javascript on iPhone
- Use SafariViewController to handle external links
- access download.kiwix.org using https
- enhanced UI when hSizeClass is regular

### Fixed

- downloading / paused book purged when they are removed from online library
- removed code that mistakenly indicates app use Wallet
- open main page when first book finish downloaded
