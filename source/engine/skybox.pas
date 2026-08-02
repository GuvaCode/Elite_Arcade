unit SkyBox;

{$mode ObjFPC}{$H+}

interface

uses
  SysUtils, Math,
  raylib,
  r3d, GameGraphics,
  raymath;

const
  RESOURCES_PATH = 'data/';

type
  { TNebulaLayer - класс для отдельного слоя туманности }
  TNebulaLayer = class
  private
    FColor: TVector3;
  public
    constructor Create(AColor: TVector3);
    property Color: TVector3 read FColor write FColor;
    procedure ChangeColorChannel(Channel: Char; Increment: Boolean);
  end;

  { TNebulaSkybox - главный класс для управления небом с туманностями }
  TNebulaSkybox = class
  private
    FLayers: array[1..4] of TNebulaLayer;
    FSeed: Single;
    FCurrentLayerIndex: Integer;
    FShader: PR3D_SkyShader;
    FSkyCustom: TR3D_Cubemap;
    FBackGrounds: TR3D_EnvBackground;
    FAmbients: TR3D_EnvAmbient;
    FAmbientCustom: TR3D_AmbientMap;
    FResolution: TVector2;
    // Параметры солнца
    FSunDirection: TVector3;
    FSunColor: TVector3;
    FLight: TR3D_Light;
    FSunPosition: TVector3;
    // Параметры планеты
    FPlanetType: Integer;           // Тип планеты (0-7)
    FPlanetSize: Single;            // Размер планеты на небе
    FPlanetDirection: TVector3;     // Направление на планету
    procedure UpdateUniforms;
    procedure UpdateAmbientMap;
    function GetCurrentLayer: TNebulaLayer;
    function CalculateSunColor(Seed: Single): TVector3;
  public
    constructor Create(AScreenWidth, AScreenHeight: Integer);
    destructor Destroy; override;
    procedure Update;
    procedure SetNebulaIndex(NebulaIndex: Integer);
    procedure SetPlanet(PlanetType: Integer; Size: Single; Direction: TVector3);
    procedure HidePlanet;
    // Свойства для доступа к параметрам
    property SunDirection: TVector3 read FSunDirection write FSunDirection;
    property CurrentLayerIndex: Integer read FCurrentLayerIndex write FCurrentLayerIndex;
    property CurrentLayer: TNebulaLayer read GetCurrentLayer;
    property SunColor: TVector3 read FSunColor;
    property Seed: Single read FSeed;
    property SunLight: TR3D_Light read FLight;
    property SunPosition: TVector3 read FSunPosition;
    // Свойства планеты
    property PlanetType: Integer read FPlanetType ;// Тип планеты (0-7)
    property PlanetSize: Single read FPlanetSize; // Размер (0.05 - 0.3)
    property PlanetDirection: TVector3 read FPlanetDirection;
  end;


implementation
uses global;
{ TNebulaLayer }

constructor TNebulaLayer.Create(AColor: TVector3);
begin
  FColor := AColor;
end;

procedure TNebulaLayer.ChangeColorChannel(Channel: Char; Increment: Boolean);
const
  STEP = 0.05;
begin
  case Channel of
    'R':
      if Increment then
        FColor.x := FColor.x + STEP
      else
        FColor.x := FColor.x - STEP;
    'G':
      if Increment then
        FColor.y := FColor.y + STEP
      else
        FColor.y := FColor.y - STEP;
    'B':
      if Increment then
        FColor.z := FColor.z + STEP
      else
        FColor.z := FColor.z - STEP;
  end;

  FColor.x := EnsureRange(FColor.x, 0.0, 1.0);
  FColor.y := EnsureRange(FColor.y, 0.0, 1.0);
  FColor.z := EnsureRange(FColor.z, 0.0, 1.0);
end;

{ TNebulaSkybox }

constructor TNebulaSkybox.Create(AScreenWidth, AScreenHeight: Integer);
begin
  Randomize;
  FResolution := Vector2Create(AScreenWidth, AScreenHeight);

  // Создаем слои с цветами по умолчанию
  FLayers[1] := TNebulaLayer.Create(Vector3Create(0.6, 0.3, 0.8));  // Фиолетовый
  FLayers[2] := TNebulaLayer.Create(Vector3Create(0.2, 0.4, 0.9));  // Синий
  FLayers[3] := TNebulaLayer.Create(Vector3Create(0.9, 0.4, 0.5));  // Розовый
  FLayers[4] := TNebulaLayer.Create(Vector3Create(0.3, 0.7, 0.5));  // Зеленый

  FSeed := 0.0;
  FCurrentLayerIndex := 1;

  // Инициализация параметров солнца
  FSunDirection := Vector3Create(0.0, 0.0, 0.0);

  // Инициализация параметров планеты (по умолчанию скрыта)
  FPlanetType := 1;
  FPlanetSize := 0.0;  // Размер 0 = невидима
  FPlanetDirection := Vector3Create(0.5, 0.3, 0.8);
  FPlanetDirection := Vector3Normalize(FPlanetDirection);

  // Загружаем шейдер
  FShader := R3D_LoadSkyShader(PAnsiChar(RESOURCES_PATH + 'shaders/nebula_new.glsl'));
  if FShader = nil then
  begin
    TraceLog(LOG_ERROR, 'Failed to load sky shader');
    Exit;
  end;

  R3D_SetSkyShaderUniform(FShader, 'u_resolution', @FResolution);

  UpdateUniforms;

  // Создаем skybox
  FSkyCustom := R3D_GenCustomSky(1024, FShader);

  UpdateAmbientMap;

  SetNebulaIndex(Universe.GetCurrentPlanetIndex);
end;

destructor TNebulaSkybox.Destroy;
var
  I: Integer;
begin
  if FAmbientCustom.irradiance <> 0 then
    R3D_UnloadAmbientMap(FAmbientCustom);

  if FShader <> nil then
  begin
    R3D_UnloadSkyShader(FShader);
    FShader := nil;
  end;

  R3D_DestroyLight(FLight);
  R3D_UnloadCubemap(FSkyCustom);

  for I := 1 to 4 do
    FLayers[I].Free;

  inherited;
end;

function TNebulaSkybox.GetCurrentLayer: TNebulaLayer;
begin
  Result := FLayers[FCurrentLayerIndex];
end;

function TNebulaSkybox.CalculateSunColor(Seed: Single): TVector3;
var
  SunType: Single;
begin
  SunType := Seed * 393.7;

  if SunType < 5.0 then
    Result := Vector3Create(170.0/255.0, 190.0/255.0, 255.0/255.0)
  else if SunType < 15.0 then
    Result := Vector3Create(240.0/255.0, 240.0/255.0, 255.0/255.0)
  else if SunType < 35.0 then
    Result := Vector3Create(255.0/255.0, 245.0/255.0, 235.0/255.0)
  else if SunType < 75.0 then
    Result := Vector3Create(255.0/255.0, 220.0/255.0, 180.0/255.0)
  else if SunType < 95.0 then
    Result := Vector3Create(255.0/255.0, 190.0/255.0, 140.0/255.0)
  else
    Result := Vector3Create(255.0/255.0, 100.0/255.0, 50.0/255.0);
end;

procedure TNebulaSkybox.UpdateUniforms;
var
  SkyEnergy: Single;
begin
  if FShader = nil then Exit;

  SkyEnergy := Graphics.SkyEnergy;

  // Обновляем uniform-переменные туманностей
  R3D_SetSkyShaderUniform(FShader, 'uNebulaColor1', @FLayers[1].Color);
  R3D_SetSkyShaderUniform(FShader, 'uNebulaColor2', @FLayers[2].Color);
  R3D_SetSkyShaderUniform(FShader, 'uNebulaColor3', @FLayers[3].Color);
  R3D_SetSkyShaderUniform(FShader, 'uNebulaColor4', @FLayers[4].Color);

  R3D_SetSkyShaderUniform(FShader, 'u_resolution', @FResolution);
  R3D_SetSkyShaderUniform(FShader, 'u_seed', @FSeed);
  R3D_SetSkyShaderUniform(FShader, 'uSunDirection', @FSunDirection);
  R3D_SetSkyShaderUniform(FShader, 'uSkyEnergy', @SkyEnergy);

  // Uniform-переменные планеты
  R3D_SetSkyShaderUniform(FShader, 'uPlanetType', @FPlanetType);
  R3D_SetSkyShaderUniform(FShader, 'uPlanetSize', @FPlanetSize);
  R3D_SetSkyShaderUniform(FShader, 'uPlanetDirection', @FPlanetDirection);

  // Обновляем skybox
  R3D_UpdateCustomSky(@FSkyCustom, FShader);

  // Обновляем ambient map
  UpdateAmbientMap;
end;

procedure TNebulaSkybox.UpdateAmbientMap;
begin
  if FAmbientCustom.irradiance <> 0 then
    R3D_UnloadAmbientMap(FAmbientCustom);

  FAmbientCustom := R3D_GenAmbientMap(FSkyCustom, R3D_AMBIENT_ILLUMINATION or R3D_AMBIENT_REFLECTION);

  FBackGrounds.color := SKYBLUE;
  FBackGrounds.energy := Graphics.SkyEnergy;
  FBackGrounds.skyBlur := Graphics.SkyBlur;
  FAmbients.color := DARKGRAY;
  FAmbients.energy := Graphics.AmbientEnergy;
  FAmbients.map := FAmbientCustom;
  FBackGrounds.sky := FSkyCustom;

  R3D_ENVIRONMENT_SET('background.sky', FSkyCustom);
  R3D_ENVIRONMENT_SET('background.energy', Graphics.SkyEnergy);
  R3D_ENVIRONMENT_SET('background.skyBlur', Graphics.SkyBlur);
  R3D_ENVIRONMENT_SET('ambient.map', FAmbientCustom);
  R3D_ENVIRONMENT_SET('ambient.energy', Graphics.AmbientEnergy);
end;

procedure TNebulaSkybox.SetNebulaIndex(NebulaIndex: integer);
var
  I: Integer;
begin
  FSeed := NebulaIndex / 1000.0;
  RandSeed := Round(FSeed * 1000);

  // Генерируем цвета для слоев
  for I := 1 to 4 do
  begin
    FLayers[I].Color := Vector3Create(
      Random,
      Random,
      Random
    );
  end;

  // Генерируем направление солнца
  FSunDirection := Vector3Create(
    Random * 2 - 1,
    Random * 2 - 1,
    Random * 2 - 1
  );
  FSunDirection := Vector3Normalize(FSunDirection);

  SetPlanet(Ord(Universe.GetPlanetType(NebulaIndex)),
  0.3, Vector3Perpendicular(FSunDirection) );


  // Вычисляем цвет солнца
  FSunColor := CalculateSunColor(FSeed);

  // Настройка света
  if FLight = 0 then
    FLight := R3D_CreateLight(R3D_LIGHT_DIR);

  R3D_SetLightDirection(FLight, FSunDirection);
  R3D_EnableLight(FLight);
  R3D_SetLightEnergy(FLight, 1.0);
  R3D_SetLightColorLinear(FLight, FSunColor);


  R3D_SetShadowUpdateMode(FLight, R3D_SHADOW_UPDATE_CONTINUOUS);
  R3D_EnableShadow(FLight);
     //    R3D_SetShadowUpdateMode(lights[i], R3D_SHADOW_UPDATE_MANUAL);
      //  R3D_EnableShadow(lights[i]);
  // Инвертируем для шейдера
  FSunDirection := Vector3Negate(FSunDirection);

  UpdateUniforms;

  // Writeln('INFO: NEBULASKY: ' + Format('Seed: %.3f, SunDir: (%.2f, %.2f, %.2f)',
   // [FSeed, FSunDirection.x, FSunDirection.y, FSunDirection.z]));
end;

procedure TNebulaSkybox.SetPlanet(PlanetType: Integer; Size: Single; Direction: TVector3);
begin
  FPlanetType := EnsureRange(PlanetType, 0, 7);
  FPlanetSize := EnsureRange(Size, 0.03, 0.5);
  FPlanetDirection := Vector3Normalize(Direction);

  UpdateUniforms;

  //// Writeln('INFO: PLANET: ' + Format('Type: %d, Size: %.3f, Dir: (%.2f, %.2f, %.2f)',
  //  [FPlanetType, FPlanetSize, FPlanetDirection.x, FPlanetDirection.y, FPlanetDirection.z]));
end;

procedure TNebulaSkybox.HidePlanet;
begin
  FPlanetSize := 0.0;
  UpdateUniforms;

  // Writeln('INFO: Planet hidden');
end;

procedure TNebulaSkybox.Update;
begin
  FBackGrounds.energy := Graphics.SkyEnergy;
  FBackGrounds.skyBlur := Graphics.SkyBlur;
  FAmbients.energy := Graphics.AmbientEnergy;
  R3D_ENVIRONMENT_SET('background', FBackGrounds);
  R3D_ENVIRONMENT_SET('ambient', FAmbients);
end;

end.


