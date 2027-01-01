# bitmap banner generator for minecraft

Windows標準のビットマップフォント（`vga932.fon` / 8×18px）を読み取り、マインクラフトの建築用ドット絵設計図をコンソールに表示する1ファイル完結型のツールです。

![Screenshot](./screenshot.png)

## 特徴
- **インストール不要・1ファイル完結**: `banner.cmd` をダブルクリックするだけで起動します。
- **建築しやすいグリッド＆ルーラー**:
  - 1ブロック＝正方形比率（`██`）で描画
  - 縦（`18`〜`01`段）・横（1ブロック単位）の目盛り付き
  - **8マス**（水色）・**9マス/文字区切り**（白）・**16マス/チャンク**（黄色）のハイライト表示
- **必要ブロック数の自動計算**: 合計ブロック数と1スタック（64個）換算を自動表示します。
- **半角自動変換**: 全角英数字やひらがな・カタカナを入力すると、自動的に対応する半角文字へ変換します（最大16文字）。

## 動作環境
- Windows 10 / Windows 11（日本語環境 / `C:\Windows\Fonts\vga932.fon` が存在する環境）
- PowerShell 5.1 以上（Windows標準搭載）
- **Windows Terminal** での実行を推奨（従来のコマンドプロンプトでは文字幅がズレる場合があります）

## 使い方
1. `banner.cmd` をダウンロードしてダブルクリックします。
2. 建築したい文字列を入力して `Enter` を押します。
3. 終了する場合は `:exit` または `:q` を入力します。

## 注意事項
- 本ツールはWindowsシステム内の `vga932.fon` を実行時に参照して描画します。フォントファイル自体は本リポジトリに含まれていません。

## License
MIT License
NOT AN OFFICIAL MINECRAFT PRODUCT. NOT APPROVED BY OR ASSOCIATED WITH MOJANG OR MICROSOFT.
