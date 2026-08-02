unit ScreenSpace;

{$mode ObjFPC}{$H+}

interface

uses
  RayLib, RayMath, Classes, SysUtils,
  ScreenManager, SpaceEngine, SkyBox,
  DigestMath, r3d, Math, EliteUniverse,
  uPlanet, uStation, uSpaceShip, uAiShips, uAsteroid, uMissle, radar, GameSounds, GameGraphics, uRadio, ScreenStation, uHyperjump,
  uLocalChart, uGalaxychar, HudBars, uequipment;

type
  { TScreenSpace }

  TScreenSpace = class(TGameScreen)
  private
    Engine: TSpaceEngine;
    FDebug: Boolean;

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
    FHyperjump: THyperjumpEffect;
    FPendingGeneration: Boolean;
    FExitPending: Boolean;
    FCountdownActive: Boolean;
    FCountdownIndex: Integer;
    FCountdownDelay: Single;
    FPrevHyperjumpPhase: Integer;
    FHideUI: Boolean;
    FBaseShowDust: Boolean;
    FLocalChart: TLocalChart;

  public
    procedure GenerateSpace(Cleaning: Boolean; IsNewGame: Boolean);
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

procedure TScreenSpace.GenerateSpace(Cleaning: Boolean; IsNewGame: Boolean);
var
  StationClass: TStationClass;
  i, j, k: Integer;
  Radius: Single;
  Angle: Single;
  PolarAngle: Single;
  Position: TVector3;
  StationDir: TVector3;
  PlanetRadius: Single;
  StationDist: Single;
  Gov, Econ: Integer;
  LawLevel: Integer;
  PirateCount, PoliceCount, TraderCount, AsteroidCount, BoulderCount: Integer;
  CompanionCount: Integer;
  PatrolPoints: array of TVector3;
  AllPirates: array of TAiShip;
  AllCompanions: array of array of TAiShip;
  AllPiratePatrols: array of array of TVector3;
  PirateGroupCount: Integer;
  BestGroup, BestPoint, BestIdx: Integer;
  BestDist, d: Single;
  PirateShipClass: TShipClass;
  rr: Single;
  SpawnRadius: Single;
  SpawnAngle, SpawnPolar: Single;
  SpawnDist: Single;
  SpawnY: Single;
  SpawnPos: TVector3;
  HermitDist, ClusterCount: Integer;
begin
  // Запускаем случайную фоновую музыку
  PlayRandomMusic;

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
    FreeAndNil(FRadar);
    if Assigned(NebulaSkybox) then
      FreeAndNil(NebulaSkybox);
    if Assigned(FRadioChatter) then
      FreeAndNil(FRadioChatter);
    FSpaceGenerated := False;
  end;

  // Planet at origin
  if Planet = nil then
  begin
    Planet := TPlanet.Create(Engine, Universe.GetCurrentPlanetIndex);
    Planet.Position := Vector3Create(0, 0, 0);
  end;

  PlanetRadius := 120.0;

  // Station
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

    PlayerShip.ShipType := traider; //
    //Universe.SetCash(99999999);


    if Cleaning and Assigned(Station) then
    begin
      // Игрок появляется в зоне пиратов (900-1000 от планеты)
      SpawnDist := 900 + Random(100);
      SpawnAngle := Random * 2 * PI;
      SpawnPolar := ArcCos(2 * Random - 1);
      SpawnPos := Vector3Create(
        Sin(SpawnPolar) * Cos(SpawnAngle),
        Cos(SpawnPolar),
        Sin(SpawnPolar) * Sin(SpawnAngle)
      );

      if IsNewGame then PlayerShip.Position := Station.DockSpavnPoint // если новая игра то спавн на базе
      else
      PlayerShip.Position := Vector3Add(Planet.Position, Vector3Scale(SpawnPos, SpawnDist));

    end;
  end;

  if FRadar = nil then
  begin
    FRadar := TRadar.Create(Engine);
    FRadar.SetPlayer(PlayerShip);
    FRadar.MaxRange := 100;
    FRadar.RadarSize := 240;
  end;

  if Engine.Count < 200 then
  begin
    // --- Определяем параметры планеты ---
    Gov := Universe.GetCurrentPlanet.Government;
    Econ := Universe.GetCurrentPlanet.Economy;

    // Law level: Government 0 (Anarchy) = 0, Government 7 (Corporate) = 7
    LawLevel := Gov;

    // Пираты: больше при низком уровне закона
    case LawLevel of
      0: PirateCount := 8;   // Anarchy
      1: PirateCount := 6;   // Feudal
      2: PirateCount := 4;   // Multi-gov
      3: PirateCount := 3;   // Dictatorship
      4: PirateCount := 2;   // Communist
      5: PirateCount := 2;   // Confederacy
      6: PirateCount := 1;   // Democracy
      7: PirateCount := 0;   // Corporate State
    end;

    // Полиция: больше при высоком уровне закона
    case LawLevel of
      0: PoliceCount := 0;
      1: PoliceCount := 1;
      2: PoliceCount := 2;
      3: PoliceCount := 2;
      4: PoliceCount := 3;
      5: PoliceCount := 3;
      6: PoliceCount := 4;
      7: PoliceCount := 5;
    end;

    // Трейдеры: больше на богатых планетах
    TraderCount := 3 + ((7 - Econ) div 2);

    // Астероиды: больше на индустриальных планетах (0-3), меньше на с/х (4-7)
    if Econ <= 3 then
      AsteroidCount := 8 + Random(5)
    else
      AsteroidCount := 2 + Random(3);

    // Булыжники: вместе с астероидами
    BoulderCount := AsteroidCount div 2;

    // Зерно: маршруты пиратов и хермит постоянны для каждой планеты
    RandSeed := Universe.GetCurrentPlanetIndex * 7919;

    // --- Пираты (вдоль торгового маршрута, 800-1900 от планеты) ---
    PirateGroupCount := 0;
    SetLength(AllPirates, 0);
    SetLength(AllCompanions, 0);
    SetLength(AllPiratePatrols, 0);
    for i := 0 to PirateCount - 1 do
    begin
      // Генерируем маршрут для базового пирата
      SetLength(PatrolPoints, 0);
      for j := 0 to 3 do
      begin
        SpawnAngle := Random * 2 * PI;
        SpawnPolar := ArcCos(2 * Random - 1);
        SpawnDist := 800 + Random(200);
        SpawnPos := Vector3Create(
          Sin(SpawnPolar) * Cos(SpawnAngle),
          Cos(SpawnPolar),
          Sin(SpawnPolar) * Sin(SpawnAngle)
        );
        SetLength(PatrolPoints, Length(PatrolPoints) + 1);
        PatrolPoints[High(PatrolPoints)] := Vector3Add(Planet.Position, Vector3Scale(SpawnPos, SpawnDist));
      end;

      // Базовый пират — случайный класс
      rr := GetRandomValue(0, 999) / 1000.0;
      if rr < 0.05 then
        PirateShipClass := scKrait       // 5% — бедный, очень редко
      else if rr < 0.20 then
        PirateShipClass := scFerdelance  // 15% — редко
      else if rr < 0.40 then
        PirateShipClass := scCobraMk3    // 20% — элитный, высокий рейтинг
      else
        PirateShipClass := scAspMk2;     // 60% — основной пират

      AI := TAiShip.Create(Engine, PirateShipClass);
      AI.ShipType := Pirate;
      AI.LaserColor := RED;
      case PirateShipClass of
        scFerdelance: AI.LaserClass := lcBeam;
        scKrait:      AI.LaserClass := TShipLaserClass(GetRandomValue(0, 2));
      else
        AI.LaserClass := lcPulse;
      end;
      AI.ClearPatrolPoints;
      SpawnDist := 800 + Random(200);
      SpawnAngle := Random * 2 * PI;
      SpawnPolar := ArcCos(2 * Random - 1);
      SpawnPos := Vector3Create(
        Sin(SpawnPolar) * Cos(SpawnAngle),
        Cos(SpawnPolar),
        Sin(SpawnPolar) * Sin(SpawnAngle)
      );
      AI.Position := Vector3Add(Planet.Position, Vector3Scale(SpawnPos, SpawnDist));
      for k := 0 to High(PatrolPoints) do
        AI.AddPatrolPoint(PatrolPoints[k]);
      AI.AddPatrolPoint(Station.ToPoint);
      AI.JumpToPatrolPoint(0);
     // AI.MaxSpeed := 25;
      case PirateShipClass of
        scCobraMk3:   AI.ShipRating := ratDeadly;
        scFerdelance: AI.ShipRating := ratDangerous;
        scKrait:      AI.ShipRating := ratPoor;
      else
        AI.ShipRating := ratCompetent;
      end;

      // Сохраняем группу
      SetLength(AllPirates, PirateGroupCount + 1);
      AllPirates[PirateGroupCount] := AI;
      SetLength(AllPiratePatrols, PirateGroupCount + 1);
      SetLength(AllPiratePatrols[PirateGroupCount], Length(PatrolPoints));
      for k := 0 to High(PatrolPoints) do
        AllPiratePatrols[PirateGroupCount][k] := PatrolPoints[k];
      SetLength(AllCompanions, PirateGroupCount + 1);
      SetLength(AllCompanions[PirateGroupCount], 0);

      // 0-2 напарника с тем же маршрутом
      CompanionCount := Random(3);
      for j := 0 to CompanionCount - 1 do
      begin
        rr := GetRandomValue(0, 999) / 1000.0;
        if rr < 0.05 then
          PirateShipClass := scKrait
        else if rr < 0.20 then
          PirateShipClass := scFerdelance
        else if rr < 0.40 then
          PirateShipClass := scCobraMk3
        else
          PirateShipClass := scAspMk2;

        AI := TAiShip.Create(Engine, PirateShipClass);
        AI.ShipType := Pirate;
        AI.LaserColor := RED;
        case PirateShipClass of
          scFerdelance: AI.LaserClass := lcBeam;
          scKrait:      AI.LaserClass := TShipLaserClass(GetRandomValue(0, 2));
        else
          AI.LaserClass := lcPulse;
        end;
        AI.ClearPatrolPoints;
        SpawnDist := 15 + Random(25);
        SpawnAngle := Random * 2 * PI;
        SpawnPolar := ArcCos(2 * Random - 1);
        SpawnPos := Vector3Create(
          Sin(SpawnPolar) * Cos(SpawnAngle),
          Cos(SpawnPolar),
          Sin(SpawnPolar) * Sin(SpawnAngle)
        );
        AI.Position := Vector3Add(AllPirates[PirateGroupCount].Position, Vector3Scale(SpawnPos, SpawnDist));
        for k := 0 to High(PatrolPoints) do
          AI.AddPatrolPoint(PatrolPoints[k]);
        AI.AddPatrolPoint(Station.ToPoint);
        AI.JumpToPatrolPoint(0);
        AI.MaxSpeed := 25;
        case PirateShipClass of
          scCobraMk3:   AI.ShipRating := ratDeadly;
          scFerdelance: AI.ShipRating := ratDangerous;
          scKrait:      AI.ShipRating := ratPoor;
        else
          AI.ShipRating := ratAverage;
        end;
        SetLength(AllCompanions[PirateGroupCount], Length(AllCompanions[PirateGroupCount]) + 1);
        AllCompanions[PirateGroupCount][High(AllCompanions[PirateGroupCount])] := AI;
      end;

      PirateGroupCount := PirateGroupCount + 1;
    end;

    // Переносим группу пиратов чей маршрут ближе всего к игроку
    if (PirateGroupCount > 0) and Assigned(PlayerShip) then
    begin
      BestGroup := 0;
      BestPoint := 0;
      BestDist := 1e30;
      for i := 0 to PirateGroupCount - 1 do
      begin
        for j := 0 to High(AllPiratePatrols[i]) do
        begin
          d := Vector3Distance(PlayerShip.Position, AllPiratePatrols[i][j]);
          if d < BestDist then
          begin
            BestDist := d;
            BestGroup := i;
            BestPoint := j;
          end;
        end;
      end;
      // Переносим базового пирата на ближайшую точку маршрута
      AI := AllPirates[BestGroup];
      AI.ClearPatrolPoints;
      for k := 0 to High(AllPiratePatrols[BestGroup]) do
        AI.AddPatrolPoint(AllPiratePatrols[BestGroup][k]);
      AI.AddPatrolPoint(Station.ToPoint);
      AI.JumpToPatrolPoint(BestPoint);
      // Переносим напарников рядом с базовым
      for j := 0 to High(AllCompanions[BestGroup]) do
      begin
        AI := AllCompanions[BestGroup][j];
        AI.ClearPatrolPoints;
        for k := 0 to High(AllPiratePatrols[BestGroup]) do
          AI.AddPatrolPoint(AllPiratePatrols[BestGroup][k]);
        AI.AddPatrolPoint(Station.ToPoint);
        AI.JumpToPatrolPoint(BestPoint);
        SpawnDist := 15 + Random(25);
        SpawnAngle := Random * 2 * PI;
        SpawnPolar := ArcCos(2 * Random - 1);
        SpawnPos := Vector3Create(
          Sin(SpawnPolar) * Cos(SpawnAngle),
          Cos(SpawnPolar),
          Sin(SpawnPolar) * Sin(SpawnAngle)
        );
        AI.Position := Vector3Add(AllPirates[BestGroup].Position, Vector3Scale(SpawnPos, SpawnDist));
      end;
    end;

    // --- Хермит вдоль пиратского маршрута (только в системах с высоким количеством пиратов) ---
    if (Hermit = nil) and (PirateCount >= 4) then
    begin
      Hermit := TSpaceStation.Create(Engine, stcHermit);
      HermitDist := 800 + Random(200);
      Hermit.Position := Vector3Add(Planet.Position,
        Vector3Scale(StationDir, HermitDist));
      Hermit.Update(0.016);
      if DockTriggerHermit = nil then
      begin
        DockTriggerHermit := TStationDockTrigger.Create(Engine);
        DockTriggerHermit.Position := Hermit.Position;
        DockTriggerHermit.SphereRadius := 3.0;
      end;
      ClusterCount := 8 + Random(8);
      for i := 0 to ClusterCount - 1 do
      begin
        SpawnAngle := Random * 2 * PI;
        SpawnPolar := ArcCos(2 * Random - 1);
        SpawnDist := 30 + Random(80);
        SpawnPos := Vector3Create(
          Sin(SpawnPolar) * Cos(SpawnAngle),
          Cos(SpawnPolar),
          Sin(SpawnPolar) * Sin(SpawnAngle)
        );
        Position := Vector3Add(Hermit.Position, Vector3Scale(SpawnPos, SpawnDist));
        TAsteroid.Create(Engine, 1 + Random(4), Position);
      end;
    end;

    // --- Трейдеры (вокруг станции, 200-600) ---
    for i := 0 to TraderCount - 1 do
    begin
      rr := GetRandomValue(0, 999) / 1000.0;
      if rr < 0.10 then
        AI := TAiShip.Create(Engine, scFerdelance)  // 10% — редко
      else if rr < 0.40 then
        AI := TAiShip.Create(Engine, scCobraMk3)    // 30% — хороший
      else
        AI := TAiShip.Create(Engine, scPython);      // 60% — основной

      AI.ShipType := Traider;
      AI.LaserColor := GREEN;
      case AI.ShipClass of
        scFerdelance: AI.LaserClass := lcBeam;
      else
        AI.LaserClass := lcPulse;
      end;
      AI.ClearPatrolPoints;
      SpawnDist := 200 + Random(400);
      SpawnAngle := Random * 2 * PI;
      SpawnPolar := ArcCos(2 * Random - 1);
      SpawnPos := Vector3Create(
        Sin(SpawnPolar) * Cos(SpawnAngle),
        Cos(SpawnPolar),
        Sin(SpawnPolar) * Sin(SpawnAngle)
      );
      AI.Position := Vector3Add(Station.Position, Vector3Scale(SpawnPos, SpawnDist));
      for j := 0 to 5 do
      begin
        SpawnAngle := Random * 2 * PI;
        SpawnPolar := ArcCos(2 * Random - 1);
        SpawnDist := 150 + Random(500);
        SpawnPos := Vector3Create(
          Sin(SpawnPolar) * Cos(SpawnAngle),
          Cos(SpawnPolar),
          Sin(SpawnPolar) * Sin(SpawnAngle)
        );
        AI.AddPatrolPoint(Vector3Add(Station.Position, Vector3Scale(SpawnPos, SpawnDist)));
      end;
      AI.AddPatrolPoint(Station.ToPoint);
      AI.JumpToPatrolPoint(0);
      AI.MaxSpeed := 25;
      AI.ShipRating := ratAboveAverage;
    end;

    // --- Полиция (патрулирует рядом со станцией) ---
    for i := 0 to PoliceCount - 1 do
    begin
      AI := TAiShip.Create(Engine, scViper);
      AI.ShipType := Police;
      AI.LaserColor := ColorCreate(128, 0, 255, 255);
      AI.LaserClass := lcBeamSpecial;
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
      AI.JumpToPatrolPoint(0);
   //  AI.EnergyTrail := 20;
      AI.ShipRating := ratCompetent;
     // AI.MaxSpeed:=1
    end;

    // --- Астероиды (редкие, ближе к планете 200-600) ---
    for i := 0 to AsteroidCount - 1 do
    begin
      SpawnDist := 200 + Random(400);
      SpawnAngle := Random * 2 * PI;
      SpawnPolar := ArcCos(2 * Random - 1);
      SpawnPos := Vector3Create(
        Sin(SpawnPolar) * Cos(SpawnAngle),
        Cos(SpawnPolar),
        Sin(SpawnPolar) * Sin(SpawnAngle)
      );
      Position := Vector3Add(Planet.Position, Vector3Scale(SpawnPos, SpawnDist));
      TAsteroid.Create(Engine, 1 + Random(4), Position);
    end;

    // --- Булыжники (ближе к планете, 200-800) ---
    for i := 0 to BoulderCount - 1 do
    begin
      SpawnDist := 200 + Random(600);
      SpawnAngle := Random * 2 * PI;
      SpawnPolar := ArcCos(2 * Random - 1);
      SpawnPos := Vector3Create(
        Sin(SpawnPolar) * Cos(SpawnAngle),
        Cos(SpawnPolar),
        Sin(SpawnPolar) * Sin(SpawnAngle)
      );
      Position := Vector3Add(Planet.Position, Vector3Scale(SpawnPos, SpawnDist));
      TBoulder.Create(Engine, 1 + Random(9), Position);
    end;
  end;

  if FRadioChatter = nil then
    FRadioChatter := TRadioChatter.Create('data/sound/radio/');
  Engine.ShowCrosshair:= True;
  Engine.ShowDust:= True;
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
  FPendingGeneration := False;
  FExitPending := False;
  FCountdownActive := False;
  FCountdownIndex := 0;
  FCountdownDelay := 0.0;
  FPrevHyperjumpPhase := 0;
  FHideUI := False;

  FLocalChart := TLocalChart.Create;

  Engine := TSpaceEngine.Create;

  Engine.CrosshairFar.Create('data/models/UI/crosshair2.gltf');
  Engine.CrosshairNear.Create('data/models/UI/crosshair.gltf');
  Engine.MouseForFly := False;
  Engine.MouseXInversion := False;

  Camera := TSpaceCamera.Create(True, 50);
  SetMousePosition(GetScreenWidth div 2, GetScreenHeight div 2);
  FHyperjump := THyperjumpEffect.Create;
  FInitDone := True;
  TraceLog(LOG_INFO,'TScreenSpace.Init completed');
end;

procedure TScreenSpace.Shutdown;
begin
  TraceLog(LOG_INFO,'TScreenSpace.Shutdown called');
  FreeAndNil(FLocalChart);



  FreeAndNil(FRadar);
  if Assigned(FRadioChatter) then
    FreeAndNil(FRadioChatter);
  if Assigned(Engine) then
    Engine.Free;
  if Assigned(NebulaSkybox) then
    NebulaSkybox.Free;
  if Assigned(Camera) then
    Camera.Free;
  if Assigned(FHyperjump) then
    FreeAndNil(FHyperjump);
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
  NearestEnemy: TSpaceActor;
  NearestDist, dd: Single;
begin
  //if not FInitDone then Exit;

  UpdateBackgroundMusic;

  if FLocalChart.Visible then
  begin
    FLocalChart.Update(MoveCount);
  //  Exit;
  end;

  if GalaxyChar.Visible then
  begin
    GalaxyChar.Update(MoveCount);
  //  Exit;
  end;

  if FDockCooldown > 0 then
    FDockCooldown := FDockCooldown - MoveCount;

 { if IsKeyReleased(KEY_R) then
  begin
    Universe.SetCurrentPlanet(GetRandomValue(0,255));
    if Assigned(NebulaSkybox) then
      NebulaSkybox.SetNebulaIndex(Universe.GetCurrentPlanetIndex);
    if Assigned(Planet) then
      Planet.SetPlanetIndex(Universe.GetCurrentPlanetIndex);
  end; }

  //if IsKeyReleased(KEY_P) then
  //  FDebug := not FDebug;

  if Assigned(PlayerShip) and IsKeyReleased(KEY_L) then
    PlayerShip.EnableLight := not PlayerShip.EnableLight;

  if Assigned(PlayerShip) and IsKeyDown(KEY_J) then
  begin
    if not PlayerShip.BoostActive then
    begin
      PlayerShip.ActivateBoost;
      // PlaySound(CargoJet);
    end;
  end
  else if Assigned(PlayerShip) and PlayerShip.BoostActive then
    PlayerShip.DeactivateBoost;


  if Assigned(PlayerShip) and IsKeyDown(KEY_M) then  PlayerShip.DisarmMissile;


  if IsKeyReleased(KEY_SEVEN) then
  begin
    if FLocalChart.Visible then FLocalChart.Toggle;
    GalaxyChar.Toggle;

  end;


  if IsKeyReleased(KEY_SIX) or IsKeyReleased(KEY_TAB) then
   begin
     if GalaxyChar.Visible then GalaxyChar.Toggle;
     FLocalChart.Toggle;

   end;

  // === MISSILE CONTROLS ===
  if Assigned(PlayerShip) then
  begin
    // T - lock target / arm missile
    if IsKeyReleased(KEY_T) then
    begin
      // Find nearest enemy in front of player
      NearestEnemy := nil;
      NearestDist := 999999.0;
      for ii := 0 to Engine.Count - 1 do
      begin
        if (Engine.Items[ii] <> nil) and (Engine.Items[ii] <> PlayerShip) and
           not Engine.Items[ii].IsDead and (Engine.Items[ii] is TSpaceShip) then
        begin
          dd := Vector3Distance(PlayerShip.Position, Engine.Items[ii].Position);
          if (dd < NearestDist) and (dd < 100.0) then
          begin
            NearestDist := dd;
            NearestEnemy := Engine.Items[ii];
          end;
        end;
      end;
      if NearestEnemy <> nil then
        PlayerShip.LockTarget(NearestEnemy)
      else
        PlayerShip.ClearTarget;
    end;

    // U - untarget missile
    if IsKeyReleased(KEY_U) then
      PlayerShip.DisarmMissile;

    // M - cycle missiles
    if IsKeyReleased(KEY_M) then
      PlayerShip.SelectNextMissile;

    // F - fire missile
    if IsKeyReleased(KEY_F) then
      PlayerShip.FireMissile;
  end;

  if FLocalChart.Visible then
    FLocalChart.Update(MoveCount);

  if IsKeyReleased(KEY_H) then
  begin
    if FLocalChart.Visible then FLocalChart.Visible := False;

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
        ClockAddSeconds(Sqr(Universe.DistanceBetween(FLastPlanetIndex, TargetPlanet)) * 3600);
        TargetPlanet := -1;
        FLastPlanetIndex := Universe.GetCurrentPlanetIndex;
        FPendingGeneration := True;
        FCountdownActive := True;
        FCountdownIndex := 0;
        FCountdownDelay := 0.0;
        FHideUI := True;
        Engine.ShowCrosshair := False;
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
      ClockAddSeconds(600);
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

  if Assigned(FHyperjump) then
    FHyperjump.Update(MoveCount);

  GameClock := GameClock + MoveCount;

  // Обратный отсчёт перед гиперпрыжком (таймер)
  if FCountdownActive and FPendingGeneration then
  begin
    FCountdownDelay := FCountdownDelay + MoveCount;
    if (FCountdownIndex < 6) and (FCountdownDelay >= 1.0) then
    begin
      PlaySound(CountdownSounds[FCountdownIndex]);
      if FCountdownIndex = 4 then
      begin
        FBaseShowDust := Engine.ShowDust;
        Engine.ShowDust := False;
      end;
      Inc(FCountdownIndex);
      FCountdownDelay := 0.0;
    end
    else if (FCountdownIndex >= 6) and (FCountdownDelay >= 1.0) then
    begin
      FCountdownActive := False;
      FHyperjump.StartEntry;
    end;
  end
  else if FPendingGeneration and (not FCountdownActive) and (FHyperjump.Phase = hjpIdle) then
  begin
    FPendingGeneration := False;
    GenerateSpace(True, False);
    FExitPending := True;
  end;

  if FExitPending and (FHyperjump.Phase = hjpIdle) then
  begin
    FExitPending := False;
    Engine.ShowCrosshair := False;
    FHyperjump.StartExit;
  end;

  // Звук завершения выхода
  if (FPrevHyperjumpPhase = 2) and (FHyperjump.Phase = hjpIdle) then
  begin
    FHideUI := False;

    Engine.ShowDust := FBaseShowDust;
    if Random(2) = 0 then
      PlaySound(CountdownSounds[6])
    else
      PlaySound(CountdownSounds[7]);
    Engine.ShowCrosshair := True;
  end;
  FPrevHyperjumpPhase := Ord(FHyperjump.Phase);

  if Assigned(FHyperjump) then
    FHyperjump.Apply;

  if Assigned(Engine) then
  begin
    Engine.Update(MoveCount, PlayerShip.Position);
    Engine.ClearDeadActor;
    Engine.Collision;
    if FHideUI then
    begin
      PlayerShip.InputForward := 0.3;
      PlayerShip.InputLeft := 0.0;
      PlayerShip.InputUp := 0.0;
    end
    else
      Engine.ApplyInputToShip(PlayerShip, 0.2);
  end;

  if Assigned(Engine) and Assigned(Station) then
  begin
    FPoliceSpawnCooldown := FPoliceSpawnCooldown - MoveCount;
    if (FPoliceSpawnCooldown <= 0) and Assigned(Engine) then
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
        AI.LaserClass := lcBeam;
        AI.MaxSpeed := 25;
        AI.ShipRating := ratCompetent;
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
var SourceRect, DestRect: TRectangle;
    ScaleX, ScaleY: Single;
    DestWidth, DestHeight: Integer;
    TextPos: TVector2;
    ClockBars: THudBars;
    ClockText: string;
    ClockX, ClockY, ClockW: Integer;
begin

  inherited Render;

  if not Assigned(Engine) or not Assigned(Camera) then Exit;

  if global.NewGame then
  begin
    if BgTexture.Id > 0 then
    begin
      ScaleX := GetScreenWidth / BgTexture.Width;
      ScaleY := GetScreenHeight / BgTexture.Height;

      if ScaleX > ScaleY then
      begin
        DestWidth := GetScreenWidth;
        DestHeight := Round(BgTexture.Height * ScaleX);
      end
      else
      begin
        DestWidth := Round(BgTexture.Width * ScaleY);
        DestHeight := GetScreenHeight;
      end;

      DestRect := RectangleCreate(
        (GetScreenWidth - DestWidth) div 2,
        (GetScreenHeight - DestHeight) div 2,
        DestWidth, DestHeight
      );

      SourceRect := RectangleCreate(0, 0, BgTexture.Width, BgTexture.Height);
      DrawTexturePro(BgTexture, SourceRect, DestRect, Vector2Create(0, 0), 0, WHITE);
    end;
    Exit;
  end;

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
  else



  if Assigned(PlayerShip) and not PlayerShip.IsDead then
  begin
    CameraPosition := Camera.GetPosition();
    Engine.Render(Camera, False, False, PlayerShip.Velocity, False);
    if not FHideUI then
    begin
     PlayerShip.DrawUI;
    if Assigned(FRadar) then
        FRadar.Draw(Self.Camera);
    //  ClockBars := THudBars.Create;
     { try
        ClockW := 170;
        ClockX := GetScreenWidth - ClockW - UI_BAR_PADDING;
        ClockY := UI_BAR_PADDING;
        ClockBars.DrawClockPanel(ClockX, ClockY, ClockW, UI_BAR_HEIGHT);
        ClockText := ClockToString(GameClock);
        DrawTextEx(GameFont, PChar(ClockText),
          Vector2Create(ClockX + 10, ClockY + (UI_BAR_HEIGHT - FONT_SIZE) / 2),
          FONT_SIZE, 1, WHITE);

      finally
        ClockBars.Free;
      end; }
    end;
  end
  else if Assigned(Engine) then
    Engine.Render(Camera, False, False, Vector3Zero, False);

  if FLocalChart.Visible then
  begin
    FLocalChart.Render;

  end;


  if GalaxyChar.Visible then
  begin
    GalaxyChar.Render;

  end;


  DrawFPS(10, 10);
end;

procedure TScreenSpace.Show;
begin
  inherited Show;
  HideCursor;
  TraceLog(LOG_INFO,'TScreenSpace.Show called');

  if not FSpaceGenerated then  GenerateSpace(True, NewGame)
  else if (FLastPlanetIndex >= 0) and
          (Universe.GetCurrentPlanetIndex <> FLastPlanetIndex) then
    GenerateSpace(True, false)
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
