# ac-torsen-lua

Assetto Corsa の車MOD向けに、トルセン(トルク感応式)LSDを CSP の物理スクリプト(Lua)で再現するスクリプトです。
86/BRZのリアデフ用に作りました。
 
A CSP (Custom Shaders Patch) physics script in Lua that emulates a Torsen (torque-sensing) limited-slip differential for Assetto Corsa car mods. Written for the rear diff of the Toyota 86 / Subaru BRZ.

## 中身 / Files

| ファイル | 役割 |
|---|---|
| `data/script.lua` | 入口。プレイヤーの車(index 0)だけで、毎フレーム `script.torsenDifferential()` を呼ぶ |
| `data/torsen_differential.lua` | トルセンの計算本体。リアのロック量を `ac.setDifferentialPreload()` で CSP に渡す |

## 考え方 / How it works

- `TBR = T_high / T_low`、ロック率 `C = (TBR - 1) / (TBR + 1)`
- デフが作れる左右差の上限 `C * T_in` と、空転側が受け持てるトルクで決まる上限 `(TBR - 1) * T_low` の小さいほうを、デフのロック量(プリロード)にする
- ロック率の初期値は、86/BRZ のノーマルトルセンの値(加速 45% / 減速 33%)。`torsen_differential.lua` 冒頭の `LOCK_DRIVE` / `LOCK_COAST` で変更できる
- ギア比・最終減速比・タイヤ半径は、車の `drivetrain.ini` / `tyres.ini` から読むので、数値の書き写しは不要

## 使い方 / Setup

1. `data/script.lua` と `data/torsen_differential.lua` を、車MODの `data` フォルダに入れる
2. `data/car.ini` の `[HEADER]` を拡張物理にする(これが無いと `script.lua` は読まれない)

   ```ini
   [HEADER]
   VERSION=extended-2
   ```

3. `data/drivetrain.ini` の `[DIFFERENTIAL]` を 0 にする(効きはスクリプトに任せる)

   ```ini
   [DIFFERENTIAL]
   POWER=0.0
   COAST=0.0
   PRELOAD=0
   ```

4. 車のリアデフであること、`data/tyres.ini` に `[REAR] RADIUS` があることを確認する

必要なもの: Custom Shaders Patch(拡張物理が使えるバージョン)。

## 動作確認 / Checking that it runs

`ENABLE_DEV_APPS=1`(`assetto_corsa.ini`)にして、CSP の **Lua Debug** アプリを開き、一覧の「Car physics script」をクリックすると、次の値が見られます。

| 項目 | 中身 |
|---|---|
| `torsen.T_in` | デフへの入力トルク |
| `torsen.T_low` | 空転側のトルク |
| `torsen.lock` | ロック量 |
| `torsen.TBR` | 今のTBR(加速で約 2.64、減速で約 1.99) |

## スクリーンショット / Screenshots

CSP の Lua Debug アプリで、`torsen.` の 4 項目が出ているところ(停車中。TBR は減速側の約 1.99)。

<img width="1920" height="1080" alt="スクリーンショット 2026-12-20 104302" src="https://github.com/user-attachments/assets/08b3cc33-61b6-4e6d-a57c-42c4d426bc5e" />
トルセンを入れた BRZ で走行中

<img width="1918" height="1079" alt="IMG_20261220_105117" src="https://github.com/user-attachments/assets/7c24c8cd-a75c-46d1-b5c3-02dd17540579" />

## 注意 / Notes

- 自分の車(`car.index == 0`)だけで動きます。AI や他のプレイヤーの同じ車では動きません
- 車MOD本体(3Dモデル、音、元のデータ)は含みません。元のMODの権利は、それぞれの作者にあります
- 実車のBRZオーナーの体感では、ノーマルのトルセンに近い挙動です(走行テストによる体感。計測値との比較はしていません)
- ロック率の値(加速45% / 減速33%)は、86/BRZのノーマルトルセンの公開値をもとにした目安です

## License

MIT
