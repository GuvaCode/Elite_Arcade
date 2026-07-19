unit GameGraphics;

{$mode ObjFPC}{$H+}

interface

uses
  RayLib, r3d, SysUtils, Classes, JsonTools;

type
  { TGameGraphics — настройки графики с возможностью сохранения/загрузки }
  TGameGraphics = class
  private
    { Антиалиасинг }
    FAAMode: TR3D_AntiAliasingMode;
    FAAPreset: TR3D_AntiAliasingPreset;

    { Фильтрация текстур }
    FTextureFilter: TTextureFilter;
    FTextureWrap: TTextureWrap;

    { Масштабирование при изменении разрешения }
    FUpscaleMode: TR3D_UpscaleMode;
    FDownscaleMode: TR3D_DownscaleMode;

    { Цветовое пространство }
    FColorSpace: TR3D_ColorSpace;

    { Блюм — свечение от ярких объектов (лазеры, двигатели) }
    FBloomEnabled: Boolean;
    FBloomIntensity: Single;      // Сила свечения [0.0–1.0]
    FBloomThreshold: Single;      // Порог яркости для свечения [0.0–1.0]

    { Тонмаппинг — преобразование HDR → LDR }
    FTonemapMode: TR3D_Tonemap;
    FTonemapExposure: Single;     // Яркость сцены [0.1–3.0]
    FTonemapWhite: Single;        // Белая точка [1.0–10.0]

    { Цветокоррекция }
    FBrightness: Single;          // Общая яркость [0.1–2.0]
    FContrast: Single;            // Контраст [0.1–1.0] (библиотека: >1.0 не работает)
    FSaturation: Single;          // Насыщенность цветов [0.0–2.0]

    { SSAO — экранирование окклюзии ambient }
    FSSAOEnabled: Boolean;
    FSSAOIntensity: Single;       // Сила теней [0.0–2.0]

    { SSR — экранные отражения }
    FSSREnabled: Boolean;

    { Автоэкспозиция — адаптация яркости под освещение }
    FAutoExposureEnabled: Boolean;
    FAutoExposureMinEV: Single;   // Минимальная экспозиция [-4.0–0.0]
    FAutoExposureMaxEV: Single;   // Максимальная экспозиция [0.0–4.0]

    { Глубина резкости (DoF) }
    FDoFEnabled: Boolean;

    { Туман }
    FFogEnabled: Boolean;

    { Скайбокс — яркость неба и ambient-освещения }
    FSkyEnergy: Single;           // Множитель яркости скайбокса [0.1–5.0]
    FAmbientEnergy: Single;       // Множитель яркости ambient-карты [0.1–5.0]
    FSkyBlur: Single;             // Размытие скайбокса [0.0–1.0]

    { Музыка }
    FMusicVolume: Single;         // Громкость фоновой музыки [0.0–1.0]

    function ClampContrast(V: Single): Single;
  public
    constructor Create;
    procedure Apply;
    procedure SaveToFile(const APath: string);
    procedure LoadFromFile(const APath: string);

    property AAMode: TR3D_AntiAliasingMode read FAAMode write FAAMode;
    property AAPreset: TR3D_AntiAliasingPreset read FAAPreset write FAAPreset;
    property TextureFilter: TTextureFilter read FTextureFilter write FTextureFilter;
    property TextureWrap: TTextureWrap read FTextureWrap write FTextureWrap;
    property UpscaleMode: TR3D_UpscaleMode read FUpscaleMode write FUpscaleMode;
    property DownscaleMode: TR3D_DownscaleMode read FDownscaleMode write FDownscaleMode;
    property ColorSpace: TR3D_ColorSpace read FColorSpace write FColorSpace;

    property BloomEnabled: Boolean read FBloomEnabled write FBloomEnabled;
    property BloomIntensity: Single read FBloomIntensity write FBloomIntensity;
    property BloomThreshold: Single read FBloomThreshold write FBloomThreshold;

    property TonemapMode: TR3D_Tonemap read FTonemapMode write FTonemapMode;
    property TonemapExposure: Single read FTonemapExposure write FTonemapExposure;
    property TonemapWhite: Single read FTonemapWhite write FTonemapWhite;

    property Brightness: Single read FBrightness write FBrightness;
    property Contrast: Single read FContrast write FContrast;
    property Saturation: Single read FSaturation write FSaturation;

    property SSAOEnabled: Boolean read FSSAOEnabled write FSSAOEnabled;
    property SSAOIntensity: Single read FSSAOIntensity write FSSAOIntensity;
    property SSREnabled: Boolean read FSSREnabled write FSSREnabled;

    property AutoExposureEnabled: Boolean read FAutoExposureEnabled write FAutoExposureEnabled;
    property AutoExposureMinEV: Single read FAutoExposureMinEV write FAutoExposureMinEV;
    property AutoExposureMaxEV: Single read FAutoExposureMaxEV write FAutoExposureMaxEV;

    property DoFEnabled: Boolean read FDoFEnabled write FDoFEnabled;
    property FogEnabled: Boolean read FFogEnabled write FFogEnabled;

    property SkyEnergy: Single read FSkyEnergy write FSkyEnergy;
    property AmbientEnergy: Single read FAmbientEnergy write FAmbientEnergy;
    property SkyBlur: Single read FSkyBlur write FSkyBlur;
    property MusicVolume: Single read FMusicVolume write FMusicVolume;
  end;

var
  Graphics: TGameGraphics;

const
  SETTINGS_PATH = 'data/settings/graphics.json';

implementation

constructor TGameGraphics.Create;
begin
  inherited Create;

  FAAMode := R3D_ANTI_ALIASING_MODE_SMAA;
  FAAPreset := R3D_ANTI_ALIASING_PRESET_MEDIUM;//R3D_ANTI_ALIASING_PRESET_ULTRA;
  FTextureFilter := TEXTURE_FILTER_TRILINEAR;
  FTextureWrap := TEXTURE_WRAP_CLAMP;
  FUpscaleMode := R3D_UPSCALE_BICUBIC;
  FDownscaleMode := R3D_DOWNSCALE_RGSS;
  FColorSpace := R3D_COLORSPACE_SRGB;

  FBloomEnabled := True;
  FBloomIntensity := 0.4;
  FBloomThreshold := 0.0;

  FTonemapMode := R3D_TONEMAP_ACES;//R3D_TONEMAP_LINEAR;
  FTonemapExposure := 1.0;
  FTonemapWhite := 1.0;

  FBrightness := 1.0;
  FContrast := 1.0;
  FSaturation := 1.0;

  FSSAOEnabled := False;
  FSSAOIntensity := 0.8;
  FSSREnabled := False;

  FAutoExposureEnabled := False;
  FAutoExposureMinEV := -1.0;
  FAutoExposureMaxEV := 1.0;

  FDoFEnabled := False;
  FFogEnabled := False;

  FSkyEnergy := 1.0;
  FAmbientEnergy := 1.0;
  FSkyBlur := 0.0;
  FMusicVolume := 0.5;
end;

function TGameGraphics.ClampContrast(V: Single): Single;
begin
  if V > 1.0 then
    Result := 1.0
  else if V < 0.1 then
    Result := 0.1
  else
    Result := V;
end;

procedure TGameGraphics.Apply;
var
  env: PR3D_Environment;
  bloomMode: TR3D_Bloom;
begin

  R3D_SetAntiAliasingMode(FAAMode);
  R3D_SetAntiAliasingPreset(FAAPreset);
  R3D_SetTextureFilter(FTextureFilter);
  R3D_SetTextureWrap(FTextureWrap);
  R3D_SetColorSpace(FColorSpace);
  R3D_SetUpscaleMode(FUpscaleMode);
  R3D_SetDownscaleMode(FDownscaleMode);

  env := R3D_GetEnvironment();
  if env = nil then Exit;

  if FBloomEnabled then
    bloomMode := R3D_BLOOM_MIX
  else
    bloomMode := R3D_BLOOM_DISABLED;

  env^.bloom.mode := bloomMode;
  env^.bloom.intensity := FBloomIntensity;
  env^.bloom.threshold := FBloomThreshold;
 // env^.bloom.levels := 0.5;
//  env^.bloom.softThreshold := 0.5;
 // env^.bloom.filterRadius := 1.0;

  env^.tonemap.mode := FTonemapMode;
  env^.tonemap.exposure := FTonemapExposure;
  env^.tonemap.white := FTonemapWhite;

  env^.color.brightness := FBrightness;
  env^.color.contrast := ClampContrast(FContrast);
  env^.color.saturation := FSaturation;

  env^.ssao.enabled := FSSAOEnabled;
  env^.ssao.intensity := FSSAOIntensity;
  env^.ssil.enabled := False;
  env^.ssgi.enabled := False;
  env^.ssr.enabled := FSSREnabled;

  if FAutoExposureEnabled then
    env^.autoExposure.minEV := FAutoExposureMinEV
  else
    env^.autoExposure.minEV := -1.0;
  env^.autoExposure.maxEV := FAutoExposureMaxEV;

  if FDoFEnabled then
    env^.dof.mode := R3D_DOF_ENABLED
  else
    env^.dof.mode := R3D_DOF_DISABLED;

 if FFogEnabled then
    env^.fog.mode := R3D_FOG_LINEAR
  else
    env^.fog.mode := R3D_FOG_DISABLED;

  env^.fog.start := 10.0;
  env^.fog.end_ := 200.0;
  env^.fog.density := 0.02;

  env^.volumetricFog.enabled := False;

  env^.background.energy := FSkyEnergy;
  env^.ambient.energy := FAmbientEnergy;
  env^.background.skyBlur := FSkyBlur;
end;

procedure TGameGraphics.SaveToFile(const APath: string);
var
  root, node: TJsonNode;
begin
  root := TJsonNode.Create;
  try
    node := root.Add('antiAliasing');
    node.Add('mode', Ord(FAAMode));
    node.Add('preset', Ord(FAAPreset));

    node := root.Add('texture');
    node.Add('filter', Ord(FTextureFilter));
    node.Add('wrap', Ord(FTextureWrap));
    node.Add('upscale', Ord(FUpscaleMode));
    node.Add('downscale', Ord(FDownscaleMode));
    node.Add('colorSpace', Ord(FColorSpace));

    node := root.Add('bloom');
    node.Add('enabled', FBloomEnabled);
    node.Add('intensity', FBloomIntensity);
    node.Add('threshold', FBloomThreshold);

    node := root.Add('tonemap');
    node.Add('mode', Ord(FTonemapMode));
    node.Add('exposure', FTonemapExposure);
    node.Add('white', FTonemapWhite);

    node := root.Add('color');
    node.Add('brightness', FBrightness);
    node.Add('contrast', FContrast);
    node.Add('saturation', FSaturation);

    node := root.Add('ssao');
    node.Add('enabled', FSSAOEnabled);
    node.Add('intensity', FSSAOIntensity);

    node := root.Add('ssr');
    node.Add('enabled', FSSREnabled);

    node := root.Add('autoExposure');
    node.Add('enabled', FAutoExposureEnabled);
    node.Add('minEV', FAutoExposureMinEV);
    node.Add('maxEV', FAutoExposureMaxEV);

    node := root.Add('dof');
    node.Add('enabled', FDoFEnabled);

    node := root.Add('fog');
    node.Add('enabled', FFogEnabled);

    node := root.Add('skybox');
    node.Add('skyEnergy', FSkyEnergy);
    node.Add('ambientEnergy', FAmbientEnergy);
    node.Add('skyBlur', FSkyBlur);

    node := root.Add('audio');
    node.Add('musicVolume', FMusicVolume);

    ForceDirectories(ExtractFilePath(APath));
    root.SaveToFile(APath);
  finally
    root.Free;
  end;
end;

procedure TGameGraphics.LoadFromFile(const APath: string);
var
  root, node: TJsonNode;
begin
  if not FileExists(APath) then
  begin
    Apply;
    Exit;
  end;

  root := TJsonNode.Create;
  try
    root.LoadFromFile(APath);

    node := root.Find('antiAliasing');
    if node <> nil then
    begin
      if node.Find('mode') <> nil then FAAMode := TR3D_AntiAliasingMode(Round(node.Find('mode').AsNumber));
      if node.Find('preset') <> nil then FAAPreset := TR3D_AntiAliasingPreset(Round(node.Find('preset').AsNumber));
    end;

    node := root.Find('texture');
    if node <> nil then
    begin
      if node.Find('filter') <> nil then FTextureFilter := TTextureFilter(Round(node.Find('filter').AsNumber));
      if node.Find('wrap') <> nil then FTextureWrap := TTextureWrap(Round(node.Find('wrap').AsNumber));
      if node.Find('upscale') <> nil then FUpscaleMode := TR3D_UpscaleMode(Round(node.Find('upscale').AsNumber));
      if node.Find('downscale') <> nil then FDownscaleMode := TR3D_DownscaleMode(Round(node.Find('downscale').AsNumber));
      if node.Find('colorSpace') <> nil then FColorSpace := TR3D_ColorSpace(Round(node.Find('colorSpace').AsNumber));
    end;

    node := root.Find('bloom');
    if node <> nil then
    begin
      if node.Find('enabled') <> nil then FBloomEnabled := node.Find('enabled').AsBoolean;
      if node.Find('intensity') <> nil then FBloomIntensity := node.Find('intensity').AsNumber;
      if node.Find('threshold') <> nil then FBloomThreshold := node.Find('threshold').AsNumber;
    end;

    node := root.Find('tonemap');
    if node <> nil then
    begin
      if node.Find('mode') <> nil then FTonemapMode := TR3D_Tonemap(Round(node.Find('mode').AsNumber));
      if node.Find('exposure') <> nil then FTonemapExposure := node.Find('exposure').AsNumber;
      if node.Find('white') <> nil then FTonemapWhite := node.Find('white').AsNumber;
    end;

    node := root.Find('color');
    if node <> nil then
    begin
      if node.Find('brightness') <> nil then FBrightness := node.Find('brightness').AsNumber;
      if node.Find('contrast') <> nil then FContrast := node.Find('contrast').AsNumber;
      if node.Find('saturation') <> nil then FSaturation := node.Find('saturation').AsNumber;
    end;

    node := root.Find('ssao');
    if node <> nil then
    begin
      if node.Find('enabled') <> nil then FSSAOEnabled := node.Find('enabled').AsBoolean;
      if node.Find('intensity') <> nil then FSSAOIntensity := node.Find('intensity').AsNumber;
    end;

    node := root.Find('ssr');
    if node <> nil then
      if node.Find('enabled') <> nil then FSSREnabled := node.Find('enabled').AsBoolean;

    node := root.Find('autoExposure');
    if node <> nil then
    begin
      if node.Find('enabled') <> nil then FAutoExposureEnabled := node.Find('enabled').AsBoolean;
      if node.Find('minEV') <> nil then FAutoExposureMinEV := node.Find('minEV').AsNumber;
      if node.Find('maxEV') <> nil then FAutoExposureMaxEV := node.Find('maxEV').AsNumber;
    end;

    node := root.Find('dof');
    if node <> nil then
      if node.Find('enabled') <> nil then FDoFEnabled := node.Find('enabled').AsBoolean;

    node := root.Find('fog');
    if node <> nil then
      if node.Find('enabled') <> nil then FFogEnabled := node.Find('enabled').AsBoolean;

    node := root.Find('skybox');
    if node <> nil then
    begin
      if node.Find('skyEnergy') <> nil then FSkyEnergy := node.Find('skyEnergy').AsNumber;
      if node.Find('ambientEnergy') <> nil then FAmbientEnergy := node.Find('ambientEnergy').AsNumber;
      if node.Find('skyBlur') <> nil then FSkyBlur := node.Find('skyBlur').AsNumber;
    end;

    node := root.Find('audio');
    if node <> nil then
      if node.Find('musicVolume') <> nil then FMusicVolume := node.Find('musicVolume').AsNumber;

    Apply;
  finally
    root.Free;
  end;
end;

end.
