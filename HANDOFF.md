# HANDOFF — group_activities

Apple の GroupActivities（SharePlay）を Flutter から使う plugin。iOS 26.0 / macOS 26.0。
issue: mizou-co-jp/tasks#444。GitHub: mizou-co-jp/group_activities（private。公開は利用者に確認してから）。
作業枝 `dev`、`main` は空のまま。fvm 3.47.1（`.fvmrc`）。版 0.1.0。**pub.dev へは未公開**。

## 状態（2026-12-12）
- 機能 4 つ（活動の開始 / 参加者の一覧と変化 / メッセージで状態を同期 / セッション終了の通知）と
  参加・離脱・全員終了・型付き例外を実装。README・CHANGELOG・example（共有カウンター）・CI まで。
- `fvm flutter test` 5 件通過、`flutter analyze --fatal-infos` 0 件、`dart format` 差分 0、
  `dart pub publish --dry-run` 警告 0。
- `fvm flutter build ios --no-codesign` 成功（Runner.app 15.0MB）。
- **`fvm flutter build macos` は署名の段階で失敗する**（下の「macOS のビルド」）。
  署名を外した `xcodebuild ... CODE_SIGNING_ALLOWED=NO` ではコンパイルまで成功。CI もこの形。
- **コードレビュー（`/code-review`）は未実施。実機確認も未実施。**

## 設計の判断
- **下限は iOS 26.0 / macOS 26.0 のまま収まった**（使う API はすべて iOS 15 / macOS 12 からあるので、
  26.0 で困ることは無い）。`darwin/` を iOS と macOS で共有（`sharedDarwinSource: true`）。
- **活動の型はネイティブに 1 つだけ（`FlutterGroupActivity`）**。SharePlay は Swift の静的な型を要求し、
  plugin がアプリごとに型を生やせないため。中身（id・題名・副題・種類・JSON の context・代替 URL）を
  Dart から渡す。識別子は Info.plist の `GroupActivityIdentifier`、無ければ `<Bundle ID>.group-activity`。
- **セッションの待ち受けは plugin の登録時に始める**。アプリを起動させたセッションを取りこぼさないため。
  Dart が購読した時点で、現在の eligibility と現在のセッションを送り直す。
- 通信は MethodChannel ＋ EventChannel 1 本（兄弟 2 本と同じ。Pigeon は使わない）。
- メッセージ係（messenger）は reliable と unreliable の 2 本を持ち、`send(reliable:)` で選ぶ。
- セッションは同時に 1 つ。新しいものが来たら古いものを leave して置き換える。
- 自動では join しない（アプリが `SessionReceived` で `join()` を呼ぶ）。参加前に画面を用意できるようにするため。

## macOS のビルド（要判断）
- 見本の macOS は Group Activities の権限（`com.apple.developer.group-session`）を持つので
  **開発用の証明書とプロファイルが無いと署名できない**。チーム `JBSFX35S2Z` と「Apple Development」は設定済み。
- 現状の失敗は「`jp.co.mizou.groupActivitiesExample` の Mac 開発プロファイルが無い」。
  Xcode で `example/macos/Runner.xcworkspace` を開き Signing & Capabilities を一度表示するか、
  `-allowProvisioningUpdates` を付けると **開発者アカウントに App ID が登録され、プロファイルが作られる**。
  アカウント側の変更なので担当はやっていない。iOS の実機に入れるときも同じ登録が要る。

## iOS と macOS が同じセッションに入る条件（調べた結果）
- 分かったこと:
  - 両方の `activityIdentifier` が同じであること（見本は両方とも
    `jp.co.mizou.groupActivitiesExample.group-activity`）。
  - Apple の旧 SharePlay ページは、複数プラットフォームで SharePlay するなら
    **Universal Purchase（1 つの Bundle ID）で出す**よう勧めている
    （https://webcf.waybackmachine.org/web/20220314080704/https://developer.apple.com/shareplay ）。
  - フォーラムでは、Bundle ID が違い識別子だけ同じ場合に、相手側で
    「その Bundle ID のアプリの URL を得られない」で失敗し、Bundle ID を揃えたら通った報告がある
    （https://developer.apple.com/forums/thread/773799 、https://developer.apple.com/forums/thread/684926 ）。
  - そこで**見本は iOS と macOS を同じ Bundle ID `jp.co.mizou.groupActivitiesExample` にした**。
- 分かっていないこと（実機で確かめる）:
  - 開発ビルドを手元で入れただけ（ASC に Universal Purchase のアプリが無い状態）で、
    相手側に「アプリを入れてください」と出ずに参加できるか。
  - 異なる Apple ID 同士で、開発ビルド（同じチームの署名）が参加相手として認識されるか。
  - 通らない場合の次の手は、ASC にアプリのレコードを作って iOS と macOS を同じレコード（Universal Purchase）にし、
    TestFlight で両方に配る。`jp.co.mizou.devmizou` は iOS だけの枠なので macOS には使えない。

## 実機確認の手順（利用者向け）
1. 上の「macOS のビルド」の登録を済ませる（Xcode で Runner を開き Team を確認）。
2. Mac: `cd example && fvm flutter run -d macos`。iPhone: ケーブルでつないで `fvm flutter run -d <iPhone>`。
3. Mac と iPhone で、別々の Apple ID で FaceTime 通話をつなぐ。
4. 片方の見本で「In a FaceTime call: true」を確かめてから「Start SharePlay」。
5. もう片方に参加の案内が出るか、出たら参加して「Participants: 2」になるか。
6. 「+1」を押して数字が両方で揃うか。「Leave」と「End for everyone」で終了が相手に届くか。
7. 画面下のログ（英語）を控える。失敗したら `error:` の行が手がかり。

## 確かめたこと
- API は iOS 27.1 / macOS 27.0 の SDK の swiftinterface と突き合わせて書いた。
- テスト 5 件: 開始の引数と結果 / セッションの読み込み / 送信の引数 / 例外の対応 /
  普通の流れ（セッション → 参加 → 参加者 → メッセージ → 終了）。

## 残作業
- `/code-review`（親が回す）。
- 実機で iOS と macOS がつながるか（上の手順）。結果で Universal Purchase の要否が決まる。
- 公開（GitHub を public にする・pub.dev）は利用者の判断待ち。
