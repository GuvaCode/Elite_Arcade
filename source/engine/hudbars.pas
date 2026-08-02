unit HudBars;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Math, raylib, raymath, global;

const
  BAR_SHADER_FS =
  '#version 330' + #10 +
  '' + #10 +
  'in vec2 fragTexCoord;' + #10 +
  'in vec4 fragColor;' + #10 +
  '' + #10 +
  'uniform sampler2D texture0;' + #10 +
  'uniform vec4 colDiffuse;' + #10 +
  '' + #10 +
  'out vec4 finalColor;' + #10 +
  '' + #10 +
  'uniform vec4 rectangle;' + #10 +
  'uniform vec4 radius;' + #10 +
  'uniform vec4 color;' + #10 +
  'uniform float shadowRadius;' + #10 +
  'uniform vec2 shadowOffset;' + #10 +
  'uniform float shadowScale;' + #10 +
  'uniform vec4 shadowColor;' + #10 +
  'uniform float borderThickness;' + #10 +
  'uniform vec4 borderColor;' + #10 +
  '' + #10 +
  'float RoundedRectangleSDF(vec2 fragCoord, vec2 center, vec2 halfSize, vec4 r)' + #10 +
  '{' + #10 +
  '    vec2 d = fragCoord - center;' + #10 +
  '    r.xy = (d.y > 0.0) ? r.xy : r.zw;' + #10 +
  '    r.x  = (d.x < 0.0) ? r.x  : r.y;' + #10 +
  '    vec2 dist = abs(d) - halfSize + r.x;' + #10 +
  '    return min(max(dist.x, dist.y), 0.0) + length(max(dist, 0.0)) - r.x;' + #10 +
  '}' + #10 +
  '' + #10 +
  'void main()' + #10 +
  '{' + #10 +
  '    vec4 texelColor = texture(texture0, fragTexCoord);' + #10 +
  '    vec2 fragCoord = gl_FragCoord.xy;' + #10 +
  '' + #10 +
  '    vec2 halfSize = rectangle.zw * 0.5;' + #10 +
  '    vec2 center = rectangle.xy + halfSize;' + #10 +
  '    float recSDF = RoundedRectangleSDF(fragCoord, center, halfSize, radius);' + #10 +
  '' + #10 +
  '    vec2 shadowHalfSize = halfSize * shadowScale;' + #10 +
  '    vec2 shadowCenter = center + shadowOffset;' + #10 +
  '    float shadowSDF = RoundedRectangleSDF(fragCoord, shadowCenter, shadowHalfSize, radius);' + #10 +
  '' + #10 +
  '    float recFactor = smoothstep(1.0, 0.0, recSDF);' + #10 +
  '    float shadowFactor = smoothstep(shadowRadius, 0.0, shadowSDF);' + #10 +
  '    float borderFactor = smoothstep(0.0, 1.0, recSDF + borderThickness) * recFactor;' + #10 +
  '' + #10 +
  '    vec4 recColor = vec4(color.rgb, color.a * recFactor);' + #10 +
  '    vec4 shadowCol = vec4(shadowColor.rgb, shadowColor.a * shadowFactor);' + #10 +
  '    vec4 borderCol = vec4(borderColor.rgb, borderColor.a * borderFactor);' + #10 +
  '' + #10 +
  '    finalColor = mix(mix(shadowCol, recColor, recColor.a), borderCol, borderCol.a);' + #10 +
  '}'
  ;

const
  UI_BAR_WIDTH    = 150;
  UI_BAR_HEIGHT   = 20;
  UI_BAR_PADDING  = 20;
  UI_BAR_GAP      = 10;
  UI_BAR_CORNER   = 5.0;

type
  TBarData = record
    Caption: string;
    Value, MaxValue: Single;
    BarColor: TColorB;
  end;

  THudBars = class
  private
    FShader: TShader;
    FRectLoc, FRadiusLoc, FColorLoc: Integer;
    FShadowRadiusLoc, FShadowOffsetLoc, FShadowScaleLoc, FShadowColorLoc: Integer;
    FBorderThicknessLoc, FBorderColorLoc: Integer;

    procedure DrawBar(x, y, w, h: Integer; fillPercent: Single;
      const barColor: TColorB; cornerRadius: Single);
  public
    constructor Create;
    destructor Destroy; override;

    procedure DrawShieldBar(x, y: Integer; shieldCur, shieldMax: Single);
    procedure DrawHullBar(x, y: Integer; hullCur, hullMax: Single);
    procedure DrawSpeedBar(x, y: Integer; speedCur, speedMax: Single);
    procedure DrawLaserBar(x, y: Integer; laserHeat, laserMax: Single);
    procedure DrawMissileIndicator(x, y, index, total, loaded: Integer; isActive: Boolean);
    procedure DrawClockPanel(x, y, w, h: Integer);
    procedure DrawClockPanelColored(x, y, w, h: Integer; const BorderColor: TColorB);
  end;

implementation

constructor THudBars.Create;
begin
  inherited Create;
  FShader := LoadShaderFromMemory(nil, PChar(BAR_SHADER_FS));
  FRectLoc := GetShaderLocation(FShader, 'rectangle');
  FRadiusLoc := GetShaderLocation(FShader, 'radius');
  FColorLoc := GetShaderLocation(FShader, 'color');
  FShadowRadiusLoc := GetShaderLocation(FShader, 'shadowRadius');
  FShadowOffsetLoc := GetShaderLocation(FShader, 'shadowOffset');
  FShadowScaleLoc := GetShaderLocation(FShader, 'shadowScale');
  FShadowColorLoc := GetShaderLocation(FShader, 'shadowColor');
  FBorderThicknessLoc := GetShaderLocation(FShader, 'borderThickness');
  FBorderColorLoc := GetShaderLocation(FShader, 'borderColor');
end;

destructor THudBars.Destroy;
begin
  UnloadShader(FShader);
  inherited Destroy;
end;

procedure THudBars.DrawBar(x, y, w, h: Integer; fillPercent: Single;
  const barColor: TColorB; cornerRadius: Single);
var
  sh: Integer;
  rectValues: array[0..3] of Single;
  radiusValues: array[0..3] of Single;
  colorValues: array[0..3] of Single;
  borderColorValues: array[0..3] of Single;
  shadowColorValues: array[0..3] of Single;
  shadowOffsetValues: array[0..1] of Single;
  shadowRadiusVal, shadowScaleVal, borderThicknessVal: Single;
  fillW: Integer;
begin
  sh := GetScreenHeight;

  // ---------- Background (dark) ----------
  rectValues[0] := Single(x);
  rectValues[1] := Single(sh - y - h);
  rectValues[2] := Single(w);
  rectValues[3] := Single(h);
  SetShaderValue(FShader, FRectLoc, @rectValues[0], SHADER_UNIFORM_VEC4);

  radiusValues[0] := cornerRadius;
  radiusValues[1] := cornerRadius;
  radiusValues[2] := cornerRadius;
  radiusValues[3] := cornerRadius;
  SetShaderValue(FShader, FRadiusLoc, @radiusValues[0], SHADER_UNIFORM_VEC4);

  // Dark background
  colorValues[0] := 0.16;
  colorValues[1] := 0.16;
  colorValues[2] := 0.16;
  colorValues[3] := 0.85;
  SetShaderValue(FShader, FColorLoc, @colorValues[0], SHADER_UNIFORM_VEC4);

  // Shadow
  shadowColorValues[0] := 0.0;
  shadowColorValues[1] := 0.0;
  shadowColorValues[2] := 0.0;
  shadowColorValues[3] := 0.35;
  SetShaderValue(FShader, FShadowColorLoc, @shadowColorValues[0], SHADER_UNIFORM_VEC4);
  shadowRadiusVal := 6.0;
  SetShaderValue(FShader, FShadowRadiusLoc, @shadowRadiusVal, SHADER_UNIFORM_FLOAT);
  shadowOffsetValues[0] := 0.0;
  shadowOffsetValues[1] := 0.0;
  SetShaderValue(FShader, FShadowOffsetLoc, @shadowOffsetValues[0], SHADER_UNIFORM_VEC2);
  shadowScaleVal := 1.0;
  SetShaderValue(FShader, FShadowScaleLoc, @shadowScaleVal, SHADER_UNIFORM_FLOAT);

  // Border
  borderColorValues[0] := Single(barColor.r) / 255.0;
  borderColorValues[1] := Single(barColor.g) / 255.0;
  borderColorValues[2] := Single(barColor.b) / 255.0;
  borderColorValues[3] := 0.7;
  SetShaderValue(FShader, FBorderColorLoc, @borderColorValues[0], SHADER_UNIFORM_VEC4);
  borderThicknessVal := 1.5;
  SetShaderValue(FShader, FBorderThicknessLoc, @borderThicknessVal, SHADER_UNIFORM_FLOAT);

  BeginShaderMode(FShader);
    DrawRectangle(x - 8, y - 8, w + 16, h + 16, WHITE);
  EndShaderMode();

  // ---------- Fill ----------
  if fillPercent > 0.0 then
  begin
    fillW := Min(Round(w * fillPercent), w);

    rectValues[2] := Single(fillW);
    SetShaderValue(FShader, FRectLoc, @rectValues[0], SHADER_UNIFORM_VEC4);

    colorValues[0] := Single(barColor.r) / 255.0;
    colorValues[1] := Single(barColor.g) / 255.0;
    colorValues[2] := Single(barColor.b) / 255.0;
    colorValues[3] := 0.9;
    SetShaderValue(FShader, FColorLoc, @colorValues[0], SHADER_UNIFORM_VEC4);

    // No shadow/border for fill
    shadowColorValues[3] := 0.0;
    SetShaderValue(FShader, FShadowColorLoc, @shadowColorValues[0], SHADER_UNIFORM_VEC4);
    borderColorValues[3] := 0.0;
    SetShaderValue(FShader, FBorderColorLoc, @borderColorValues[0], SHADER_UNIFORM_VEC4);

    BeginShaderMode(FShader);
      DrawRectangle(x - 8, y - 8, w + 16, h + 16, WHITE);
    EndShaderMode();
  end;
end;

procedure THudBars.DrawShieldBar(x, y: Integer; shieldCur, shieldMax: Single);
var
  pct: Single;
  col: TColorB;
begin
  if shieldMax <= 0 then Exit;
  pct := Clamp(shieldCur / shieldMax, 0.0, 1.0);
  if pct > 0.6 then col := BLUE
  else if pct > 0.3 then col := ORANGE
  else col := RED;
  DrawBar(x, y, UI_BAR_WIDTH, UI_BAR_HEIGHT, pct, col, UI_BAR_CORNER);
end;

procedure THudBars.DrawHullBar(x, y: Integer; hullCur, hullMax: Single);
var
  pct: Single;
  col: TColorB;
begin
  if hullMax <= 0 then Exit;
  pct := Clamp(hullCur / hullMax, 0.0, 1.0);
  if pct > 0.6 then col := FORESTGREEN
  else if pct > 0.3 then col := ORANGE
  else col := RED;
  DrawBar(x, y, UI_BAR_WIDTH, UI_BAR_HEIGHT, pct, col, UI_BAR_CORNER);
end;

procedure THudBars.DrawSpeedBar(x, y: Integer; speedCur, speedMax: Single);
var
  pct: Single;
  col: TColorB;
begin
  if speedMax <= 0 then Exit;
  pct := Clamp(speedCur / speedMax, 0.0, 1.0);
  if pct > 0.7 then col := RED
  else if pct > 0.4 then col := ORANGE
  else col := FORESTGREEN;
  DrawBar(x, y, UI_BAR_WIDTH, UI_BAR_HEIGHT, pct, col, UI_BAR_CORNER);
end;

procedure THudBars.DrawLaserBar(x, y: Integer; laserHeat, laserMax: Single);
var
  pct: Single;
  col: TColorB;
begin
  if laserMax <= 0 then Exit;
  pct := Clamp(laserHeat / laserMax, 0.0, 1.0);
  if laserHeat >= laserMax then col := RED
  else if laserHeat >= 85 then col := RED
  else if laserHeat > 50 then col := ORANGE
  else col := FORESTGREEN;
  DrawBar(x, y, UI_BAR_WIDTH, UI_BAR_HEIGHT, pct, col, UI_BAR_CORNER);
end;

procedure THudBars.DrawMissileIndicator(x, y, index, total, loaded: Integer; isActive: Boolean);
var
  mw, gap, px: Integer;
  missileColor: TColorB;
begin
  mw := 20;
  gap := 8;
  px := x + index * (mw + gap);

  if index < loaded then
  begin
    if isActive then
      missileColor := RED
    else
      missileColor := ColorCreate(200, 40, 40, 255);
  end
  else
    missileColor := ColorCreate(50, 50, 50, 255);

  DrawBar(px, y, mw, UI_BAR_HEIGHT, 1.0, missileColor, UI_BAR_CORNER);
end;

procedure THudBars.DrawClockPanel(x, y, w, h: Integer);
var
  sh: Integer;
  rectValues: array[0..3] of Single;
  radiusValues: array[0..3] of Single;
  colorValues: array[0..3] of Single;
  borderColorValues: array[0..3] of Single;
  shadowColorValues: array[0..3] of Single;
  shadowOffsetValues: array[0..1] of Single;
  shadowRadiusVal, shadowScaleVal, borderThicknessVal: Single;
begin
  sh := GetScreenHeight;

  rectValues[0] := Single(x);
  rectValues[1] := Single(sh - y - h);
  rectValues[2] := Single(w);
  rectValues[3] := Single(h);
  SetShaderValue(FShader, FRectLoc, @rectValues[0], SHADER_UNIFORM_VEC4);

  radiusValues[0] := UI_BAR_CORNER;
  radiusValues[1] := UI_BAR_CORNER;
  radiusValues[2] := UI_BAR_CORNER;
  radiusValues[3] := UI_BAR_CORNER;
  SetShaderValue(FShader, FRadiusLoc, @radiusValues[0], SHADER_UNIFORM_VEC4);

  colorValues[0] := 0.16;
  colorValues[1] := 0.16;
  colorValues[2] := 0.16;
  colorValues[3] := 0.85;
  SetShaderValue(FShader, FColorLoc, @colorValues[0], SHADER_UNIFORM_VEC4);

  shadowColorValues[0] := 0.0;
  shadowColorValues[1] := 0.0;
  shadowColorValues[2] := 0.0;
  shadowColorValues[3] := 0.35;
  SetShaderValue(FShader, FShadowColorLoc, @shadowColorValues[0], SHADER_UNIFORM_VEC4);
  shadowRadiusVal := 6.0;
  SetShaderValue(FShader, FShadowRadiusLoc, @shadowRadiusVal, SHADER_UNIFORM_FLOAT);
  shadowOffsetValues[0] := 0.0;
  shadowOffsetValues[1] := 0.0;
  SetShaderValue(FShader, FShadowOffsetLoc, @shadowOffsetValues[0], SHADER_UNIFORM_VEC2);
  shadowScaleVal := 1.0;
  SetShaderValue(FShader, FShadowScaleLoc, @shadowScaleVal, SHADER_UNIFORM_FLOAT);

  borderColorValues[0] := 0.3;
  borderColorValues[1] := 0.5;
  borderColorValues[2] := 0.8;
  borderColorValues[3] := 0.6;
  SetShaderValue(FShader, FBorderColorLoc, @borderColorValues[0], SHADER_UNIFORM_VEC4);
  borderThicknessVal := 1.5;
  SetShaderValue(FShader, FBorderThicknessLoc, @borderThicknessVal, SHADER_UNIFORM_FLOAT);

  BeginShaderMode(FShader);
    DrawRectangle(x - 8, y - 8, w + 16, h + 16, WHITE);
  EndShaderMode();
end;

procedure THudBars.DrawClockPanelColored(x, y, w, h: Integer; const BorderColor: TColorB);
var
  sh: Integer;
  rectValues: array[0..3] of Single;
  radiusValues: array[0..3] of Single;
  colorValues: array[0..3] of Single;
  borderColorValues: array[0..3] of Single;
  shadowColorValues: array[0..3] of Single;
  shadowOffsetValues: array[0..1] of Single;
  shadowRadiusVal, shadowScaleVal, borderThicknessVal: Single;
begin
  sh := GetScreenHeight;

  rectValues[0] := Single(x);
  rectValues[1] := Single(sh - y - h);
  rectValues[2] := Single(w);
  rectValues[3] := Single(h);
  SetShaderValue(FShader, FRectLoc, @rectValues[0], SHADER_UNIFORM_VEC4);

  radiusValues[0] := UI_BAR_CORNER;
  radiusValues[1] := UI_BAR_CORNER;
  radiusValues[2] := UI_BAR_CORNER;
  radiusValues[3] := UI_BAR_CORNER;
  SetShaderValue(FShader, FRadiusLoc, @radiusValues[0], SHADER_UNIFORM_VEC4);

  colorValues[0] := 0.16;
  colorValues[1] := 0.16;
  colorValues[2] := 0.16;
  colorValues[3] := 0.85;
  SetShaderValue(FShader, FColorLoc, @colorValues[0], SHADER_UNIFORM_VEC4);

  shadowColorValues[0] := 0.0;
  shadowColorValues[1] := 0.0;
  shadowColorValues[2] := 0.0;
  shadowColorValues[3] := 0.35;
  SetShaderValue(FShader, FShadowColorLoc, @shadowColorValues[0], SHADER_UNIFORM_VEC4);
  shadowRadiusVal := 6.0;
  SetShaderValue(FShader, FShadowRadiusLoc, @shadowRadiusVal, SHADER_UNIFORM_FLOAT);
  shadowOffsetValues[0] := 0.0;
  shadowOffsetValues[1] := 0.0;
  SetShaderValue(FShader, FShadowOffsetLoc, @shadowOffsetValues[0], SHADER_UNIFORM_VEC2);
  shadowScaleVal := 1.0;
  SetShaderValue(FShader, FShadowScaleLoc, @shadowScaleVal, SHADER_UNIFORM_FLOAT);

  borderColorValues[0] := Single(BorderColor.r) / 255.0;
  borderColorValues[1] := Single(BorderColor.g) / 255.0;
  borderColorValues[2] := Single(BorderColor.b) / 255.0;
  borderColorValues[3] := 0.7;
  SetShaderValue(FShader, FBorderColorLoc, @borderColorValues[0], SHADER_UNIFORM_VEC4);
  borderThicknessVal := 1.5;
  SetShaderValue(FShader, FBorderThicknessLoc, @borderThicknessVal, SHADER_UNIFORM_FLOAT);

  BeginShaderMode(FShader);
    DrawRectangle(x - 8, y - 8, w + 16, h + 16, WHITE);
  EndShaderMode();
end;

end.
