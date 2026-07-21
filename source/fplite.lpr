// Free pascal like elite games

program fplite;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  CThreads,
  {$ENDIF}
  Classes, SysUtils, CustApp, RayLib, raygui, ScreenManager, ScreenSpace, uPlanetChart, ScreenStation, SpaceEngine,
  r3d, Dust, debugmenu, uPlanet, enhanced, uStation, particles,
  uSpaceShip, SkyBox, DigestMath, global, ScreenLoader,
  EliteUniverse, SoundManager, uAsteroid, uAiShips, uMissle, Radar, GameSounds, GameGraphics, uLocalChart;



type
  { TRayApplication }
  TRayApplication = class(TCustomApplication)
  protected
    procedure DoRun; override;
  public
   // cubemap: TR3D_Cubemap;
   // ambientMap: TR3D_AmbientMap;
    FScreenManager: TScreenManager; // Менеджер экранов
    constructor Create(TheOwner: TComponent); override;
    destructor Destroy; override;
  end;

  const AppTitle = 'raylib - basic window';

{ TRayApplication }

constructor TRayApplication.Create(TheOwner: TComponent);

begin
  inherited Create(TheOwner);

  SetConfigFlags(FLAG_FULLSCREEN_MODE or FLAG_VSYNC_HINT or FLAG_WINDOW_HIGHDPI);
  InitWindow(GetScreenWidth, GetScreenHeight, AppTitle);
  R3D_Init(GetScreenWidth, GetScreenHeight);

  Graphics := TGameGraphics.Create;
  Graphics.Apply;
 // Graphics.LoadFromFile(SETTINGS_PATH);

  InitAudioDevice();

  Universe := TEliteUniverse.Create;
 // Universe.SetDescriptionFile('data/lang/planet_descriptions_ru.lng');
  Universe.BuildGalaxy(1, True);

  GameClock := 3284 * 365 * 86400.0;

  FScreenManager := TScreenManager.Create;
  //FScreenManager.Add(Tgamescreen_mainmenu, SCREEN_MAINMENU);
  FScreenManager.Add(TScreenLoader, SCREEN_LOAD);
  FScreenManager.Add(TScreenSpace, SCREEN_SPACE);
  FScreenManager.Add(TScreenStation, SCREEN_STATION);
  FScreenManager.Add(TScreenChart, SCREEN_PLANETCHART);
  FScreenManager.ShowScreen(SCREEN_LOAD); //Show Screen





end;

procedure TRayApplication.DoRun;
begin

  while (not WindowShouldClose) do // Detect window close button or ESC key
  begin
    // Update your variables here

    FScreenManager.Update(GetFrameTime); // Update screen manager
    // Draw
    BeginDrawing();
      ClearBackground(WHITE);//ColorCreate(32, 32, 64, 255) );

      FScreenManager.Render; // Render screen manager
      // debug draw
    EndDrawing();
  end;

  // Stop program loop
  Terminate;
end;

destructor TRayApplication.Destroy;
begin
  if Graphics <> nil then
  begin
    Graphics.SaveToFile(SETTINGS_PATH);
    FreeAndNil(Graphics);
  end;
  FScreenManager.Free;
  UnloadAllSounds;
  Universe.Free;

  CloseWindow();
  TraceLog(LOG_INFO, 'Application destroyed');
  inherited Destroy;
end;

var
  Application: TRayApplication;
begin
  Application:=TRayApplication.Create(nil);
  Application.Title:=AppTitle;
  Application.Run;
  Application.Free;
end.

