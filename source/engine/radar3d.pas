unit Radar3D;

interface

uses
  SpaceEngine, Math,
  raylib, rayMath;

type
  TWorldLabel3D = record
    Actor: TSpaceActor;
    RelativePos: TVector3;
    Distance: Single;
  end;

  TRadar3D = class
  private
    FEngine: TSpaceEngine;
    FPlayer: TSpaceActor;
    FPlanet: TSpaceActor;
    FMaxRange: Single;
    FRadarSize: Integer;
    FRadarMargin: Integer;
    FRadarColor: TColorB;
    FVisibleObjects: array of TWorldLabel3D;
    FRadarTarget: TRenderTexture2D;
    FTargetSize: Integer;
    FInitialized: Boolean;

    procedure InitTarget;
    procedure DrawSphere3D(center: TVector3);
    procedure DrawObjects3D;
    procedure DrawPlayer3D;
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
    property RadarColor: TColorB read FRadarColor write SetRadarColor;
  end;

implementation

constructor TRadar3D.Create(AEngine: TSpaceEngine);
begin
  inherited Create;
  FEngine := AEngine;
  FPlayer := nil;
  FPlanet := nil;
  FMaxRange := 100;
  FRadarSize := 240;
  FRadarMargin := 20;
  FRadarColor := ColorCreate(0, 200, 0, 200);
  FTargetSize := 256;
  FInitialized := False;
  SetLength(FVisibleObjects, 0);
end;

destructor TRadar3D.Destroy;
begin
  if FInitialized then
    UnloadRenderTexture(FRadarTarget);
  SetLength(FVisibleObjects, 0);
  inherited Destroy;
end;

procedure TRadar3D.InitTarget;
begin
  if FInitialized then Exit;
  FRadarTarget := LoadRenderTexture(FTargetSize, FTargetSize);
  FInitialized := True;
end;

procedure TRadar3D.SetPlayer(AValue: TSpaceActor);
begin
  if FPlayer = AValue then Exit;
  FPlayer := AValue;
end;

procedure TRadar3D.SetPlanet(AValue: TSpaceActor);
begin
  if FPlanet = AValue then Exit;
  FPlanet := AValue;
end;

procedure TRadar3D.SetRadarColor(Value: TColorB);
begin
  FRadarColor := Value;
end;

procedure TRadar3D.ZoomIn;
begin
  if FMaxRange < 500 then
    FMaxRange := FMaxRange + 50;
end;

procedure TRadar3D.ZoomOut;
begin
  if FMaxRange > 10 then
    FMaxRange := FMaxRange - 50;
end;

procedure TRadar3D.ResetZoom;
begin
  FMaxRange := 100;
end;

function TRadar3D.IsRadarVisibleType(ShipType: TActorType): Boolean;
begin
  Result := ShipType in [Asteroid, Police, Station, Neutral, Traider,
                         Pirate, Container, Enemy, Wanted];
end;

procedure TRadar3D.Update(Camera: TSpaceCamera);
var
  i, objCount: Integer;
  actor: TSpaceActor;
  relativePos, localPos: TVector3;
  fwd, right, up: TVector3;
  distance: Single;
begin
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

function TRadar3D.GetObjectColor(ShipType: TActorType; flash: Boolean): TColorB;
begin
  case ShipType of
    Unknow:    Result := GRAY;
    Asteroid:  Result := ColorCreate(200, 200, 200, 255);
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
    Container: Result := ColorCreate(200, 200, 200, 255);
    Enemy:     Result := ColorCreate(255, 64, 0, 255);
    Wanted:    Result := ColorCreate(255, 64, 0, 255);
  else
    Result := YELLOW;
  end;
end;

procedure TRadar3D.DrawSphere3D(center: TVector3);
var
  segs: Integer;
  c: TColorB;
begin
  segs := 12;
  c := FRadarColor;

  DrawSphereWires(center, FMaxRange, segs, segs,
    ColorCreate(c.r, c.g, c.b, 80));

  DrawCircle3D(center, FMaxRange, Vector3Create(1, 0, 0), 0,
    ColorCreate(c.r, c.g, c.b, 40));
  DrawCircle3D(center, FMaxRange, Vector3Create(0, 1, 0), 0,
    ColorCreate(c.r, c.g, c.b, 40));
  DrawCircle3D(center, FMaxRange, Vector3Create(0, 0, 1), 0,
    ColorCreate(c.r, c.g, c.b, 40));
end;

procedure TRadar3D.DrawObjects3D;
var
  i: Integer;
  worldPos, scaledPos: TVector3;
  blipColor: TColorB;
  blipSize: Single;
  flash: Boolean;
begin
  flash := (Trunc(GetTime() * 4) mod 2) = 0;

  for i := 0 to Length(FVisibleObjects) - 1 do
    with FVisibleObjects[i] do
    begin
      blipColor := GetObjectColor(Actor.ShipType, flash);

      scaledPos := Vector3Scale(RelativePos, FMaxRange / Max(Distance, 0.1));
      worldPos := Vector3Add(FPlayer.Position, scaledPos);

      blipSize := FMaxRange * 0.015;
      if Distance < FMaxRange * 0.3 then
        blipSize := blipSize * 1.5;

      DrawSphere(worldPos, blipSize, blipColor);
    end;
end;

procedure TRadar3D.DrawPlayer3D;
var
  p: TVector3;
  sz: Single;
  flash: Boolean;
  mc: TColorB;
begin
  p := FPlayer.Position;
  sz := FMaxRange * 0.02;
  flash := (Trunc(GetTime() * 3) mod 2) = 0;

  if flash then
    mc := ColorCreate(0, 255, 128, 255)
  else
    mc := ColorCreate(0, 200, 100, 200);

  DrawSphere(p, sz, mc);
  DrawSphereWires(p, sz * 2, 8, 8,
    ColorCreate(mc.r, mc.g, mc.b, 120));
end;

procedure TRadar3D.Draw(Camera: TSpaceCamera);
var
  radCam: TCamera3D;
  playerPos, camPos: TVector3;
  centerX, centerY: Integer;
  srcRect, dstRect: TRectangle;
begin
  if (FPlayer = nil) or (FEngine = nil) then Exit;

  Update(Camera);
  InitTarget;

  playerPos := FPlayer.Position;

  camPos := Vector3Create(
    playerPos.x + FMaxRange * 0.8,
    playerPos.y + FMaxRange * 1.2,
    playerPos.z - FMaxRange * 0.8
  );

  radCam.position := camPos;
  radCam.target := playerPos;
  radCam.up := Vector3Create(0, 1, 0);
  radCam.fovy := 50;
  radCam.projection := CAMERA_PERSPECTIVE;

  BeginTextureMode(FRadarTarget);
    ClearBackground(ColorCreate(0, 0, 0, 0));

    BeginBlendMode(BLEND_ALPHA);

    BeginMode3D(radCam);
      DrawSphere3D(playerPos);
      DrawObjects3D;
      DrawPlayer3D;
    EndMode3D;

    EndBlendMode;
  EndTextureMode;

  centerX := GetScreenWidth - FRadarSize div 2 - FRadarMargin;
  centerY := GetScreenHeight - (FRadarSize div 2) - FRadarMargin;

  srcRect := RectangleCreate(0, 0, FTargetSize, -FTargetSize);
  dstRect := RectangleCreate(
    centerX - FRadarSize div 2,
    centerY - FRadarSize div 2,
    FRadarSize,
    FRadarSize
  );

  DrawTexturePro(FRadarTarget.texture, srcRect, dstRect,
    Vector2Create(0, 0), 0.0, WHITE);

  DrawCircleLines(centerX, centerY, FRadarSize div 2,
    ColorCreate(FRadarColor.r, FRadarColor.g, FRadarColor.b, 200));

  DrawRectangle(centerX - 3, centerY - 3, 6, 6, FRadarColor);

  DrawText(PChar(TextFormat('%dm', Round(FMaxRange))),
    centerX - 12, centerY + (FRadarSize div 2) + 4, 8, FRadarColor);
end;

end.
