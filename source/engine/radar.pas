unit Radar;

interface

uses
  SpaceEngine, Math, SysUtils,
  raylib, rayMath,
  radarshader, HudBars;

type
  TWorldLabel = record
    Actor: TSpaceActor;
    RelativePos: TVector3;
    Distance: Single;
  end;

  TRadar = class
  private
    FEngine: TSpaceEngine;
    FPlayer: TSpaceActor;
    FPlanet: TSpaceActor;
    FMaxRange: Single;
    FRadarSize: Integer;
    FRadarMargin: Integer;
    FZoomLevel: Integer;
    FRadarColor: TColorB;
    FVisibleObjects: array of TWorldLabel;
    FShader: TShader;
    FEllipseLoc, FColorLoc: Integer;
    FShadowRadiusLoc, FShadowOffsetLoc, FShadowScaleLoc, FShadowColorLoc: Integer;
    FBorderThicknessLoc, FBorderColorLoc: Integer;
    ZoomBars: THudBars;
    procedure DrawScannerGrid(cx, cy: Integer; ww, hh: Single; cameraFovy: Single);
    procedure DrawCompass(cx, cy: Integer; compassSize: Single);
    procedure DrawLollipops(cx, cy: Integer; ww, hh, zFactor, yFactor, upscale: Single);
    function GetObjectColor(ShipType: TActorType; flash: Boolean): TColorB;
    function IsRadarVisibleType(ShipType: TActorType): Boolean;
  public
    constructor Create(AEngine: TSpaceEngine);
    destructor Destroy; override;
    procedure Update(Camera: TSpaceCamera);
    procedure Draw(Camera: TSpaceCamera);
    procedure SetPlayer(AValue: TSpaceActor);
    procedure SetPlanet(AValue: TSpaceActor);

    procedure ZoomIn;
    procedure ZoomOut;
    procedure ResetZoom;
    procedure SetRadarColor(Value: TColorB);

    property Player: TSpaceActor read FPlayer write SetPlayer;
    property Planet: TSpaceActor read FPlanet write SetPlanet;
    property MaxRange: Single read FMaxRange write FMaxRange;
    property RadarSize: Integer read FRadarSize write FRadarSize;
    property RadarMargin: Integer read FRadarMargin write FRadarMargin;
    property ZoomLevel: Integer read FZoomLevel;
    property RadarColor: TColorB read FRadarColor write SetRadarColor;
  end;

implementation

constructor TRadar.Create(AEngine: TSpaceEngine);
begin
  inherited Create;
  FEngine := AEngine;
  FPlayer := nil;
  FPlanet := nil;
  FMaxRange := 250;
  FRadarSize := 240;
  FRadarMargin := 20;
  FZoomLevel := 1;
  FRadarColor := ColorCreate(0, 200, 0, 200);
  SetLength(FVisibleObjects, 0);

  FShader := LoadShaderFromMemory(nil, PChar(RADAR_BG_SHADER_FS));
  FEllipseLoc := GetShaderLocation(FShader, 'ellipse');
  FColorLoc := GetShaderLocation(FShader, 'color');
  FShadowRadiusLoc := GetShaderLocation(FShader, 'shadowRadius');
  FShadowOffsetLoc := GetShaderLocation(FShader, 'shadowOffset');
  FShadowScaleLoc := GetShaderLocation(FShader, 'shadowScale');
  FShadowColorLoc := GetShaderLocation(FShader, 'shadowColor');
  FBorderThicknessLoc := GetShaderLocation(FShader, 'borderThickness');
  FBorderColorLoc := GetShaderLocation(FShader, 'borderColor');
  ZoomBars := THudBars.Create;
end;

destructor TRadar.Destroy;
begin
  ZoomBars.Free;
  UnloadShader(FShader);
  SetLength(FVisibleObjects, 0);
  inherited Destroy;
end;

procedure TRadar.SetPlayer(AValue: TSpaceActor);
begin
  if FPlayer = AValue then Exit;
  FPlayer := AValue;
end;

procedure TRadar.SetPlanet(AValue: TSpaceActor);
begin
  if FPlanet = AValue then Exit;
  FPlanet := AValue;
end;

procedure TRadar.SetRadarColor(Value: TColorB);
begin
  FRadarColor := Value;
end;

procedure TRadar.ZoomIn;
begin
  if FMaxRange < 500 then
    FMaxRange := FMaxRange + 50;
end;

procedure TRadar.ZoomOut;
begin
  if FMaxRange > 100 then
    FMaxRange := FMaxRange - 50;
end;

procedure TRadar.ResetZoom;
begin
  FZoomLevel := 1;
  FMaxRange := 250;
end;

function TRadar.IsRadarVisibleType(ShipType: TActorType): Boolean;
begin
  Result := ShipType in [Asteroid, Police, Station, Neutral, Traider,
                         Pirate, Container, Enemy, Wanted];
end;

procedure TRadar.Update(Camera: TSpaceCamera);
var
  i, objCount: Integer;
  actor: TSpaceActor;
  relativePos, localPos: TVector3;
  fwd, right, up: TVector3;
  distance: Single;
begin
  // Зум клавишами +/-
  if IsKeyReleased(KEY_EQUAL) or IsKeyReleased(KEY_KP_ADD) then ZoomIn;
  if IsKeyReleased(KEY_MINUS) or IsKeyReleased(KEY_KP_SUBTRACT) then ZoomOut;

  if (FPlayer = nil) or (FEngine = nil) then Exit;

  fwd  := FPlayer.GetForward();
  right := FPlayer.GetRight();
  up   := FPlayer.GetUp();

  if FPlanet = nil then
  begin
    for i := 0 to FEngine.Count - 1 do
    begin
      actor := TSpaceActor(FEngine.Items[i]);
      if (actor <> nil) and (actor.ShipType = Station) then
      begin
        FPlanet := actor;
        Break;
      end;
    end;
  end;

  objCount := 0;
  for i := 0 to FEngine.Count - 1 do
  begin
    actor := TSpaceActor(FEngine.Items[i]);
    if (actor = nil) or (actor = FPlayer) or not actor.Visible or
       not IsRadarVisibleType(actor.ShipType) then
      Continue;
    relativePos := Vector3Subtract(actor.Position, FPlayer.Position);
    if Vector3Length(relativePos) <= FMaxRange then
      Inc(objCount);
  end;

  SetLength(FVisibleObjects, objCount);
  objCount := 0;

  for i := 0 to FEngine.Count - 1 do
  begin
    actor := TSpaceActor(FEngine.Items[i]);
    if (actor = nil) or (actor = FPlayer) or not actor.Visible or
       not IsRadarVisibleType(actor.ShipType) then
      Continue;

    relativePos := Vector3Subtract(actor.Position, FPlayer.Position);
    distance := Vector3Length(relativePos);

    if distance <= FMaxRange then
    begin
      localPos.x := Vector3DotProduct(relativePos, right);
      localPos.y := Vector3DotProduct(relativePos, up);
      localPos.z := Vector3DotProduct(relativePos, fwd);

      FVisibleObjects[objCount].Actor := actor;
      FVisibleObjects[objCount].Distance := distance;
      FVisibleObjects[objCount].RelativePos := localPos;
      Inc(objCount);
    end;
  end;
end;

function TRadar.GetObjectColor(ShipType: TActorType; flash: Boolean): TColorB;
begin
  case ShipType of
    Unknow:    Result := GRAY;
    Asteroid:  Result := ColorCreate(230, 230, 230, 255);
    Police:    begin
                 if flash then
                   Result := ColorCreate(255, 0, 128, 255)
                 else
                   Result := ColorCreate(128, 0, 255, 255);
               end;
    Station:   Result := GREEN;
    Neutral:   Result := YELLOW;
    Traider:   Result := YELLOW;
    Pirate:    Result := ColorCreate(255, 64, 0, 255);
    Missle:    Result := ColorCreate(0, 255, 255, 255);
    Beacon:    begin
                 if flash then
                   Result := GREEN
                 else
                   Result := YELLOW;
               end;
    Container: Result := ColorCreate(230, 230, 230, 255);
    Enemy:     Result := ColorCreate(255, 64, 0, 255);
    Wanted:    Result := ColorCreate(255, 64, 0, 255);
  else
    Result := YELLOW;
  end;
end;

procedure TRadar.DrawScannerGrid(cx, cy: Integer; ww, hh: Single; cameraFovy: Single);
var
  gridColor, dimColor: TColorB;
  kmScan, hdiv, wdiv, h1, w1: Single;
  i, ii: Integer;
  fovTan, fovCos, fovSin: Single;
begin
  gridColor := FRadarColor;
  dimColor := ColorCreate(gridColor.r, gridColor.g, gridColor.b, 90);



  DrawLine(Round(cx - ww), Round(cy), Round(cx + ww), Round(cy),
    ColorCreate(gridColor.r, gridColor.g, gridColor.b, 140));
  DrawLine(Round(cx), Round(cy - hh), Round(cx), Round(cy + hh),
    ColorCreate(gridColor.r, gridColor.g, gridColor.b, 140));

  kmScan := 0.001 * FMaxRange / FZoomLevel;
  if kmScan > 0 then
  begin
    hdiv := hh / kmScan;
    wdiv := ww * 0.25 / kmScan;

    if wdiv < 4.0 then
    begin
      wdiv := wdiv * 2.0;
      ii := 5;
    end
    else
      ii := 1;

    i := ii;
    while (2.0 * hdiv * i) < hh do
    begin
      h1 := i * hdiv;
      w1 := wdiv;
      if (i mod 5) = 0 then
        w1 := w1 * 2.5;
      if (i mod 10) = 0 then
        w1 := w1 * 2.0;
      if w1 > 3.5 then
      begin
        DrawLine(Round(cx - w1), Round(cy + h1), Round(cx + w1), Round(cy + h1), dimColor);
        DrawLine(Round(cx - w1), Round(cy - h1), Round(cx + w1), Round(cy - h1), dimColor);
      end;
      i := i + ii;
    end;
  end;

  fovTan := math.Tan(cameraFovy * 0.5 * DEG2RAD);
  fovCos := 1.0 / Sqrt(1.0 + fovTan * fovTan);
  fovSin := fovTan * fovCos;

  DrawLine(cx, cy, Round(cx - ww * fovSin), Round(cy - hh * fovCos),
    ColorCreate(FRadarColor.r, FRadarColor.g, FRadarColor.b, 80));
  DrawLine(cx, cy, Round(cx + ww * fovSin), Round(cy - hh * fovCos),
    ColorCreate(FRadarColor.r, FRadarColor.g, FRadarColor.b, 80));

  DrawText('F', cx - 3, Round(cy - hh + 5), 8, gridColor);
  DrawText('B', cx - 3, Round(cy + hh - 12), 8, gridColor);
  DrawText('R', Round(cx + ww - 10), cy - 4, 8, gridColor);
  DrawText('L', Round(cx - ww + 4), cy - 4, 8, gridColor);

  DrawRectangle(cx - 3, cy - 3, 6, 6, gridColor);
end;

procedure TRadar.DrawCompass(cx, cy: Integer; compassSize: Single);
var
  rel, localPos, fwd, right, up: TVector3;
  px, py, dist: Single;
  blipX, blipY: Single;
  isFront: Boolean;
  blipColor, circleColor: TColorB;
  w1, w3, h1, h3: Single;
  blipRadius: Single;
  sw, sh: Integer;
  ellipseValues: array[0..3] of Single;
  colorValues: array[0..3] of Single;
  borderColorValues: array[0..3] of Single;
  shadowColorValues: array[0..3] of Single;
  shadowOffsetValues: array[0..1] of Single;
  shadowRadiusVal, shadowScaleVal, borderThicknessVal: Single;
begin
  if FPlanet = nil then Exit;

  sw := GetScreenWidth;
  sh := GetScreenHeight;

  rel := Vector3Subtract(FPlanet.Position, FPlayer.Position);
  dist := Vector3Length(rel);

  fwd  := FPlayer.GetForward();
  right := FPlayer.GetRight();
  up   := FPlayer.GetUp();

  localPos.x := Vector3DotProduct(rel, right);
  localPos.y := Vector3DotProduct(rel, up);
  localPos.z := Vector3DotProduct(rel, fwd);

  w1 := compassSize * 0.125;
  w3 := compassSize * 0.375;
  h1 := compassSize * 0.125;
  h3 := compassSize * 0.375;

  // Compass background ellipse via shader
  ellipseValues[0] := Single(cx);
  ellipseValues[1] := Single(sh - cy);
  ellipseValues[2] := Single(compassSize);
  ellipseValues[3] := Single(compassSize);
  SetShaderValue(FShader, FEllipseLoc, @ellipseValues[0], SHADER_UNIFORM_VEC4);

  colorValues[0] := 0.0;
  colorValues[1] := 0.0;
  colorValues[2] := 0.0;
  colorValues[3] := 0.55;
  SetShaderValue(FShader, FColorLoc, @colorValues[0], SHADER_UNIFORM_VEC4);

  shadowColorValues[0] := 0.0;
  shadowColorValues[1] := 0.0;
  shadowColorValues[2] := 0.0;
  shadowColorValues[3] := 0.4;
  SetShaderValue(FShader, FShadowColorLoc, @shadowColorValues[0], SHADER_UNIFORM_VEC4);
  shadowRadiusVal := 6.0;
  SetShaderValue(FShader, FShadowRadiusLoc, @shadowRadiusVal, SHADER_UNIFORM_FLOAT);
  shadowOffsetValues[0] := 0.0;
  shadowOffsetValues[1] := 0.0;
  SetShaderValue(FShader, FShadowOffsetLoc, @shadowOffsetValues[0], SHADER_UNIFORM_VEC2);
  shadowScaleVal := 1.0;
  SetShaderValue(FShader, FShadowScaleLoc, @shadowScaleVal, SHADER_UNIFORM_FLOAT);

  borderColorValues[0] := Single(FRadarColor.r) / 255.0;
  borderColorValues[1] := Single(FRadarColor.g) / 255.0;
  borderColorValues[2] := Single(FRadarColor.b) / 255.0;
  borderColorValues[3] := 0.8;
  SetShaderValue(FShader, FBorderColorLoc, @borderColorValues[0], SHADER_UNIFORM_VEC4);
  borderThicknessVal := 1.5;
  SetShaderValue(FShader, FBorderThicknessLoc, @borderThicknessVal, SHADER_UNIFORM_FLOAT);

  BeginShaderMode(FShader);
    DrawRectangle(Round(cx - compassSize - 8), Round(cy - compassSize - 8),
                  Round(compassSize * 2 + 16), Round(compassSize * 2 + 16), WHITE);
  EndShaderMode();

  DrawLine(Round(cx - w1), cy, Round(cx - w3), cy,
    ColorCreate(FRadarColor.r, FRadarColor.g, FRadarColor.b, 128));
  DrawLine(Round(cx + w1), cy, Round(cx + w3), cy,
    ColorCreate(FRadarColor.r, FRadarColor.g, FRadarColor.b, 128));
  DrawLine(cx, Round(cy - h1), cx, Round(cy - h3),
    ColorCreate(FRadarColor.r, FRadarColor.g, FRadarColor.b, 128));
  DrawLine(cx, Round(cy + h1), cx, Round(cy + h3),
    ColorCreate(FRadarColor.r, FRadarColor.g, FRadarColor.b, 128));

  if dist > 0.001 then
  begin
    px := localPos.x / dist;
    py := localPos.y / dist;
  end
  else
  begin
    px := 0;
    py := 0;
  end;

  blipX := cx + px * compassSize * 0.4;
  blipY := cy - py * compassSize * 0.4;

  isFront := localPos.z > 0;
  blipRadius := compassSize * 0.2;

  if isFront then
  begin
    circleColor := GREEN;
    blipColor := ColorCreate(0, 255, 0, 190);
    DrawCircle(Round(blipX), Round(blipY), Round(blipRadius), blipColor);
    DrawCircleLines(Round(blipX), Round(blipY), Round(blipRadius), circleColor);
  end
  else
  begin
    circleColor := RED;
    DrawCircleLines(Round(blipX), Round(blipY), Round(blipRadius), circleColor);
  end;

  //DrawText('PLN', cx - 9, Round(cy - compassSize - 12), 7, FRadarColor);
  //DrawText(PChar(TextFormat('%.0f', dist)), cx - 8, Round(cy + compassSize + 4), 7, FRadarColor);
end;

procedure TRadar.DrawLollipops(cx, cy: Integer; ww, hh, zFactor, yFactor, upscale: Single);
var
  i: Integer;
  x1, y1, y2: Single;
  blipX, blipY, groundY: Single;
  color, tailColor: TColorB;
  dx, dy, val, s: Single;
  flash: Boolean;
begin
  flash := (Trunc(GetTime() * 4) mod 2) = 0;

  for i := 0 to Length(FVisibleObjects) - 1 do
    with FVisibleObjects[i] do
    begin
      if Distance > FMaxRange then Continue;

      color := GetObjectColor(Actor.ShipType, flash);

      x1 := RelativePos.x * upscale;
      y1 := zFactor * RelativePos.z * upscale;
      y2 := y1 + yFactor * RelativePos.y * upscale;

      blipX := cx + x1;
      blipY := cy - y2;
      groundY := cy - y1;

      dx := blipX - cx;
      dy := blipY - cy;
      val := (dx / ww) * (dx / ww) + (dy / hh) * (dy / hh);
      if val > 1.0 then
      begin
        s := 1.0 / Sqrt(val);
        blipX := cx + dx * s;
        blipY := cy + dy * s;
        groundY := cy + (groundY - cy) * s;
      end;

      DrawRectangle(Round(blipX - 2), Round(blipY), 5, 3,
        ColorCreate(color.r, color.g, color.b, 255));

      tailColor := ColorCreate(color.r, color.g, color.b, Round(color.a * 0.3333));
      if Round(blipY) <> Round(groundY) then
        DrawRectangle(Round(blipX), Round(Min(blipY, groundY)), 2,
          Round(Abs(blipY - groundY)), tailColor);
    end;
end;

procedure TRadar.Draw(Camera: TSpaceCamera);
var
  centerX, centerY: Integer;
  radiusX, radiusY: Integer;
  ww, hh, zFactor, yFactor, upscale: Single;
  ellipseValues: array[0..3] of Single;
  colorValues: array[0..3] of Single;
  shadowColorValues: array[0..3] of Single;
  borderColorValues: array[0..3] of Single;
  shadowOffsetValues: array[0..1] of Single;
  sw, sh: Integer;
  shadowRadiusVal, shadowScaleVal, borderThicknessVal: Single;
  ZoomText: string;
  ZoomX, ZoomY, ZoomW, ZoomH: Integer;

begin
  if (FPlayer = nil) or (FEngine = nil) then Exit;

  Update(Camera);

  sw := GetScreenWidth;
  sh := GetScreenHeight;

  centerX := sw - FRadarSize div 2 - FRadarMargin;
  centerY := sh - (FRadarSize div 4) - FRadarMargin;
  radiusX := FRadarSize div 2;
  radiusY := FRadarSize div 4;

  ww := radiusX * 1.0;
  hh := radiusY * 1.0;

  zFactor := hh / ww;
  yFactor := 1.0 - Sqrt(zFactor);
  upscale := ww / FMaxRange;

  // Ellipse: (centerX, centerY, radiusX, radiusY) in screen coords
  // Flip Y for shader (gl_FragCoord is bottom-up)
  ellipseValues[0] := Single(centerX);
  ellipseValues[1] := Single(sh - centerY);
  ellipseValues[2] := Single(radiusX);
  ellipseValues[3] := Single(radiusY);
  SetShaderValue(FShader, FEllipseLoc, @ellipseValues[0], SHADER_UNIFORM_VEC4);

  colorValues[0] := 0.0;
  colorValues[1] := 0.0;
  colorValues[2] := 0.0;
  colorValues[3] := 0.55;
  SetShaderValue(FShader, FColorLoc, @colorValues[0], SHADER_UNIFORM_VEC4);

  shadowColorValues[0] := 0.0;
  shadowColorValues[1] := 0.0;
  shadowColorValues[2] := 0.0;
  shadowColorValues[3] := 0.6;
  SetShaderValue(FShader, FShadowColorLoc, @shadowColorValues[0], SHADER_UNIFORM_VEC4);
  shadowRadiusVal := 6.0;
  SetShaderValue(FShader, FShadowRadiusLoc, @shadowRadiusVal, SHADER_UNIFORM_FLOAT);
  shadowOffsetValues[0] := 0.0;
  shadowOffsetValues[1] := 0.0;
  SetShaderValue(FShader, FShadowOffsetLoc, @shadowOffsetValues[0], SHADER_UNIFORM_VEC2);
  shadowScaleVal := 1.0;
  SetShaderValue(FShader, FShadowScaleLoc, @shadowScaleVal, SHADER_UNIFORM_FLOAT);

  borderColorValues[0] := Single(FRadarColor.r) / 255.0;
  borderColorValues[1] := Single(FRadarColor.g) / 255.0;
  borderColorValues[2] := Single(FRadarColor.b) / 255.0;
  borderColorValues[3] := 0.7;
  SetShaderValue(FShader, FBorderColorLoc, @borderColorValues[0], SHADER_UNIFORM_VEC4);
  borderThicknessVal := 2.0;
  SetShaderValue(FShader, FBorderThicknessLoc, @borderThicknessVal, SHADER_UNIFORM_FLOAT);

  BeginShaderMode(FShader);
    DrawRectangle(centerX - radiusX - 10, centerY - radiusY - 10,
                  radiusX * 2 + 20, radiusY * 2 + 20, WHITE);
  EndShaderMode();

  DrawScannerGrid(centerX, centerY, ww, hh, Camera.GetFovy);
  DrawLollipops(centerX, centerY, ww, hh, zFactor, yFactor, upscale);
  DrawCompass(centerX - radiusX - 40, centerY, 18);

  ZoomText := 'Zoom: ' + FloatToStrF(FMaxRange / 100.0, ffFixed, 4, 1);
  ZoomX := centerX - radiusX - 60;
  ZoomY := centerY + 34;
  ZoomW := 55;
  ZoomH := 22;


  try
    ZoomBars.DrawClockPanelColored(ZoomX, ZoomY, ZoomW, ZoomH, FRadarColor);
    DrawText(PChar(ZoomText), ZoomX + 6, ZoomY + 6, 8, FRadarColor);
  finally
  ///
  end;
end;

end.
