-- ============================================================================
-- トルセン(トルク感応式)デフ / Torsen (torque-sensing) differential
-- 対象: リアのデフ / Target: the rear differential
-- 独自実装(他のMODのコードは使っていない) / Original implementation (no code taken from other mods)
--
-- 【考え方 / Idea】
--   TBR(トルクバイアス比) = T_high / T_low
--     T_high: トルクの大きい側(グリップしている側)のタイヤのトルク
--             torque on the stronger (gripping) wheel
--     T_low : トルクの小さい側(空転しかけている側)のタイヤのトルク
--             torque on the weaker (slipping) wheel
--
--   ロック率 C = 左右のトルク差 / 入力トルク = (TBR - 1) / (TBR + 1)
--   Lock rate C = torque difference / input torque = (TBR - 1) / (TBR + 1)
--
--   T_high + T_low = T_in (入力トルク / input torque) なので、
--   Because T_high + T_low = T_in:
--     (1) デフが作れる左右の差の上限 / the largest torque difference the diff can create:
--           dT_max = C * T_in
--     (2) 空転側が受け持てるトルクで決まる上限 / the limit set by what the slipping wheel can carry:
--           dT     = (TBR - 1) * T_low = 2C / (1 - C) * T_low
--   この2つの小さいほうを、デフのロック量(プリロード)として使う。
--   The smaller of the two is used as the diff's lock capacity (preload).
--
-- 【ロック率の出どころ / Source of the lock rates】
--   86/BRZのノーマルトルセンの値: 加速(Drive) 45%以上 / 減速(Coast) 33%以上
--   Normal Torsen of the 86/BRZ: drive >= 45%, coast >= 33%
--
-- 【必要な設定 / Required settings】
--   data/drivetrain.ini の [DIFFERENTIAL] は POWER=0 / COAST=0 / PRELOAD=0 にする
--   (効きはこのスクリプトに任せる)。
--   Set [DIFFERENTIAL] in data/drivetrain.ini to POWER=0 / COAST=0 / PRELOAD=0
--   (this script controls the lock instead).
-- ============================================================================

-- ロック率の設定。ここを変えると効きが変わる。
-- Lock rate settings. Change these to make the diff stronger or weaker.
local LOCK_DRIVE = 0.45   -- 加速時のロック率 / lock rate on power (drive)
local LOCK_COAST = 0.33   -- 減速時のロック率 / lock rate on coast (engine braking)

-- 車の物理データへのアクセス(エンジントルク、各タイヤの力など)。
-- Access to the car's physics data (engine torque, per-wheel forces, etc.).
local phys = ac.accessCarPhysics()

-- ギア比・最終減速比・タイヤ半径は、車のデータファイルから読む。
-- 数値をここに書き写さないので、drivetrain.ini を変えても自動で追従する。
-- Gear ratios, final ratio and tyre radius are read from the car's data files.
-- No numbers are copied here, so changes in drivetrain.ini are followed automatically.
local drv = ac.INIConfig.carData(0, 'drivetrain.ini')
local tyr = ac.INIConfig.carData(0, 'tyres.ini')

-- 最終減速比(デフの手前の減速) / final drive ratio
local finalRatio = drv:get('GEARS', 'FINAL', 1)
-- 後退ギアの比(drivetrain.ini では負の値なので絶対値にする)
-- reverse gear ratio (negative in drivetrain.ini, so take the absolute value)
local reverseRatio = math.abs(drv:get('GEARS', 'GEAR_R', 0))
-- 前進ギアの比を、ギア番号(1..N)の順に表へ入れる。
-- Store the forward gear ratios in a table, indexed by gear number (1..N).
local gearRatio = {}
for i = 1, drv:get('GEARS', 'COUNT', 0) do
    gearRatio[i] = drv:get('GEARS', 'GEAR_' .. i, 0)
end
-- リアタイヤの半径[m]。タイヤの力[N]をトルク[Nm]に直すために使う。
-- Rear tyre radius [m]. Used to turn tyre force [N] into torque [Nm].
local rearRadius = tyr:get('REAR', 'RADIUS', 0.3)

-- トルセンの計算本体。script.lua から物理1フレームごとに呼ばれる。
-- The Torsen calculation itself. Called from script.lua on every physics frame.
function script.torsenDifferential(dt)
    -- 現在のギアに対応する減速比を決める。(0はニュートラルで、比は0のまま)
    -- Pick the ratio of the current gear. (0 = neutral, the ratio stays 0.)
    local g = car.gear
    local ratio = 0
    if g > 0 then
        ratio = gearRatio[g] or 0
    elseif g < 0 then
        ratio = reverseRatio
    end

    -- デフに入ってくるトルク T_in [Nm]。加速でも、エンジンブレーキでも絶対値で扱う。
    -- Torque entering the diff, T_in [Nm]. Taken as an absolute value for both drive and engine braking.
    local tIn = math.abs(phys.engineTorque) * ratio * finalRatio

    -- 左右のリアタイヤの駆動力[N]。小さいほうが「空転しかけている側」。
    -- Force [N] on the left and right rear tyres. The smaller one is the slipping side.
    local fxL = math.abs(phys.wheels[2].fx)
    local fxR = math.abs(phys.wheels[3].fx)
    -- 空転側が受け持っているトルク T_low [Nm]。
    -- Torque carried by the slipping wheel, T_low [Nm].
    local tLow = math.min(fxL, fxR) * rearRadius

    -- エンジントルクが正なら加速、負なら減速(エンジンブレーキ)。ロック率を切り替える。
    -- Positive engine torque = drive, negative = coast (engine braking). Choose the lock rate accordingly.
    local k = LOCK_DRIVE
    if phys.engineTorque < 0 then
        k = LOCK_COAST
    end
    -- TBR - 1 を、ロック率 C から求める。(TBR - 1) = 2C / (1 - C)
    -- Get (TBR - 1) from the lock rate C: (TBR - 1) = 2C / (1 - C)
    local biasMinusOne = 2 * k / (1 - k)

    -- ロック量 = 「デフが作れる差の上限」と「空転側で決まる上限」の小さいほう。
    -- Lock = the smaller of "the diff's own limit" and "the limit set by the slipping wheel".
    local lock = math.min(k * tIn, biasMinusOne * tLow)
    -- デフのロック量(プリロード)をCSPに渡す。
    -- Hand the lock capacity (preload) to CSP.
    ac.setDifferentialPreload(lock)

    -- CSPのデバッグ表示に値を出す(動作確認用)。
    -- Show values in the CSP debug view (for checking that it works).
    ac.debug('torsen.T_in', tIn)                    -- 入力トルク / input torque
    ac.debug('torsen.T_low', tLow)                  -- 空転側のトルク / slipping-wheel torque
    ac.debug('torsen.lock', lock)                   -- ロック量 / lock capacity
    ac.debug('torsen.TBR', (1 + k) / (1 - k))       -- 今のTBR(加速で約2.64、減速で約1.99) / current TBR (about 2.64 drive, 1.99 coast)
end
