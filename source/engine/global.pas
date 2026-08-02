unit global;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, r3d, raylib, raygui, EliteUniverse, GameSounds, SkyBox, uGalaxychar;

const
  SCREEN_MENU = $0001;
  SCREEN_SPACE = $0002;
  SCREEN_STATION = $0003;

  FONT_SIZE = 14;

  MAT_OCCLUSION = 1.0;
  MAT_ROUGHESS = 0.3;
  MAT_MEATALNESS = 0.2;

  ASTEROID_MAT_OCCLUSION = 0.8;
  ASTEROID_MAT_ROUGHESS = 0.9;
  ASTEROID_MAT_MEATALNESS = 0.05;

var
  Universe: TEliteUniverse;
  GameFont: TFont;
  ExpoTexture, BgTexture: TTexture;
  PlanetTexture: TTexture;
  TargetPlanet: Integer;
  CameraPosition: TVector3;
  NewGame: Boolean;
  GameClock: Double;
  NebulaSkybox: TNebulaSkybox;
  GalaxyChar: TGalaxyChar;

function ClockToString(Seconds: Double): string;
procedure ClockAddSeconds(Seconds: Double);

procedure UnloadTextures;
procedure LoadFontWithPreset(var font: TFont; const fontPath: PChar; preset: Integer);

implementation

function ClockToString(Seconds: Double): string;
var
  TotalSeconds: Int64;
  Years, Days, Hours, Minutes, Secs: Integer;
begin
  TotalSeconds := Round(Seconds);
  Years := TotalSeconds div (365 * 86400);
  TotalSeconds := TotalSeconds mod (365 * 86400);
  Days := TotalSeconds div 86400;
  TotalSeconds := TotalSeconds mod 86400;
  Hours := TotalSeconds div 3600;
  TotalSeconds := TotalSeconds mod 3600;
  Minutes := TotalSeconds div 60;
  Secs := TotalSeconds mod 60;
  Result := Format('Y%d D%d %2.2d:%2.2d:%2.2d', [Years, Days, Hours, Minutes, Secs]);
end;

procedure ClockAddSeconds(Seconds: Double);
begin
  GameClock := GameClock + Seconds;
end;

procedure UnloadTextures;
begin
  if PlanetTexture.Id > 0 then
    UnloadTexture(PlanetTexture);
  if ExpoTexture.Id > 0 then
    UnloadTexture(ExpoTexture);
  if GameFont.texture.id > 0 then
    UnloadFont(GameFont);

   if BgTexture.Id > 0 then
    UnloadTexture(BgTexture);

end;

procedure LoadFontWithRanges(var font: TFont; const fontPath: PChar; ranges: array of Integer);
var
  i, j, totalCodepoints, rangeStart, rangeStop, currentRangeSize: Integer;
  updatedCodepoints: PInteger;
  tempFont: TFont;
begin
  if font.texture.id <> 0 then
    UnloadFont(font);

  tempFont := LoadFont(fontPath);

  totalCodepoints := 0;
  i := 0;
  while i < Length(ranges) do
  begin
    rangeStart := ranges[i];
    rangeStop := ranges[i + 1];
    totalCodepoints := totalCodepoints + (rangeStop - rangeStart + 1);
    Inc(i, 2);
  end;

  totalCodepoints := totalCodepoints + tempFont.glyphCount;
  updatedCodepoints := GetMem(totalCodepoints * SizeOf(Integer));

  try
    for i := 0 to tempFont.glyphCount - 1 do
      updatedCodepoints[i] := tempFont.glyphs[i].value;

    currentRangeSize := tempFont.glyphCount;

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

    font := LoadFontEx(fontPath, FONT_SIZE, updatedCodepoints, totalCodepoints);

  finally
    FreeMem(updatedCodepoints);
    UnloadFont(tempFont);
  end;
end;

procedure LoadFontWithPreset(var font: TFont; const fontPath: PChar; preset: Integer);
var
  ranges: array of Integer;
begin
  SetLength(ranges, 0);

  case preset of
    0:
      begin
        if font.texture.id <> 0 then
          UnloadFont(font);
        font := LoadFont(fontPath);
        Exit;
      end;
    1:
      begin
        SetLength(ranges, 4);
        ranges[0] := $00C0; ranges[1] := $017F;
        ranges[2] := $0180; ranges[3] := $024F;
      end;
    2:
      begin
        SetLength(ranges, 4);
        ranges[0] := $0370; ranges[1] := $03FF;
        ranges[2] := $1F00; ranges[3] := $1FFF;
      end;
    3:
      begin
        SetLength(ranges, 8);
        ranges[0] := $0400; ranges[1] := $04FF;
        ranges[2] := $0500; ranges[3] := $052F;
        ranges[4] := $2DE0; ranges[5] := $2DFF;
        ranges[6] := $A640; ranges[7] := $A69F;
      end;
    4:
      begin
        SetLength(ranges, 18);
        ranges[0]  := $4E00; ranges[1]  := $9FFF;
        ranges[2]  := $3400; ranges[3]  := $4DBF;
        ranges[4]  := $3000; ranges[5]  := $303F;
        ranges[6]  := $3040; ranges[7]  := $309F;
        ranges[8]  := $30A0; ranges[9]  := $30FF;
        ranges[10] := $31F0; ranges[11] := $31FF;
        ranges[12] := $FF00; ranges[13] := $FFEF;
        ranges[14] := $AC00; ranges[15] := $D7AF;
        ranges[16] := $1100; ranges[17] := $11FF;
      end;
  end;

  LoadFontWithRanges(font, fontPath, ranges);
end;

end.
