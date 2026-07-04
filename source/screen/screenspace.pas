unit ScreenSpace;

{$mode ObjFPC}{$H+}

interface

uses
  RayLib, RayMath, Classes, SysUtils,
  ScreenManager, SpaceEngine, SkyBox,
  DigestMath, r3d, Math, EliteUniverse,
  uPlanet, uStation, uSpaceShip, uAiShips, uAsteroid, uMissle, radar, GameSounds, uRadio;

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
    Planet: TPlanet;
    FSpaceGenerated: Boolean;  // Флаг, чтобы генерировать космос только один раз
    FInitDone: Boolean;        // Флаг однократной инициализации
    FRadioChatter: TRadioChatter;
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
  i: Integer;
  BoulderCount, AsteroidCount, FarAsteroidCount: Integer;
  Radius: Single;
  Angle: Single;
  PolarAngle: Single;
  YOffset: Single;
  Position: TVector3;
  FarAsteroidPos: TVector3;
begin
 // // // Writeln('GenerateSpace called, Cleaning=', Cleaning, ', FSpaceGenerated=', FSpaceGenerated);
  SetFXVolume(10);
  //Universe.SetCurrentPlanet(Universe.FindPlanetByName('ALAZA'));
   Universe.SetCurrentPlanet(GetRandomValue(0, GALAXY_SIZE -1));
  // Защита от повторной генерации
  if FSpaceGenerated and not Cleaning then
  begin
  //  // // Writeln('Space already generated, skipping...');
    Exit;
  end;

  if Cleaning then
  begin
  //  // // Writeln('Clearing existing space objects...');
    if Assigned(Engine) then
      Engine.Clear;
    Station := nil;
    Hermit := nil;
    FSpaceGenerated := False;
  end;

  // Станции
  if Station = nil then
  begin
   // // // Writeln('Creating station...');
    case Universe.GetStationType(Universe.GetCurrentPlanetIndex) of
      stCoriolis: StationClass := stcCoriolis;
      stDodecahedron: StationClass := stcDodo;
      stIcosahedron: StationClass := stcIco;
    end;
    Station := TSpaceStation.Create(Engine, StationClass);
  end;

  // Станция Hermit
  {if Hermit = nil then
  begin
    // // Writeln('Creating Hermit station and asteroids...');
    Hermit := TSpaceStation.Create(Engine, stcHermit);
    Hermit.Position := Vector3Create(150, 50, 100);

    // Генерируем булыжники вокруг Hermit
   { BoulderCount := 40;
    for i := 0 to BoulderCount - 1 do
    begin
      Radius := 15 + Random * 25;
      Angle := Random * 2 * PI;
      YOffset := (Random - 0.5) * 30;
      Position := Vector3Create(
        Hermit.Position.x + Cos(Angle) * Radius,
        Hermit.Position.y + YOffset,
        Hermit.Position.z + Sin(Angle) * Radius
      );
      TBoulder.Create(Engine, GetRandomValue(1, 9), Position);
    end;

    // Генерируем астероиды вокруг Hermit
    AsteroidCount := Random(2) + 1;
    for i := 0 to AsteroidCount - 1 do
    begin
      Radius := 30 + Random * 50;
      Angle := Random * 2 * PI;
      YOffset := (Random - 0.5) * 50;
      Position := Vector3Create(
        Hermit.Position.x + Cos(Angle) * Radius,
        Hermit.Position.y + YOffset,
        Hermit.Position.z + Sin(Angle) * Radius
      );
      TAsteroid.Create(Engine, GetRandomValue(1, 15), Position);
    end;

    // Генерируем дальние астероиды
    FarAsteroidCount := 30;
    FarAsteroidPos := Vector3Create(0, 0, 0);

    for i := 0 to FarAsteroidCount - 1 do
    begin
      Radius := 500 + Random * 2000;
      Angle := Random * 2 * PI;
      PolarAngle := ArcCos(2 * Random - 1);
      Position := Vector3Create(
        FarAsteroidPos.x + Radius * Sin(PolarAngle) * Cos(Angle),
        FarAsteroidPos.y + Radius * Cos(PolarAngle),
        FarAsteroidPos.z + Radius * Sin(PolarAngle) * Sin(Angle)
      );
      TAsteroid.Create(Engine, GetRandomValue(1, 15), Position);
    end;}
  end; }



  // Небула
  if NebulaSkybox = nil then
  begin
    //// // Writeln('Creating nebula skybox...');
    NebulaSkybox := TNebulaSkybox.Create(GetScreenWidth, GetScreenHeight);
    NebulaSkybox.SetNebulaIndex(Universe.GetCurrentPlanetIndex);
  end;

  // Планета
  if Planet = nil then
  begin
    //// // Writeln('Creating planet...');
    Planet := TPlanet.Create(Engine, Universe.GetCurrentPlanetIndex);
  end;

  // Корабль игрока
  if PlayerShip = nil then
  begin
    //// // Writeln('Creating player ship...');
    PlayerShip := TPlayerShip.Create(Engine, scCobraMk3);
    PlayerShip.TrailColor := BLUE;
    PlayerShip.LaserClass := lcMilitary;
    PlayerShip.MaxSpeed := 40;
    PlayerShip.ShipType := Traider;
  end;

  // Радар
  if FRadar = nil then
  begin
    //// // Writeln('Creating radar...');
    FRadar := TRadar.Create(Engine);
    FRadar.SetPlayer(PlayerShip);
    FRadar.MaxRange := 100;
    FRadar.RadarSize := 240;
  end;

  // AI корабли - создаем только если их нет
  if Engine.Count < 30 then
  begin
    //// // Writeln('Creating AI ships...');
    {for i := 0 to 9 do
    begin
      AI := TAiShip.Create(Engine, scViper);
      AI.ShipType := Police;
      AI.LaserColor := BLUE;
      AI.LaserClass := lcMilitary;
      AI.ClearPatrolPoints;
      AI.Position := Vector3Create(GetRandomValue(10,100), GetRandomValue(10,100), GetRandomValue(10,100));
      AI.AddPatrolPoint(Vector3Create(GetRandomValue(-150,150), GetRandomValue(-200,200), GetRandomValue(50,50)));
      AI.AddPatrolPoint(Vector3Create(GetRandomValue(-100,100), GetRandomValue(-100,100), GetRandomValue(150,-150)));
      AI.MaxSpeed := 25;
      AI.ShipRaiting := Competent;
    end;}
    {
    for i := 0 to 9 do
    begin
      AI := TAiShip.Create(Engine, scAspMk2);
      AI.ShipType := Pirate;
      AI.LaserColor := RED;
      AI.LaserClass := lcMilitary;
      AI.ClearPatrolPoints;
      AI.Position := Vector3Create(GetRandomValue(10,100), GetRandomValue(10,100), GetRandomValue(10,100));
      AI.AddPatrolPoint(Vector3Create(GetRandomValue(-150,150), GetRandomValue(-200,200), GetRandomValue(50,50)));
      AI.AddPatrolPoint(Vector3Create(GetRandomValue(-100,100), GetRandomValue(-100,100), GetRandomValue(150,-150)));
      AI.MaxSpeed := 25;
      AI.ShipRaiting := Dangerous;
    end;
   }
    for i := 0 to 14 do
    begin
      AI := TAiShip.Create(Engine, scFerdelance);
      AI.ShipType := Traider;
      AI.LaserColor := GREEN;
      AI.LaserClass := lcMilitary;
      AI.ClearPatrolPoints;
      AI.Position := Vector3Create(GetRandomValue(10,100), GetRandomValue(10,100), GetRandomValue(10,100));
      AI.AddPatrolPoint(Vector3Create(GetRandomValue(-150,150), GetRandomValue(-200,200), GetRandomValue(50,50)));
      AI.AddPatrolPoint(Vector3Create(GetRandomValue(-100,100), GetRandomValue(-100,100), GetRandomValue(150,-150)));
      AI.MaxSpeed := 15;
      AI.ShipRaiting := AboveAverage;
    end;
  end;

  // Радио-эфир
  if FRadioChatter = nil then
    FRadioChatter := TRadioChatter.Create('data/sound/radio/');

  FSpaceGenerated := True;
  //// // Writeln('GenerateSpace completed. Engine count: ', Engine.Count);
end;

procedure TScreenSpace.Init;
begin
  TraceLog(LOG_INFO,'TScreenSpace.Init called');
  FInitDone := False;
  FSpaceGenerated := False;
  FDebug := False;



  Engine := TSpaceEngine.Create;

  Engine.CrosshairFar.Create('data/models/UI/crosshair2.gltf');
  Engine.CrosshairNear.Create('data/models/UI/crosshair.gltf');
  Engine.MouseForFly := False;
  Engine.MouseXInversion := False;

  Camera := TSpaceCamera.Create(True, 50);
 // DisableCursor();
  SetMousePosition(GetScreenWidth div 2, GetScreenHeight div 2);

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
begin
  if not FInitDone then Exit;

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

  if Assigned(NebulaSkybox) then
    NebulaSkybox.Update;

  if Assigned(Engine) then
  begin
    Engine.Update(MoveCount, PlayerShip.Position);
    Engine.ClearDeadActor;
    Engine.Collision;
    Engine.ApplyInputToShip(PlayerShip, 0.2);
  end;

  // Обновление радио-эфира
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
        R3D_DrawLightDebug(PlayerShip.Searchlight);  // вместо R3D_DrawLightShape
      if Assigned(NebulaSkybox) then
        R3D_DrawLightDebug(NebulaSkybox.SunLight);   // вместо R3D_DrawLightShape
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
   TraceLog(LOG_INFO,'TScreenSpace.Show called');

  // Генерируем космос только один раз
  if not FSpaceGenerated then
    GenerateSpace(True)
  else
     TraceLog(LOG_INFO,'Space already generated, skipping GenerateSpace');
end;

procedure TScreenSpace.Hide;
begin
  inherited Hide;
   TraceLog(LOG_INFO,'TScreenSpace.Hide called');
end;

end.
