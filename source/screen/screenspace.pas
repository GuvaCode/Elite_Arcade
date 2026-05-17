unit ScreenSpace;

{$mode ObjFPC}{$H+}



interface

uses
  RayLib, RayMath, Classes, SysUtils,
  ScreenManager, SpaceEngine, SkyBox,
  DigestMath, r3d, Math, EliteUniverse,
  uPlanet, {uGate,} uStation, uSpaceShip, uAiShips, uAsteroid, uMissle, radar;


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
   // Gate: TSpaceGate;
    Camera: TSpaceCamera;
    Station, Hermit: TSpaceStation;
    Planet: TPlanet;

  public
    procedure GenerateSpace(Cleaning: Boolean);
    procedure Init; override; // Init game screen
    procedure Shutdown; override; // Shutdown the game screen               я
    procedure Update(MoveCount: Single); override; // Update the game screen
    procedure Render; override;  // Render the game screen
    procedure Show; override;  // Celled when the screen is showned
    procedure Hide; override; // Celled when the screen is hidden
    property Debug: Boolean read FDebug write FDebug;
  end;

 // function CreateEnhancedColliderFromModel(model: TModel): TEnhancedCollider;
 {
var Material: TR3D_Material;
    FSeed: Single;

  }
implementation
uses global;
{ TAiShip }



{
function TScreenSpace.GetPlanetTypeUnivese(UniPlanet: TStationPlanetType): TPlanetType;
var res: TPlanetType;
begin
  case UniPlanet of
    TStationPlanetType.ptDesert:      result := ptDesert;
    TStationPlanetType.ptTropical:    result := ptTropical;
    TStationPlanetType.ptSubtropical: result := ptSubtropical;
    TStationPlanetType.ptForest:      result := ptForest;
    TStationPlanetType.ptVolcanic:    result := ptVolcanic;
    TStationPlanetType.ptOcean:       result := ptOcean;
  end;
end;
}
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
  if Cleaning then
  begin
    Engine.Clear;
    Station := nil;
    Hermit := nil;
   // Planet := nil;
  end;
  // Станции
  if Station =nil then
  begin
    case Universe.GetStationType(Universe.GetCurrentPlanetIndex) of
      stCoriolis: StationClass := stcCoriolis;
      stDodecahedron: StationClass := stcDodo;
      stIcosahedron: StationClass := stcIco;
    end;
    Station := TSpaceStation.Create(Engine, StationClass);
    //Station.Scale:= 2.5;
  end;

  // Станция Hermit
  if Hermit = nil then
  begin
    Hermit := TSpaceStation.Create(Engine, stcHermit);
    // Устанавливаем позицию станции Hermit (например, рядом с основной станцией)
    Hermit.Position := Vector3Create(150, 50, 100);

    // Генерируем булыжники вокруг Hermit
    BoulderCount := 40;  // Количество булыжников
    for i := 0 to BoulderCount - 1 do
    begin
      // Радиус разброса булыжников (от 15 до 40 единиц)
      Radius := 15 + Random * 25;
      // Угол в горизонтальной плоскости
      Angle := Random * 2 * PI;
      // Вертикальное смещение (от -15 до 15)
      YOffset := (Random - 0.5) * 30;
      // Вычисляем позицию булыжника относительно станции Hermit
      Position := Vector3Create(
        Hermit.Position.x + Cos(Angle) * Radius,
        Hermit.Position.y + YOffset,
        Hermit.Position.z + Sin(Angle) * Radius
      );
      // Создаем булыжник со случайным типом (1-9)
      TBoulder.Create(Engine, GetRandomValue(1, 9), Position);
    end;

    // Генерируем астероиды вокруг Hermit (ближнее поле)
    AsteroidCount := Random(2) + 1;  // 1-3 астероида
    for i := 0 to AsteroidCount - 1 do
    begin
      // Радиус разброса астероидов (от 30 до 80 единиц)
      Radius := 30 + Random * 50;
      // Угол в горизонтальной плоскости
      Angle := Random * 2 * PI;
      // Вертикальное смещение (от -25 до 25)
      YOffset := (Random - 0.5) * 50;
      // Вычисляем позицию астероида относительно станции Hermit
      Position := Vector3Create(
        Hermit.Position.x + Cos(Angle) * Radius,
        Hermit.Position.y + YOffset,
        Hermit.Position.z + Sin(Angle) * Radius
      );
      // Создаем астероид со случайным типом (1-15)
      TAsteroid.Create(Engine, GetRandomValue(1, 15), Position);
    end;
      // Генерируем дальние астероиды (сферическое облако на расстоянии до 3000)
      FarAsteroidCount := 30;  // 30 астероидов
      FarAsteroidPos := Vector3Create(0, 0, 0);

      for i := 0 to FarAsteroidCount - 1 do
      begin
        // Расстояние от 500 до 2500 единиц
        Radius := 500 + Random * 2000;

        // Сферические координаты - полное распределение на 360 градусов
        // Азимутальный угол (0-360 градусов) - горизонтальное направление
        Angle := Random * 2 * PI;

        // Полярный угол (0-180 градусов) - вертикальное направление
        // Используем arccos для равномерного распределения по сфере
        PolarAngle := ArcCos(2 * Random - 1);

        // Преобразуем сферические координаты в декартовы
        Position := Vector3Create(
          FarAsteroidPos.x + Radius * Sin(PolarAngle) * Cos(Angle),
          FarAsteroidPos.y + Radius * Cos(PolarAngle),
          FarAsteroidPos.z + Radius * Sin(PolarAngle) * Sin(Angle)
        );

        // Создаем астероид со случайным типом
        TAsteroid.Create(Engine, GetRandomValue(1, 15), Position);
      end;
  end;
  // Universe.FindPlanetByName('LEONED');
   Universe.SetCurrentPlanet(Universe.FindPlanetByName('ALAZA'));

  // Небула
  if NebulaSkybox = nil then
    NebulaSkybox := TNebulaSkybox.Create(GetScreenWidth, GetScreenHeight);
    NebulaSkybox.SetNebulaIndex(Universe.GetCurrentPlanetIndex);
  //  NebulaSkybox.SetPlanet(ord(Universe.GetPlanetType(Universe.GetCurrentPlanetIndex)), 0.3, Vector3Create(0.5, 0.3, 0.8) );

 // if Planet = nil then
    Planet := TPlanet.Create(Engine, Universe.GetCurrentPlanetIndex);
    //Planet.PlanetType:= Universe.GetPlanetType(Universe.GetCurrentPlanetIndex);


   PLayerShip := TPlayerShip.Create(Engine, scAspMk2);
   PLayerShip.TrailColor := BLUE;
   PLayerShip.LaserClass:=lcMilitary;
   //ship.Position := Vector3Create(0, 0, 300);
//   Ship.HullHealth := 14;
   PLayerShip.MaxSpeed:= 60;
   PLayerShip.ShipType:=Traider;
  // ship.ShipRaiting:=;

   // Радар
   FRadar := TRadar.Create(Engine);
   FRadar.SetPlayer(PLayerShip);
//   FRadar.SetPlanet(Planet);
   FRadar.MaxRange := 800;
   FRadar.RadarSize := 240;
 //  FRadar.ShowLabels := True;
  /// FRadar.LabelVisibilityRange := 0.8;
  // FRadar.Show3DMarkers:=False;



   {
 // Создание корабля
 for i:= 0 to 9 do
 begin
  AI := TAiShip.Create(Engine, scViper);
  AI.ShipType := Police; // или Pirate, Traider
  AI.LaserColor := BLUE;
  // Настройка маршрута (можно добавлять сколько угодно точек)
  AI.ClearPatrolPoints;
  Ai.Position := Vector3Create(GetRandomValue(10,100),GetRandomValue(10,100),GetRandomValue(10,100));
  AI.AddPatrolPoint(Vector3Create(GetRandomValue(-150,150) , GetRandomValue(-200,200), GetRandomValue(50,50) ));
  AI.AddPatrolPoint(Vector3Create(GetRandomValue(-100,100), GetRandomValue( -100,100),GetRandomValue(150, -150)));
  Ai.MaxSpeed:= 70;
 end;

  for i:= 0 to 9 do
 begin
  AI := TAiShip.Create(Engine, scAspMk2);
  AI.ShipType := Pirate; // или Pirate, Traider
  Ai.LaserColor := RED;
  // Настройка маршрута (можно добавлять сколько угодно точек)
  AI.ClearPatrolPoints;
  Ai.Position := Vector3Create(GetRandomValue(10,100),GetRandomValue(10,100),GetRandomValue(10,100));
  AI.AddPatrolPoint(Vector3Create(GetRandomValue(-150,150) , GetRandomValue(-200,200), GetRandomValue(50,50) ));
  AI.AddPatrolPoint(Vector3Create(GetRandomValue(-100,100), GetRandomValue( -100,100),GetRandomValue(150, -150)));
  Ai.MaxSpeed:= 70;
 end;
    }
 for i:= 0 to 5 do
 begin
  AI := TAiShip.Create(Engine, scFerdelance);
  AI.ShipType := Traider; // или Pirate, Traider

  // Настройка маршрута (можно добавлять сколько угодно точек)
  AI.ClearPatrolPoints;
  Ai.Position := Vector3Create(GetRandomValue(10,100),GetRandomValue(10,100),GetRandomValue(10,100));
  AI.AddPatrolPoint(Vector3Create(GetRandomValue(-150,150) , GetRandomValue(-200,200), GetRandomValue(50,50) ));
  AI.AddPatrolPoint(Vector3Create(GetRandomValue(-100,100), GetRandomValue( -100,100),GetRandomValue(150, -150)));
  Ai.MaxSpeed:= 70;
 end;
// Если точка одна, корабль будет патрулировать вокруг неё по орбите.
// Если несколько, будет последовательно летать от одной к другой по кругу.
end;

procedure TScreenSpace.Init;

begin
  Randomize;
  Engine := TSpaceEngine.Create;
  Engine.CrosshairFar.Create('data' + '/models/UI/crosshair2.gltf');
  Engine.CrosshairNear.Create('data' + '/models/UI/crosshair.gltf');
  Engine.MouseForFly:=False;
  Engine.MouseXInversion:=False;

  Camera := TSpaceCamera.Create(True, 50);
  DisableCursor(); // Скрыть курсор
  SetMousePosition(GetScreenWidth div 2, GetScreenHeight div 2);
  FDebug := False; // Дебаг


  // Ship.Position := Vector3Create(0,-150, -250);
  //Gate := TSpaceGate.Create(Engine);
 // Sun  := TStar.Create(Engine);





//  for i := 0 to 2 do
 //begin
   { AiShip[0] := TAiShip.Create(Engine, scCobraMk3);
    AiShip[0].MaxSpeed:= 24;
    AiShip[0].TrailColor := GREEN;
   // AiShip[I].Position := Vector3Create( GetRandomValue(100,200) , GetRandomValue(100,200), GetRandomValue(100,200));
//  end;
    AiShip[0].LaserClass:=lcMilitary;
    AiShip[0].Position := Vector3Create(0,0,1);
     }
  // При старте игры или активации корабля




  // NebulaSkyBox.i

end;

procedure TScreenSpace.Shutdown;
begin
  Engine.Destroy;
  NebulaSkybox.Free;
  // R3D_UnloadModel(@ShipModel, true);
end;

procedure TScreenSpace.Update(MoveCount: Single);
var   Missile: TMissile;
begin
  if IsKeyReleased(KEY_R) then
  begin
    ///SetRandomSeed(Random(256));
    Universe.SetCurrentPlanet(GetRandomValue(0,255));
    NebulaSkybox.SetNebulaIndex(Universe.GetCurrentPlanetIndex);
  //  Planet.Seed:=Universe.GetCurrentPlanetIndex;
    //Planet.PlanetType:=Universe.GetPlanetType(Universe.GetCurrentPlanetIndex);
    //Self.GenerateSpace(True);
    Planet.SetPlanetIndex(Universe.GetCurrentPlanetIndex);
  end;

  if IsKeyReleased(KEY_P) then FDebug := not FDebug;
  if IsKeyReleased(KEY_L) then PlayerShip.EnableLight:= not PlayerShip.EnableLight;


 { if IsKeyReleased(KEY_C) then
  begin
    Missile := TMissile.Create(
    Engine,                    // Движок
    Vector3Add(Ship.Position, Ship.GetForward(1.5)),             // Позиция запуска
    AiShip[0],                // Цель
    Ship.GetForward(),         // Направление
    40.0,                      // Урон
    7.0                       // Скорость
  );
  end;}

  NebulaSkybox.Update;
 // self.Station.Projection := ;
  // Vector3Negate(FSunDirection)

  Engine.Update(MoveCount, PlayerShip.Position);

  Engine.ClearDeadActor;
  Engine.Collision;


  Engine.ApplyInputToShip(PlayerShip, 0.2);

  if PlayerShip.IsDead then
  begin
    If (Camera.GetPosition.x <> 0) and (Camera.GetPosition.x <> 0) and (Camera.GetPosition.x <> 0)
    then
      begin
        // Плавно перемещаем камеру в центр сцены (0,0,0) с уменьшенной скоростью
        Camera.MoveTo(
        Vector3Create(0, 0, -10),  // Позиция камеры: 10 единиц назад от центра
        Vector3Create(0, 0, 0),     // Цель: центр сцены
        Vector3Create(0, 1, 0),     // Вектор "вверх" (исправлено с (0,0,0) на (0,1,0))
        MoveCount * 0.3             // Уменьшаем скорость перемещения в 3 раза
        );
      end
     else
       camera.FollowActorInDistace(Planet, MoveCount, 90);
  end
  else
  begin
    Camera.FollowActor(PlayerShip, MoveCount);
    Engine.CrosshairFar.PositionCrosshairOnActor(PlayerShip, 20);
    Engine.CrosshairNear.PositionCrosshairOnActor(PlayerShip, 15);
  end;
  Engine.ClearDeadActor;
end;

procedure TScreenSpace.Render;
var TextPos: TVector2;
begin
  inherited Render;
    If FDebug then
    begin
    Engine.Render(Camera,True,True,PlayerShip.Velocity,False);

    BeginMode3D(Camera.Camera);
      if PlayerShip.EnableLight then
      R3D_DrawLightShape(PlayerShip.Searchlight);
      R3D_DrawLightShape(NebulaSkybox.SunLight);


    EndMode3D;
      DrawFPS(10,10);
        TextPos := Vector2Create(10, 60);

        // Seed
        DrawTextEx(GameFont, PChar(TextFormat('Seed: %.3f', NebulaSkybox.Seed)), TextPos, FONT_SIZE, 1, BLUE);

        // Light Direction
        TextPos.y := TextPos.y + FONT_SIZE + 10;
        DrawTextEx(GameFont, PChar('Light Dir X: ' + FormatFloat('0.00', NebulaSkybox.SunDirection.x)), TextPos, FONT_SIZE, 1, BLUE);

        TextPos.y := TextPos.y + FONT_SIZE;
        DrawTextEx(GameFont, PChar('Light Dir Y: ' + FormatFloat('0.00', NebulaSkybox.SunDirection.y)), TextPos, FONT_SIZE, 1, BLUE);

        TextPos.y := TextPos.y + FONT_SIZE;
        DrawTextEx(GameFont, PChar('Light Dir Z: ' + FormatFloat('0.00', NebulaSkybox.SunDirection.z)), TextPos, FONT_SIZE, 1, BLUE);

        // Ship Position
        TextPos.y := TextPos.y + FONT_SIZE + 10;
        DrawTextEx(GameFont, PChar('Ship X: ' + FormatFloat('0.00', PlayerShip.Position.x)), TextPos, FONT_SIZE, 1, BLUE);

        TextPos.y := TextPos.y + FONT_SIZE;
        DrawTextEx(GameFont, PChar('Ship Y: ' + FormatFloat('0.00', PlayerShip.Position.y)), TextPos, FONT_SIZE, 1, BLUE);

        TextPos.y := TextPos.y + FONT_SIZE;
        DrawTextEx(GameFont, PChar('Ship Z: ' + FormatFloat('0.00', PlayerShip.Position.z)), TextPos, FONT_SIZE, 1, BLUE);

        // Ship Speed
        TextPos.y := TextPos.y + FONT_SIZE + 10;
        DrawTextEx(GameFont, PChar('Ship speed: ' + FormatFloat('0.00', PlayerShip.GetSpeed)), TextPos, FONT_SIZE, 1, BLUE);

        // Current Planet
        TextPos.y := TextPos.y + FONT_SIZE + 10;
        DrawTextEx(GameFont, PChar('Current Planet: ' + Universe.GetPlanetName(Universe.GetCurrentPlanetIndex)), TextPos, FONT_SIZE, 1, BLUE);

        // Current Planet
        TextPos.y := TextPos.y + FONT_SIZE + 10;
        DrawTextEx(GameFont, PChar('Planet Type: ' + Universe.GetPlanetTypeName(Universe.GetCurrentPlanetIndex)), TextPos, FONT_SIZE, 1, BLUE);

       TextPos.y := TextPos.y + FONT_SIZE + 10;
        DrawTextEx(GameFont, PansiChar('Engine Object Count: ' + IntTOStr(Engine.Count -1) ) , TextPos, FONT_SIZE, 1, BLUE);

        TextPos.y := TextPos.y + FONT_SIZE + 10;
         DrawTextEx(GameFont, PansiChar('RayInter: ' + IntTOStr(PlayerShip.RayIntersection) ), TextPos, FONT_SIZE, 1, BLUE);




      {  TextPos.y := TextPos.y + FONT_SIZE + 10;
        DrawTextEx(GameFont, PChar('Description: ' + DbgInf), TextPos, FONT_SIZE, 1, BLUE); }




    end

    else
    if not PlayerShip.IsDead then
    begin
      Engine.Render(Camera,False,False,PlayerShip.Velocity,False);
      PlayerShip.DrawUI;
      FRadar.Draw(Self.Camera);
    end else
     Engine.Render(Camera,False,False,Vector3Zero,False);
    DrawFPS(10,10);

end;

procedure TScreenSpace.Show;
begin
  inherited Show;



  GenerateSpace(True);






 {
  DbgInf := Universe.GetPlanetDescription(Universe.GetCurrentPlanetIndex);
  writeln( '---------' );
  writeln( DbgInf);
 writeln( '---------' );
    }




end;

procedure TScreenSpace.Hide;
begin
  inherited Hide;
end;

end.

