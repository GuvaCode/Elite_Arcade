unit global;

{$mode ObjFPC}{$H+}

interface

uses
  r3d, raylib, EliteUniverse;

const
  SCREEN_LOAD = $0001;
  SCREEN_SPACE = $0002;

  MAX_LASER_SOUND = 10;
  MAX_HIT_SOUND = 10;

  FONT_SIZE = 16;

  // Настройка ORM параметров для всех материалов
  // Можно настроить металличность, шероховатость и т.д.
  MAT_OCCLUSION = 1.0;
  MAT_ROUGHESS = 0.3;
  MAT_MEATALNESS = 0.2;

  ASTEROID_MAT_OCCLUSION = 0.8;
  ASTEROID_MAT_ROUGHESS = 0.9;
  ASTEROID_MAT_MEATALNESS = 0.05;

var
  // Глобальные переменные для ресурсов

  // Звуки
  EngineSound: array[0..1] of TSound; // 0 - запуск двигателя 1- глушим двигатель
  EngineAmbient: TMusic;
  LaserSound: array[0..MAX_LASER_SOUND-1] of TSound; //альяс

  ShipHit: TSound; //альяс  ;
  LaserHit: TSound;
  EnergyLow: TSound;
  LaserOverheat: TSound;
  Warning: TSound;

  FXSoundVolume: Single;// 1.0 is max level

  Universe: TEliteUniverse;
  GameFont: TFont;
  ExpoTexture: TTexture;

  PlanetTexture: array[0..36] of TTexture;
 // CloudTexture: TTexture;


  procedure UnloadSounds;
  procedure UnloadTextures;
  procedure SetFXVolume(Volume: Single); // Новая процедура для установки громкости всех звуков
  procedure LoadFontWithPreset(var font: TFont; const fontPath: PChar; preset: Integer);

implementation

procedure UnloadSounds;
var i: integer;
begin
 for i:=0 to 1 do UnloadSound(EngineSound[i]);
 UnloadMusicStream(EngineAmbient);

 for i := 1 to MAX_LASER_SOUND -1 do
 UnloadSoundAlias(LaserSound[i]);
 UnloadSound(LaserSound[0]);

 UnloadSound(ShipHit);
 UnloadSound(LaserHit);
 UnloadSound(EnergyLow);
 UnloadSound(LaserOverheat);
 UnloadSound(Warning);
end;


procedure UnloadTextures;
begin
  UnloadTexture(ExpoTexture);
 // CloudTexture
end;

procedure SetFXVolume(Volume: Single);
var
  i: Integer;
begin
  FXSoundVolume := Volume;

  // Устанавливаем громкость для звуков двигателя
  for i := 0 to 1 do
    SetSoundVolume(EngineSound[i], Volume);

  // Устанавливаем громкость для лазерных звуков
  for i := 0 to MAX_LASER_SOUND - 1 do
    SetSoundVolume(LaserSound[i], Volume);

  // Устанавливаем громкость для звуков попаданий
  SetSoundVolume(ShipHit, Volume);
  SetSoundVolume(LaserHit, Volume);
  //
  SetSoundVolume(EnergyLow, Volume);
  SetSoundVolume(LaserOverheat, Volume);
  SetSoundVolume(Warning, Volume);
end;


//--------------------------------------------------------------------------------------
// Процедура загрузки шрифта с указанными Unicode диапазонами
//--------------------------------------------------------------------------------------
procedure LoadFontWithRanges(var font: TFont; const fontPath: PChar; ranges: array of Integer);
var
  i, j, totalCodepoints, rangeStart, rangeStop, currentRangeSize: Integer;
  updatedCodepoints: PInteger;
  tempFont: TFont;
begin
  // Если шрифт уже загружен, выгружаем его
  if font.texture.id <> 0 then
    UnloadFont(font);

  // Загружаем базовый шрифт с ASCII диапазоном [32-127]
  tempFont := LoadFont(fontPath);

  // Вычисляем общее количество кодовых точек
  totalCodepoints := 0;
  i := 0;
  while i < Length(ranges) do
  begin
    rangeStart := ranges[i];
    rangeStop := ranges[i + 1];
    totalCodepoints := totalCodepoints + (rangeStop - rangeStart + 1);
    Inc(i, 2);
  end;

  // Добавляем базовые ASCII символы
  totalCodepoints := totalCodepoints + tempFont.glyphCount;

  // Выделяем память для массива кодовых точек
  updatedCodepoints := GetMem(totalCodepoints * SizeOf(Integer));

  try
    // Копируем существующие кодовые точки (ASCII)
    for i := 0 to tempFont.glyphCount - 1 do
      updatedCodepoints[i] := tempFont.glyphs[i].value;

    currentRangeSize := tempFont.glyphCount;

    // Добавляем новые кодовые точки из указанных диапазонов
    i := 0;
    while i < Length(ranges) do
    begin
      rangeStart := ranges[i];
      rangeStop := ranges[i + 1];

      for j := rangeStart to rangeStop do
      begin
        updatedCodepoints[currentRangeSize] := j;
        Inc(currentRangeSize);
      end;

      Inc(i, 2);
    end;

    // Загружаем шрифт со всеми кодовыми точками
    font := LoadFontEx(fontPath, FONT_SIZE, updatedCodepoints, totalCodepoints);

  finally
    FreeMem(updatedCodepoints);
    UnloadFont(tempFont);
  end;
end;

//--------------------------------------------------------------------------------------
// Упрощенная процедура загрузки шрифта с предопределенными диапазонами
//--------------------------------------------------------------------------------------
procedure LoadFontWithPreset(var font: TFont; const fontPath: PChar; preset: Integer);
var
  ranges: array of Integer;
begin
  SetLength(ranges, 0);

  case preset of
    0: // Только ASCII
      begin
        // Базовый диапазон уже загружается по умолчанию
        if font.texture.id <> 0 then
          UnloadFont(font);
        font := LoadFont(fontPath);
        Exit;
      end;

    1: // Европейские языки
      begin
        SetLength(ranges, 4);
        ranges[0] := $00C0; ranges[1] := $017F; // Latin-1 Supplement + Latin Extended-A
        ranges[2] := $0180; ranges[3] := $024F; // Latin Extended-B
      end;

    2: // Греческий
      begin
        SetLength(ranges, 4);
        ranges[0] := $0370; ranges[1] := $03FF; // Greek and Coptic
        ranges[2] := $1F00; ranges[3] := $1FFF; // Greek Extended
      end;

    3: // Кириллица
      begin
        SetLength(ranges, 8);
        ranges[0] := $0400; ranges[1] := $04FF; // Cyrillic
        ranges[2] := $0500; ranges[3] := $052F; // Cyrillic Supplement
        ranges[4] := $2DE0; ranges[5] := $2DFF; // Cyrillic Extended-A
        ranges[6] := $A640; ranges[7] := $A69F; // Cyrillic Extended-B
      end;

    4: // CJK (китайский, японский, корейский)
      begin
        SetLength(ranges, 18);
        ranges[0]  := $4E00; ranges[1]  := $9FFF;  // CJK Unified Ideographs
        ranges[2]  := $3400; ranges[3]  := $4DBF;  // CJK Unified Ideographs Extension A
        ranges[4]  := $3000; ranges[5]  := $303F;  // CJK Symbols and Punctuation
        ranges[6]  := $3040; ranges[7]  := $309F;  // Hiragana
        ranges[8]  := $30A0; ranges[9]  := $30FF;  // Katakana
        ranges[10] := $31F0; ranges[11] := $31FF;  // Katakana Phonetic Extensions
        ranges[12] := $FF00; ranges[13] := $FFEF;  // Halfwidth and Fullwidth Forms
        ranges[14] := $AC00; ranges[15] := $D7AF;  // Hangul Syllables
        ranges[16] := $1100; ranges[17] := $11FF;  // Hangul Jamo
      end;
  end;

  LoadFontWithRanges(font, fontPath, ranges);
end;




end.
