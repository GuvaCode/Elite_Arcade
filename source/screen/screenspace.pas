unit ScreenSpace;

{$mode ObjFPC}{$H+}

interface

uses
  RayLib, RayMath, Classes, SysUtils,
  ScreenManager, SpaceEngine, SkyBox,
  DigestMath, r3d, Math, EliteUniverse,
  uPlanet, uStation, uSpaceShip, uAiShips, uAsteroid, uMissle, radar, GameSounds, uRadio, ScreenStation, uPlanetChart;

type
  { TScreenSpace }

  TScreenSpace = class(TGameScreen)
  private
    Engine: TSpaceEngine;
    FDebug: Boolean;
    NebulaSkybox: TNebulaSkybox;
    PlayerShip: TPlayerShip;
    AI: TAiShip;
    FRadar: TRadar;
    Camera: TSpaceCamera;
    Station, Hermit: TSpaceStation;
    DockTrigger, DockTriggerHermit: TStationDockTrigger;
    Planet: TPlanet;
    FSpaceGenerated: Boolean;
    FInitDone: Boolean;
    FDockCooldown: Single;
    FPoliceSpawnCooldown: Single;
    FRadioChatter: TRadioChatter;
    FLastPlanetIndex: Integer;
    FCameFromStation: Boolean;
    FLastDockedStation: TSpaceStation;
  public
    procedure GenerateSpace(Cleaning: Boolean);
    procedure Init; override;
    procedure Shutdown; override;
    procedure Update(MoveCount: Single); override;
    procedure Render; override;
    procedure Show; override;
    procedure Hide; override;
    property Debug: Boolean read FDebug write FDebug;
  end;

implementation

uses global;

{ TScreenSpace }

procedure TScreenSpace.GenerateSpace(Cleaning: Boolean);
var
  StationClass: TStationClass;
  i, j: Integer;
  BoulderCount, AsteroidCount, FarAsteroidCount: Integer;
  Radius: Single;
  Angle: Single;
  PolarAngle: Single;
  YOffset: Single;
  Position: TVector3;
  FarAsteroidPos: TVector3;
  StationDir: TVector3;
  PlanetRadius: Single;
  StationDist: Single;
  SunDir: TVector3;
  SunDist: Single;
begin
  SetFXVolume(50);


  if FSpaceGenerated and not Cleaning then
    Exit;

  if Cleaning then
  begin
    if Assigned(Engine) then
      Engine.Clear;
    Station := nil;
    Hermit := nil;
    DockTrigger := nil;
    DockTriggerHermit := nil;
    Planet := nil;
    PlayerShip := nil;
    FRadar := nil;
    if Assigned(NebulaSkybox) then
      FreeAndNil(NebulaSkybox);
    if Assigned(FRadioChatter) then
      FreeAndNil(FRadioChatter);
    FSpaceGenerated := False;
  end;

  // Planet at origin (reference point, like Oolite)
  if Planet = nil then
  begin
    Planet := TPlanet.Create(Engine, Universe.GetCurrentPlanetIndex);
    Planet.Position := Vector3Create(0, 0, 0);
  end;

  PlanetRadius := 120.0;

  // Station: 2 * planet_radius from planet, random direction (like Oolite)
  if Station = nil then
  begin
    case Universe.GetStationType(Universe.GetCurrentPlanetIndex) of
      stCoriolis: StationClass := stcCoriolis;
      stDodecahedron: StationClass := stcDodo;
      stIcosahedron: StationClass := stcIco;
    end;
    Station := TSpaceStation.Create(Engine, StationClass);
    StationDist := 2.0 * PlanetRadius;
    Angle := Random * 2 * PI;
    PolarAngle := ArcCos(2 * Random - 1);
    StationDir := Vector3Create(
      Sin(PolarAngle) * Cos(Angle),
      Cos(PolarAngle),
      Sin(PolarAngle) * Sin(Angle)
    );
    Station.Position := Vector3Add(Planet.Position,
      Vector3Scale(StationDir, StationDist));
    Station.Update(0.016);
  end;

  if DockTrigger = nil then
  begin
    DockTrigger := TStationDockTrigger.Create(Engine);
    DockTrigger.Position := Station.Position;
  end;

  if Hermit = nil then
  begin
    Hermit := TSpaceStation.Create(Engine, stcHermit);
    Hermit.Position := Vector3Add(Planet.Position,
      Vector3Scale(StationDir, -StationDist));
    Hermit.Update(0.016);
    if DockTriggerHermit = nil then
    begin
      DockTriggerHermit := TStationDockTrigger.Create(Engine);
      DockTriggerHermit.Position := Hermit.Position;
      DockTriggerHermit.SphereRadius := 3.0;
    end;
  end;

  if NebulaSkybox = nil then
  begin
    NebulaSkybox := TNebulaSkybox.Create(GetScreenWidth, GetScreenHeight);
    NebulaSkybox.SetNebulaIndex(Universe.GetCurrentPlanetIndex);
  end;

  if PlayerShip = nil then
  begin
    PlayerShip := TPlayerShip.Create(Engine, scCobraMk3);
    PlayerShip.TrailColor := BLUE;
    PlayerShip.LaserClass := lcMilitary;
    PlayerShip.MaxSpeed := 40;
    PlayerShip.ShipType := traider;
    if Cleaning and Assigned(Station) then
      PlayerShip.Position := Vector3Add(Station.Position,
        Vector3Create(GetRandomValue(50, -50), GetRandomValue(25, -25), -500));  // игрок после прыжка
  end;

  if FRadar = nil then
  begin
    FRadar := TRadar.Create(Engine);
    FRadar.SetPlayer(PlayerShip);
    FRadar.MaxRange := 100;
    FRadar.RadarSize := 240;
  end;

  if Engine.Count < 120 then
  begin
    for i := 0 to 9 do
    begin
      AI := TAiShip.Create(Engine, scFerdelance);
      AI.ShipType := Traider;
      AI.LaserColor := GREEN;
      AI.LaserClass := lcMilitary;
      AI.ClearPatrolPoints;
      AI.Position := Vector3Create(
        Station.Position.x + GetRandomValue(-500, 500),
        Station.Position.y + GetRandomValue(-500, 500),
        Station.Position.z + GetRandomValue(-500, 500)
      );
      for j := 0 to 7 do
        AI.AddPatrolPoint(Vector3Create(
          Station.Position.x + GetRandomValue(-500, 500),
          Station.Position.y + GetRandomValue(-500, 500),
          Station.Position.z + GetRandomValue(-500, 500)
        ));
      AI.AddPatrolPoint(Station.ToPoint);

      AI.JumpToPatrolPoint(GetRandomValue(0,7));
      AI.MaxSpeed := 25;// todo
      AI.ShipRaiting := AboveAverage;
    end;

    for i := 0 to 2 do
    begin
      AI := TAiShip.Create(Engine, scViper);
      AI.ShipType := Police;
      AI.LaserColor := ColorCreate(128, 0, 255, 255);
      AI.LaserClass := lcMilitary;
      AI.ClearPatrolPoints;
      AI.Position := Vector3Create(
        Station.Position.x + GetRandomValue(-50, 50),
        Station.Position.y + GetRandomValue(-25, 25),
        Station.Position.z + GetRandomValue(-50, 50)
      );
      for j := 0 to 8 do
        AI.AddPatrolPoint(Vector3Create(
          Station.Position.x + GetRandomValue(-150, 150),
          Station.Position.y + GetRandomValue(-150, 150),
          Station.Position.z + GetRandomValue(-150, 150)
        ));
      AI.MaxSpeed := 25;// todo
      AI.ShipRaiting := Competent;
    end;
  end;

  if FRadioChatter = nil then
    FRadioChatter := TRadioChatter.Create('data/sound/radio/');

  FSpaceGenerated := True;
end;

procedure TScreenSpace.Init;
begin
  TraceLog(LOG_INFO,'TScreenSpace.Init called');
  FInitDone := False;
  FSpaceGenerated := False;
  FDebug := False;
  FDockCooldown := 0.0;
  FPoliceSpawnCooldown := 0.0;
  FLastPlanetIndex := -1;
  FCameFromStation := False;

  Engine := TSpaceEngine.Create;

  Engine.CrosshairFar.Create('data/models/UI/crosshair2.gltf');
  Engine.CrosshairNear.Create('data/models/UI/crosshair.gltf');
  Engine.MouseForFly := False;
  Engine.MouseXInversion := False;

  Camera := TSpaceCamera.Create(True, 50);
  SetMousePosition(GetScreenWidth div 2, GetScreenHeight div 2);
  //Universe.SetCurrentPlanet(GetRandomValue(0, GALAXY_SIZE -1));
  FInitDone := True;
  TraceLog(LOG_INFO,'TScreenSpace.Init completed');
end;

procedure TScreenSpace.Shutdown;
begin
  TraceLog(LOG_INFO,'TScreenSpace.Shutdown called');
  if Assigned(FRadioChatter) then
    FreeAndNil(FRadioChatter);
  if Assigned(Engine) then
    Engine.Free;
  if Assigned(NebulaSkybox) then
    NebulaSkybox.Free;
  if Assigned(Camera) then
    Camera.Free;
end;

procedure TScreenSpace.Update(MoveCount: Single);
var
  i: Integer;
  actor: TSpaceActor;
  dist, bestDist: Single;
  nearestPos: TVector3;
  ThreatCount, PoliceCount: Integer;
  NearObject: Boolean;
  ii: Integer;
begin
  if not FInitDone then Exit;

  if FDockCooldown > 0 then
    FDockCooldown := FDockCooldown - MoveCount;

  if IsKeyReleased(KEY_R) then
  begin
    Universe.SetCurrentPlanet(GetRandomValue(0,255));
    if Assigned(NebulaSkybox) then
      NebulaSkybox.SetNebulaIndex(Universe.GetCurrentPlanetIndex);
    if Assigned(Planet) then
      Planet.SetPlanetIndex(Universe.GetCurrentPlanetIndex);
  end;

  if IsKeyReleased(KEY_P) then
    FDebug := not FDebug;

  if Assigned(PlayerShip) and IsKeyReleased(KEY_L) then
    PlayerShip.EnableLight := not PlayerShip.EnableLight;

  if IsKeyReleased(KEY_TAB) then
    ExitScreen(SCREEN_PLANETCHART);

  if IsKeyReleased(KEY_G) then
  begin
    if TargetPlanet < 0 then
    begin
      PlaySound(NoSystem);
    end
    else
    begin
      NearObject := False;
      for ii := 0 to Engine.Count - 1 do
      begin
        if (Engine.Items[ii] <> nil) and (Engine.Items[ii] <> PlayerShip) and
           not Engine.Items[ii].IsDead and
           (Vector3Distance(PlayerShip.Position, Engine.Items[ii].Position) < 100.0) then
        begin
          NearObject := True;
          Break;
        end;
      end;
      if NearObject then
        PlaySound(HypAbort)
      else if Universe.JumpToPlanet(TargetPlanet) then
      begin
        TargetPlanet := -1;
        FLastPlanetIndex := Universe.GetCurrentPlanetIndex;
        GenerateSpace(True);
      end;
    end;
  end;

  if (FDockCooldown <= 0) and Assigned(PlayerShip) then
  begin
    if Assigned(DockTrigger) and
       (Vector3Distance(PlayerShip.Position, DockTrigger.Position) < DockTrigger.SphereRadius) then
    begin
      FDockCooldown := 1.0;
      FCameFromStation := True;
      FLastDockedStation := Station;
      ExitScreen(SCREEN_STATION);
      Exit;
    end;
    if Assigned(DockTriggerHermit) and
       (Vector3Distance(PlayerShip.Position, DockTriggerHermit.Position) < DockTriggerHermit.SphereRadius) then
    begin
      FDockCooldown := 1.0;
      FCameFromStation := True;
      FLastDockedStation := Hermit;
      ExitScreen(SCREEN_STATION);
      Exit;
    end;
  end;

  if Assigned(NebulaSkybox) then
    NebulaSkybox.Update;

  if Assigned(Engine) then
  begin
    Engine.Update(MoveCount, PlayerShip.Position);
    Engine.ClearDeadActor;
    Engine.Collision;
    Engine.ApplyInputToShip(PlayerShip, 0.2);
  end;

  if Assigned(Engine) and Assigned(Station) then
  begin
    FPoliceSpawnCooldown := FPoliceSpawnCooldown - MoveCount;
    if FPoliceSpawnCooldown <= 0 then
    begin
      ThreatCount := 0;
      PoliceCount := 0;
      for i := 0 to Engine.Count - 1 do
      begin
        actor := Engine.Items[i];
        if (actor = nil) or actor.IsDead then Continue;
        if (actor.ShipType = Pirate) or (actor.ShipType = Wanted) then
        begin
          if Vector3Distance(actor.Position, Station.Position) < 200 then
            Inc(ThreatCount);
        end
        else if actor.ShipType = Police then
        begin
          Inc(PoliceCount);
          if (not actor.DoCollision) and (Vector3Distance(actor.Position, Station.Position) > 10.0) then
            actor.DoCollision := True;
        end;
      end;

      if (ThreatCount > 0) and (PoliceCount < ThreatCount) then
      begin
        AI := TAiShip.Create(Engine, scViper);
        AI.ShipType := Police;
        AI.LaserColor := ColorCreate(128, 0, 255, 255);
        AI.LaserClass := lcMilitary;
        AI.MaxSpeed := 25;
        AI.ShipRaiting := Competent;
        AI.AttackTarget(nil);
        FPoliceSpawnCooldown := 3.0;
      end
      else
        FPoliceSpawnCooldown := 2.0;
    end;
  end;

  if Assigned(FRadioChatter) and Assigned(PlayerShip) and Assigned(Engine) then
  begin
    bestDist := 100000.0;
    nearestPos := PlayerShip.Position;
    for i := 0 to Engine.Count - 1 do
    begin
      actor := Engine.Items[i];
      if (actor <> nil) and (actor <> PlayerShip) and (actor is TAiShip) and not actor.IsDead then
      begin
        dist := Vector3Distance(PlayerShip.Position, actor.Position);
        if dist < bestDist then
        begin
          bestDist := dist;
          nearestPos := actor.Position;
        end;
      end;
    end;
    FRadioChatter.Update(nearestPos, PlayerShip.Position, GetFrameTime);
  end;

  if Assigned(PlayerShip) and PlayerShip.IsDead then
  begin
    if Assigned(Camera) and (Camera.GetPosition.x <> 0) then
    begin
      Camera.MoveTo(
        Vector3Create(0, 0, -10),
        Vector3Create(0, 0, 0),
        Vector3Create(0, 1, 0),
        MoveCount * 0.3
      );
    end
    else if Assigned(Camera) and Assigned(Planet) then
      Camera.FollowActorInDistace(Planet, MoveCount, 90);
  end
  else if Assigned(Camera) and Assigned(PlayerShip) then
  begin
    Camera.FollowActor(PlayerShip, MoveCount);
    if Assigned(Engine) then
    begin
      Engine.CrosshairFar.PositionCrosshairOnActor(PlayerShip, 20);
      Engine.CrosshairNear.PositionCrosshairOnActor(PlayerShip, 15);
    end;
  end;

  if Assigned(Engine) then
    Engine.ClearDeadActor;
end;

procedure TScreenSpace.Render;
var
  TextPos: TVector2;
begin
  inherited Render;

  if not Assigned(Engine) or not Assigned(Camera) then Exit;

  if FDebug then
  begin
    Engine.Render(Camera, True, True, PlayerShip.Velocity, False);

    BeginMode3D(Camera.Camera);
      if Assigned(PlayerShip) and PlayerShip.EnableLight then
        R3D_DrawLightDebug(PlayerShip.Searchlight);
      if Assigned(NebulaSkybox) then
        R3D_DrawLightDebug(NebulaSkybox.SunLight);
    EndMode3D;

    DrawFPS(10, 10);
    TextPos := Vector2Create(10, 60);

    if Assigned(NebulaSkybox) then
    begin
      DrawTextEx(GameFont, PChar(TextFormat('Seed: %.3f', NebulaSkybox.Seed)), TextPos, FONT_SIZE, 1, BLUE);
      TextPos.y := TextPos.y + FONT_SIZE + 10;
      DrawTextEx(GameFont, PChar('Light Dir X: ' + FormatFloat('0.00', NebulaSkybox.SunDirection.x)), TextPos, FONT_SIZE, 1, BLUE);
      TextPos.y := TextPos.y + FONT_SIZE;
      DrawTextEx(GameFont, PChar('Light Dir Y: ' + FormatFloat('0.00', NebulaSkybox.SunDirection.y)), TextPos, FONT_SIZE, 1, BLUE);
      TextPos.y := TextPos.y + FONT_SIZE;
      DrawTextEx(GameFont, PChar('Light Dir Z: ' + FormatFloat('0.00', NebulaSkybox.SunDirection.z)), TextPos, FONT_SIZE, 1, BLUE);
      TextPos.y := TextPos.y + FONT_SIZE + 10;
    end;

    if Assigned(PlayerShip) then
    begin
      DrawTextEx(GameFont, PChar('Ship X: ' + FormatFloat('0.00', PlayerShip.Position.x)), TextPos, FONT_SIZE, 1, BLUE);
      TextPos.y := TextPos.y + FONT_SIZE;
      DrawTextEx(GameFont, PChar('Ship Y: ' + FormatFloat('0.00', PlayerShip.Position.y)), TextPos, FONT_SIZE, 1, BLUE);
      TextPos.y := TextPos.y + FONT_SIZE;
      DrawTextEx(GameFont, PChar('Ship Z: ' + FormatFloat('0.00', PlayerShip.Position.z)), TextPos, FONT_SIZE, 1, BLUE);
      TextPos.y := TextPos.y + FONT_SIZE + 10;
      DrawTextEx(GameFont, PChar('Ship speed: ' + FormatFloat('0.00', PlayerShip.GetSpeed)), TextPos, FONT_SIZE, 1, BLUE);
      TextPos.y := TextPos.y + FONT_SIZE + 10;
    end;

    DrawTextEx(GameFont, PChar('Current Planet: ' + Universe.GetPlanetName(Universe.GetCurrentPlanetIndex)), TextPos, FONT_SIZE, 1, BLUE);
    TextPos.y := TextPos.y + FONT_SIZE + 10;
    DrawTextEx(GameFont, PChar('Planet Type: ' + Universe.GetPlanetTypeName(Universe.GetCurrentPlanetIndex)), TextPos, FONT_SIZE, 1, BLUE);
    TextPos.y := TextPos.y + FONT_SIZE + 10;

    if Assigned(Engine) then
      DrawTextEx(GameFont, PChar('Engine Object Count: ' + IntToStr(Engine.Count - 1)), TextPos, FONT_SIZE, 1, BLUE);

    TextPos.y := TextPos.y + FONT_SIZE + 10;
    if Assigned(PlayerShip) then
      DrawTextEx(GameFont, PChar('RayInter: ' + IntToStr(PlayerShip.RayIntersection)), TextPos, FONT_SIZE, 1, BLUE);
  end
  else if Assigned(PlayerShip) and not PlayerShip.IsDead then
  begin
    Engine.Render(Camera, False, False, PlayerShip.Velocity, False);
    PlayerShip.DrawUI;
    if Assigned(FRadar) then
      FRadar.Draw(Self.Camera);
  end
  else if Assigned(Engine) then
    Engine.Render(Camera, False, False, Vector3Zero, False);

  DrawFPS(10, 10);
end;

procedure TScreenSpace.Show;
begin
  inherited Show;
  HideCursor;
  TraceLog(LOG_INFO,'TScreenSpace.Show called');

  if not FSpaceGenerated then
    GenerateSpace(True)
  else if (FLastPlanetIndex >= 0) and
          (Universe.GetCurrentPlanetIndex <> FLastPlanetIndex) then
    GenerateSpace(True)
  else
    TraceLog(LOG_INFO,'Space already generated, skipping GenerateSpace');

  FLastPlanetIndex := Universe.GetCurrentPlanetIndex;

  if FCameFromStation and Assigned(PlayerShip) and Assigned(FLastDockedStation) then
  begin
    PlayerShip.Position := Vector3Add(FLastDockedStation.DockSpavnPoint,
      Vector3Create(0, 0, +4));
    FCameFromStation := False;
    FLastDockedStation := nil;
  end;
end;

procedure TScreenSpace.Hide;
begin
  inherited Hide;
  TraceLog(LOG_INFO,'TScreenSpace.Hide called');
end;

end.
