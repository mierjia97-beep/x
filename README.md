# 午夜娃娃屋（Flutter / iOS）

放置型角色扮演養成遊戲。非官方粉絲作品，角色出自 i-dle minini。

## 在 iPhone 上執行

需要 Mac、Xcode 和 Flutter。

```bash
flutter pub get
```

```bash
open ios/Runner.xcworkspace
```

在 Xcode 選 Runner → Signing & Capabilities，選你的 Team，並把 Bundle Identifier `com.example.midnightDolls` 改成自己的。接著接上手機或開模擬器：

```bash
flutter run --release
```

模擬器不支援 release，請改用 `flutter run`。

## 用 GitHub Actions 編譯（不需要 Mac）

推到 `main`、開 PR，或在 Actions 頁面按 Run workflow，就會先跑測試，再用雲端 Mac 編譯。完成後在該次執行的 Artifacts 下載 `midnight_dolls-unsigned-ipa`。

雲端 Mac 滿載時，工作可能排不到而被取消。可以在 Run workflow 選另一種 Mac 再試。

這個 IPA 沒有簽署，不能直接裝到裝置上，要先用自己的 Apple ID 或開發者憑證簽署。私有儲存庫的 macOS 執行時間會以較高倍率計算額度。

## 共和國

改編自《i-dle 聯合共和國法典彙編》：持有專輯滿二年歸化、國民大會二百席修憲表決、憲法法庭審案。內容在 `assets/game.json` 的 `republic`，規則在 `lib/engine.dart`。

## 版面

- iPhone：只有直向
- iPad 直向、分割畫面：舞台在上，操作在下
- iPad 橫向（寬度 900 以上）：左邊舞台，右邊操作面板

## 檔案

- `assets/game.json`：角色、台詞、心事、家具、事件，改劇情只要改這裡
- `assets/img/`：娃娃、怪物、房間圖片
- `lib/engine.dart`：遊戲規則與存檔
- `lib/stage.dart`：上方舞台；`lib/home.dart`、`lib/pages.dart`：下方介面
- `test/`：執行 `flutter test`；加上環境變數 `SHOTS=1` 與 `--update-goldens` 可輸出畫面截圖

字型 Huninn 採 SIL Open Font License（`assets/OFL.txt`）。
