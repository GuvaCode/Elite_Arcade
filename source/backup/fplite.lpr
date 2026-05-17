// Free pascal like elite games

program fplite;

{$mode objfpc}{$H+}

uses
  {$IFDEF UNIX}
  CThreads,
  {$ENDIF}
  Classes, SysUtils, CustApp, RayLib, ScreenManager, ScreenSpace, SpaceEngine,
  r3d, Dust, debugmenu, uPlanet, enhanced, uStation, particles,
  uSpaceShip, SkyBox, DigestMath, global, ScreenLoader, ModelManager,
  EliteUniverse, SoundManager, uAsteroid, uAiShips, uMissle, Radar;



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

  InitWindow(GetScreenWidth, GetScreenHeight, AppTitle); // for window settings, look at example - window flags
  R3D_Init(GetScreenWidth,GetScreenHeight );
//  R3D_SetAntiAliasing(R3D_ANTI_ALIASING_FXAA);
  //SetTargetFPS(60); // Set our game to run at 60 frames-per-second
  SetWindowState({FLAG_MSAA_4X_HINT or }FLAG_FULLSCREEN_MODE {or FLAG_VSYNC_HINT});


  // Post-processing setup
   R3D_ENVIRONMENT_SET('bloom.mode', R3D_BLOOM_MIX);
   R3D_ENVIRONMENT_SET('bloom.intensity', 0.2);

 R3D_ENVIRONMENT_SET('ssgi.intensity', 1.0);
   R3D_ENVIRONMENT_SET('ssao.enabled', false);

   // Background and ambient
   R3D_ENVIRONMENT_SET('background.color', SKYBLUE);
   R3D_ENVIRONMENT_SET('ambient.color', DARKGRAY);



  InitAudioDevice();      // Initialize audio device
 // R3D_SetAntiAliasingMode(R3D_ANTI_ALIASING_MODE_SMAA);
 // R3D_SetAntiAliasingPreset(R3D_ANTI_ALIASING_PRESET_ULTRA);

  // Setup environment sky
  //Cubemap := R3D_LoadCubemap('data/skybox/HDR_ringed_brown_dwarf.hdr', R3D_CUBEMAP_LAYOUT_AUTO_DETECT);
  //Cubemap := R3D_LoadCubemap('dresden_square_2k.hdr', R3D_CUBEMAP_LAYOUT_AUTO_DETECT);

  // Use R3D_GetEnvironment()^ instead of R3D_ENVIRONMENT_SET
 // R3D_GetEnvironment()^.background.skyBlur := 0.10;
  //R3D_GetEnvironment()^.background.sky := cubemap;

  // Setup environment ambient
  //ambientMap := R3D_GenAmbientMap(cubemap, R3D_AMBIENT_ILLUMINATION or R3D_AMBIENT_REFLECTION);
  //R3D_GetEnvironment()^.ambient.map := ambientMap;
  // R3D_GetEnvironment()^.color.brightness:= 5.0;

  // ambientMap := R3D_GenAmbientMap(cubemap, R3D_AMBIENT_ILLUMINATION or R3D_AMBIENT_REFLECTION);
   //R3D_GetEnvironment()^.ambient.map := ambientMap;



  // R3D_SetTextureFilter(TEXTURE_FILTER_ANISOTROPIC_8X);

 //  R3D_ENVIRONMENT_SET('ssgi.enabled', True);
    //env^.ssgi.enabled := not env^.ssgi.enabled;


    {
    R3D_SetBackgroundColor(BLACK);
    R3D_SetAmbientColor(DARKGRAY);
    R3D_SetSSAO(FALSE);
    R3D_SetSSAORadius(1.0);
    R3D_SetBloomIntensity(0.1);
    R3D_SetBloomMode(R3D_BLOOM_MIX);
    R3D_SetTonemapMode(R3D_TONEMAP_ACES);
    R3D_SetModelImportScale(0.01);
    }
    {
    light := R3D_CreateLight(R3D_LIGHT_DIR);
    R3D_SetLightDirection(light, Vector3Create(-1, -1, -1));
    R3D_SetShadowDepthBias(light, 0.003);
    R3D_EnableShadow(light);
    R3D_SetLightActive(light, True);
    R3D_SetLightEnergy(light, 2.0);
    R3D_SetLightRange(light, 10);
    }

    // Create directional light with shadows
    {light := R3D_CreateLight(R3D_LIGHT_DIR);
    R3D_SetLightDirection(light, Vector3Create(-1, -1, -1));
    R3D_SetLightActive(light, True);
    R3D_SetLightRange(light, 16.0);
    R3D_SetShadowSoftness(light, 2.0);
    R3D_SetShadowDepthBias(light, 0.01);
    R3D_EnableShadow(light);
    }
  //light := R3D_CreateLight(R3D_LIGHT_DIR);

  //R3D_LightLookAt(light, Vector3Create( 0, 10, 5 ), Vector3Create(0,0,0));

  //R3D_SetLightActive(light, true);
  //R3D_EnableShadow(light, 4096);

  // Настройка SSAO для реалистичных теней
  { R3D_GetEnvironment()^.ssao.sampleCount := 16;      // Умеренное качество (12 вместо 16)
   R3D_GetEnvironment()^.ssao.intensity := 0.8;       // Сила эффекта
   R3D_GetEnvironment()^.ssao.power := 1.8;           // Резкие тени
   R3D_GetEnvironment()^.ssao.radius := 0.5;          // Радиус в мировых единицах
   R3D_GetEnvironment()^.ssao.bias := 0.005;          // Предотвращение артефактов
   R3D_GetEnvironment()^.ssao.enabled := True;     }

     // **НАСТРОЙКА SSR ДЛЯ ОТРАЖЕНИЙ**
 //  R3D_GetEnvironment()^.ssr.maxRaySteps := 24;        // Низкое качество для производительности
{  R3D_GetEnvironment()^.ssr.binarySearchSteps := 4;   // Минимум уточнений
  R3D_GetEnvironment()^.ssr.rayMarchLength := 8.0;    // Короткие лучи
  R3D_GetEnvironment()^.ssr.depthThickness := 0.2;
  R3D_GetEnvironment()^.ssr.depthTolerance := 0.005;
  R3D_GetEnvironment()^.ssr.edgeFadeStart := 0.9;     // Быстрое затухание
  R3D_GetEnvironment()^.ssr.edgeFadeEnd := 1.0;
  }
  // R3D_GetEnvironment()^.ssr.enabled:=False;


    // Запускаем загрузку в потоке
  //StartLoadingModels;
       // Setup tonemapping
 /// ExpoTexture := LoadTexture('data/textures/gfx/Explosion.png');
  Universe := TEliteUniverse.Create;
  Universe.SetDescriptionFile('data/lang/planet_descriptions_ru.lng');
  Universe.BuildGalaxy(1, True);

  FScreenManager := TScreenManager.Create;
  //FScreenManager.Add(Tgamescreen_mainmenu, SCREEN_MAINMENU);
  FScreenManager.Add(TScreenLoader, SCREEN_LOAD);
  FScreenManager.Add(TScreenSpace, SCREEN_SPACE);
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
  FScreenManager.Free;
  //R3D_UnloadAmbientMap(ambientMap);
  //R3D_UnloadCubemap(cubemap);
  // De-Initialization

  //
  UnloadSounds;

  CloseWindow(); // Close window and OpenGL context

  // Show trace log messages (LOG_DEBUG, LOG_INFO, LOG_WARNING, LOG_ERROR...)
  TraceLog(LOG_INFO, 'your first window is close and destroy');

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

