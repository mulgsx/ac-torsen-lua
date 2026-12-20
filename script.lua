-- ============================================================================
-- 車の物理スクリプトの入口 / Entry point of the car physics script
--
-- このファイル名 "script.lua" はCSPが決めた名前なので変更できない。
-- The name "script.lua" is fixed by CSP and must not be renamed.
--
-- 読み込まれる条件: data/car.ini の [HEADER] VERSION が "extended-2" など、
--   拡張物理(extended physics)が有効になっていること。
-- Loaded only when extended physics is enabled, i.e. VERSION in the [HEADER]
--   of data/car.ini is "extended-2" or similar.
--
-- 実際のトルセンの計算は torsen_differential.lua にある。ここは呼ぶだけ。
-- The actual Torsen calculation is in torsen_differential.lua; this file only calls it.
-- ============================================================================

-- プレイヤーの車(index 0)以外では動かさない(AIや他のプレイヤーの同じ車種を除外)。
-- Run only for the player's car (index 0); skip AI and other players' cars of the same model.
if car.index ~= 0 then
    return nil
end

-- トルセン計算のファイルを読み込む。中で script.torsenDifferential() が定義される。
-- Load the Torsen calculation file. It defines script.torsenDifferential().
require("torsen_differential")

-- 物理の1フレームごとにCSPから呼ばれる関数。
-- Called by CSP on every physics frame.
function script.update(dt)
    -- デフ(トルセン)の制御を1回実行する。
    -- Run the differential (Torsen) control once.
    script.torsenDifferential(dt)
end
