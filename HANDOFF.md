# HANDOFF — group_activities

Apple の GroupActivities（SharePlay）を Flutter から使う plugin。iOS 26.0 / macOS 26.0。
issue: mizou-co-jp/tasks#444。GitHub: mizou-co-jp/group_activities（2026-12-12 に public 化。pub.dev に 0.1.0 を公開済み。同日、発行元を mizou.co.jp に移し、GitHub Actions からの自動公開（タグ `v{{version}}`、push イベント）を有効にした）。
次の版は pubspec の version を上げて `v<版>` タグを push すれば公開される。**0.1.0 は公開済みなので `v0.1.0` タグを push すると workflow は失敗する**。
作業枝 `dev`（`main` は dev に追従）。fvm 3.47.1（`.fvmrc`）。版 0.1.0（pub.dev 公開済み）。

## 状態（2026-12-12）
- 機能 4 つ（活動の開始 / 参加者の一覧と変化 / メッセージで状態を同期 / セッション終了の通知）と
  参加・離脱・全員終了・型付き例外を実装。README・CHANGELOG・example（Counter / Draw / Tap race の 3 タブ）・CI まで。
- `fvm flutter test` 5 件通過（見本側 `example/test` は 2 件）、`flutter analyze --fatal-infos` 0 件、`dart format` 差分 0、
  `dart pub publish --dry-run` 警告 0。
- `fvm flutter build ios --no-codesign` 成功（Runner.app 15.0MB）。
- **`fvm flutter build macos` は署名の段階で失敗する**（下の「macOS のビルド」）。
  署名を外した `xcodebuild ... CODE_SIGNING_ALLOWED=NO` ではコンパイルまで成功。CI もこの形。
- **コードレビュー（`/code-review`）は未実施。実機確認も未実施。**

## 見本アプリ（example/lib、2026-12-12 に 3 タブへ拡張）
画面の文字は英語（pub.dev の example になるため）。セッション操作（Start / Leave / End）と
参加者数は AppBar、ログは AppBar 右の一覧ボタンの下画面。タブは IndexedStack で常に生かしておく。
- `session.dart`: **`events` の購読はここで 1 本だけ**（後から購読した側には初期状態が来ないため）。
  メッセージを JSON で読んで `Incoming` として各タブへ、参加者の増加を `Newcomers`（既にいたか付き）で配る。
  セッション外では送信しないだけで、各タブは 1 台でも動く。
- `protocol.dart`: メッセージの種類 `t`（counter / stroke / strokeEnd / clear / sync / race / raceResult）。
  知らない種類は捨てる。線の符号化・間引き・同期の分割（純粋な部分。テストはここだけ）。
- `counter_tab.dart`: 前の共有カウンター。後から入った人へは、既にいた側だけが `to:` で送る。
- `draw_tab.dart`: 色は参加者 id のハッシュで 8 色。描いている途中は 4 点ずつ `reliable: false`、
  指を離したら線全体を `strokeEnd`（reliable）で送り受け手が上書きする。Clear は全員の紙を消す。
  座標は紙の幅の 1/1000 単位（機種で大きさが違っても同じ絵）。後から入った人へは、
  既にいた人の中で id が最小の 1 台だけが `sync` を送る（1 通 48KB 以下に分割、1 本 1500 点を超える線は間引く）。
- `race_tab.dart`: Start で ラウンド id と待ち時間（1.5〜4 秒）を配る。各端末は受け取ってから待ち、
  「TAP!」から指が触れるまで（onTapDown）を自分で測って `raceResult` を送る。早すぎたら false start。
  速い順に並べ、勝者にトロフィー。誰かが Start すると全員が Tap race タブへ切り替わる。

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
4. 片方の見本で AppBar の下に「In a FaceTime call · tap Start」と出るのを確かめてから「Start」。
5. もう片方に参加の案内が出るか、出たら参加して「Participants: 2」になるか。
6. Counter の「+1」で数字が両方で揃うか。Draw で描いた線が相手に出るか（途中から見え、離すと整う）、
   Clear で両方消えるか。Tap race の Start で両方が同じ流れになり、結果が両方に並ぶか。
   AppBar の「Leave」と「End」で終了が相手に届くか。
   後から入る側の確認: 片方で数字を進め・線を描いてから、もう片方が参加して同じ状態になるか。
7. AppBar 右の一覧ボタンで出るログ（英語）を控える。失敗したら `error:` の行が手がかり。

## 確かめたこと
- API は iOS 27.1 / macOS 27.0 の SDK の swiftinterface と突き合わせて書いた。
- テスト 5 件: 開始の引数と結果 / セッションの読み込み / 送信の引数 / 例外の対応 /
  普通の流れ（セッション → 参加 → 参加者 → メッセージ → 終了）。

## 残作業
- `/code-review`（親が回す）。
- 実機で iOS と macOS がつながるか（上の手順）。結果で Universal Purchase の要否が決まる。
- 公開（GitHub を public にする・pub.dev）は利用者の判断待ち。

## README の整備（2026-12-18、#472）
冒頭に英語の説明と作れるもの 3 つ、How it works（矢印図と 5 段）、Platform support の表、Quick start（そのまま貼れる 約 50 行の共有カウンター。example 内に一時ファイルを作って `dart analyze` が通ることを確認して消した）を追加。画面写真は載せていない（SharePlay はシミュレータで動かないため）。`issue_tracker` は元から pubspec にあった。`pub publish --dry-run` は警告 0。版上げ・タグ・公開はしていない（次の公開時に README が pub.dev に載る）。
