unit GameGraphics;
{$mode ObjFPC}{$H+}

interface

uses
  RayLib, r3d, SysUtils, Classes, JsonTools;

type
  TScreenResolution = record
    Width: Integer;
    Height: Integer;
  end;
  TResolutionArray = array of TScreenResolution;

  TGameGraphics = class
  private
    FAAMode: TR3D_AntiAliasingMode;
    FAAPreset: TR3D_AntiAliasingPreset;
    FTextureFilter: TTextureFilter;
    FTextureWrap: TTextureWrap;
    FUpscaleMode: TR3D_UpscaleMode;
    FDownscaleMode: TR3D_DownscaleMode;
    FColorSpace: TR3D_ColorSpace;
    FBloomEnabled: Boolean;
    FBloomIntensity: Single;
    FBloomThreshold: Single;
    FTonemapMode: TR3D_Tonemap;
    FTonemapExposure: Single;
    FTonemapWhite: Single;
    FBrightness: Single;
    FContrast: Single;
    FSaturation: Single;
    FSSAOEnabled: Boolean;
    FSSAOIntensity: Single;
    FSSREnabled: Boolean;
    FAutoExposureEnabled: Boolean;
    FAutoExposureMinEV: Single;
    FAutoExposureMaxEV: Single;
    FDoFEnabled: Boolean;
    FFogEnabled: Boolean;
    FSkyEnergy: Single;
    FAmbientEnergy: Single;
    FSkyBlur: Single;
    FVSyncEnabled: Boolean;
    FFullScreen: Boolean;
    FResolutionH: Single;
    FResolutionW: Single;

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
    property FullScreen: Boolean read FFullScreen write FFullScreen;
    property VSyncEnabled: Boolean read FVSyncEnabled write FVSyncEnabled;
    property ResolutionW: Single read FResolutionW write FResolutionW;
    property ResolutionH: Single read FResolutionH write FResolutionH;
  end;

function GetSupportedResolutions: TResolutionArray;

var
  Graphics: TGameGraphics;

// ИСПРАВЛЕНИЕ 1: Кроссплатформенный путь с использованием DirectorySeparator
const
  SETTINGS_PATH = 'data' + DirectorySeparator + 'settings' + DirectorySeparator + 'graphics.json';

implementation

{$IFDEF MSWINDOWS}
uses Windows;
{$ENDIF}
{$IFDEF LINUX}
uses Process, RegExpr;
{$ENDIF}

function ContainsRes(const Arr: TResolutionArray; W, H: Integer): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to High(Arr) do
    if (Arr[i].Width = W) and (Arr[i].Height = H) then
      Exit(True);
end;

procedure AddRes(var Arr: TResolutionArray; W, H: Integer);
var
  Len: Integer;
begin
  if ContainsRes(Arr, W, H) then Exit;
  Len := Length(Arr);
  SetLength(Arr, Len + 1);
  Arr[Len].Width := W;
  Arr[Len].Height := H;
end;

function GetSupportedResolutions: TResolutionArray;
{$IFDEF MSWINDOWS}
var
  dm: DEVMODEW;
  i: Integer;
begin
  SetLength(Result, 0);
  i := 0;
  FillChar(dm, SizeOf(dm), 0);
  dm.dmSize := SizeOf(dm);

  while EnumDisplaySettingsW(nil, i, dm) do
  begin
    AddRes(Result, dm.dmPelsWidth, dm.dmPelsHeight);
    Inc(i);
  end;
end;
{$ENDIF}

{$IFDEF LINUX}
var
  Proc: TProcess;
  Output: TStringList;
  Re: TRegExpr;
  W, H: Integer;
begin
  SetLength(Result, 0);
  Proc := TProcess.Create(nil);
  Output := TStringList.Create;
  Re := TRegExpr.Create;
  try
    Proc.Executable := 'xrandr';
    Proc.Options := Proc.Options + [poWaitOnExit, poUsePipes];
    Proc.ShowWindow := swoHIDE;
    Proc.Execute;
    Output.LoadFromStream(Proc.Output);

    Re.Expression := '(\d{3,5})x(\d{3,5})';
    if Re.Exec(Output.Text) then
    begin
      repeat
        W := StrToIntDef(Re.Match[1], 0);
        H := StrToIntDef(Re.Match[2], 0);
        if (W > 0) and (H > 0) then
          AddRes(Result, W, H);
      until not Re.ExecNext;
    end;
  finally
    Re.Free;
    Output.Free;
    Proc.Free;
  end;
end;
{$ENDIF}

{ === TGameGraphics === }

constructor TGameGraphics.Create;
begin
  inherited Create;
  FAAMode := R3D_ANTI_ALIASING_MODE_SMAA;
  FAAPreset := R3D_ANTI_ALIASING_PRESET_MEDIUM;
  FTextureFilter := TEXTURE_FILTER_TRILINEAR;
  FTextureWrap := TEXTURE_WRAP_CLAMP;
  FUpscaleMode := R3D_UPSCALE_BICUBIC;
  FDownscaleMode := R3D_DOWNSCALE_RGSS;
  FColorSpace := R3D_COLORSPACE_SRGB;
  FBloomEnabled := True;
  FBloomIntensity := 0.4;
  FBloomThreshold := 0.0;
  FTonemapMode := R3D_TONEMAP_ACES;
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

  // ИСПРАВЛЕНИЕ 2: Безопасные значения по умолчанию.
  // GetScreenWidth может вернуть 0, если окно еще не создано.
  FResolutionW := 1280;
  FResolutionH := 720;

  // Пытаемся получить текущее разрешение, если окно уже инициализировано
  if GetScreenWidth > 0 then FResolutionW := GetScreenWidth;
  if GetScreenHeight > 0 then FResolutionH := GetScreenHeight;

  FFullScreen := True;
  FVSyncEnabled := True;
end;

function TGameGraphics.ClampContrast(V: Single): Single;
begin
  if V > 1.0 then Result := 1.0
  else if V < 0.1 then Result := 0.1
  else Result := V;
end;

procedure TGameGraphics.Apply;
var
  env: PR3D_Environment;
  bloomMode: TR3D_Bloom;
  resW, resH: Integer;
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

  if FBloomEnabled then bloomMode := R3D_BLOOM_MIX
  else bloomMode := R3D_BLOOM_DISABLED;

  env^.bloom.mode := bloomMode;
  env^.bloom.intensity := FBloomIntensity;
  env^.bloom.threshold := FBloomThreshold;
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

  if FAutoExposureEnabled then env^.autoExposure.minEV := FAutoExposureMinEV
  else env^.autoExposure.minEV := -1.0;
  env^.autoExposure.maxEV := FAutoExposureMaxEV;

  if FDoFEnabled then env^.dof.mode := R3D_DOF_ENABLED
  else env^.dof.mode := R3D_DOF_DISABLED;

  if FFogEnabled then env^.fog.mode := R3D_FOG_LINEAR
  else env^.fog.mode := R3D_FOG_DISABLED;
  env^.fog.start := 10.0;
  env^.fog.end_ := 200.0;
  env^.fog.density := 0.02;
  env^.volumetricFog.enabled := False;
  env^.background.energy := FSkyEnergy;
  env^.ambient.energy := FAmbientEnergy;
  env^.background.skyBlur := FSkyBlur;

  // ИСПРАВЛЕНИЕ 3: Корректная и безопасная логика применения окна в Raylib
  resW := Round(FResolutionW);
  resH := Round(FResolutionH);

  // Защита от некорректных значений
  if resW < 320 then resW := 320;
  if resH < 240 then resH := 240;

  R3D_SetResolution(resW, resH);

  if FFullScreen then
  begin
    if not IsWindowState(FLAG_FULLSCREEN_MODE) then
      ToggleFullscreen(); // Безопасный вход в полноэкранный режим
  end
  else
  begin
    if IsWindowState(FLAG_FULLSCREEN_MODE) then
      ToggleFullscreen(); // Безопасный выход из полноэкранного режима

    SetWindowSize(resW, resH);
    // Центрирование окна
    SetWindowPosition(
      (GetMonitorWidth(GetCurrentMonitor()) - resW) div 2,
      (GetMonitorHeight(GetCurrentMonitor()) - resH) div 2
    );
  end;

  // Корректное применение VSync
  if FVSyncEnabled then
    SetWindowState(FLAG_VSYNC_HINT)
  else
    ClearWindowState(FLAG_VSYNC_HINT);
end;

procedure TGameGraphics.SaveToFile(const APath: string);
var
  root, node: TJsonNode;
  DirPath: string;
begin
  root := TJsonNode.Create;
  try
    node := root.Add('display');
    node.Add('width', FResolutionW);
    node.Add('height', FResolutionH);
    node.Add('fullscreen', FFullScreen);
    node.Add('vsync', FVSyncEnabled);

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

    // ИСПРАВЛЕНИЕ 4: Использование ExpandFileName для гарантированного создания директорий в Windows
    DirPath := ExtractFilePath(ExpandFileName(APath));
    if DirPath <> '' then
      ForceDirectories(DirPath);

    root.SaveToFile(APath);
  finally
    root.Free;
  end;
end;

{ Вспомогательные функции для безопасного чтения (чтобы не делать Find дважды) }
procedure ReadNodeValue(Node: TJsonNode; const Key: string; out Value: Single);
var
  Child: TJsonNode;
begin
  Child := Node.Find(Key);
  if Child <> nil then Value := Child.AsNumber;
end;

procedure ReadNodeValue(Node: TJsonNode; const Key: string; out Value: Boolean);
var
  Child: TJsonNode;
begin
  Child := Node.Find(Key);
  if Child <> nil then Value := Child.AsBoolean;
end;

procedure ReadNodeValue(Node: TJsonNode; const Key: string; out Value: Integer);
var
  Child: TJsonNode;
begin
  Child := Node.Find(Key);
  if Child <> nil then Value := Round(Child.AsNumber);
end;

procedure TGameGraphics.LoadFromFile(const APath: string);
var
  root, node: TJsonNode;
  FileStream: TFileStream;
  JsonContent: string;
begin
  if not FileExists(APath) then
  begin
    Apply; // Файла нет - применяем дефолтные настройки
    Exit;
  end;

  root := TJsonNode.Create;
  try
    try
      // 1. Читаем файл вручную в строку
      FileStream := TFileStream.Create(APath, fmOpenRead or fmShareDenyWrite);
      try
        if FileStream.Size > 0 then
        begin
          SetLength(JsonContent, FileStream.Size);
          FileStream.ReadBuffer(PChar(JsonContent)^, FileStream.Size);
        end
        else
          JsonContent := '{}'; // Пустой файл считаем пустым объектом
      finally
        FileStream.Free;
      end;

      // 2. УДАЛЕНИЕ UTF-8 BOM (Главный виновник падений в Windows)
      // BOM - это 3 байта: #$EF#$BB#$BF
      if (Length(JsonContent) >= 3) and
         (JsonContent[1] = #$EF) and
         (JsonContent[2] = #$BB) and
         (JsonContent[3] = #$BF) then
      begin
        Delete(JsonContent, 1, 3);
      end;

      // 3. Безопасный парсинг (точно как в официальных тестах JsonTools)
      root.Parse(JsonContent);

    except
      on E: Exception do
      begin
        // ЛОВУШКА ИСКЛЮЧЕНИЙ: Если JSON битый, с BOM или невалидный,
        // мы НЕ падаем, а просто загружаем настройки по умолчанию.
        // (Можно раскомментировать строку ниже для отладки в консоли)
        // WriteLn('Ошибка загрузки JSON: ', E.Message);
        Apply;
        Exit;
      end;
    end;

    // 4. Чтение данных (если парсинг прошел успешно)
    node := root.Find('display');
    if node <> nil then
    begin
      ReadNodeValue(node, 'width', FResolutionW);
      ReadNodeValue(node, 'height', FResolutionH);
      ReadNodeValue(node, 'fullscreen', FFullScreen);
      ReadNodeValue(node, 'vsync', FVSyncEnabled);
    end;

    node := root.Find('antiAliasing');
    if node <> nil then
    begin
      ReadNodeValue(node, 'mode', Integer(FAAMode));
      ReadNodeValue(node, 'preset', Integer(FAAPreset));
    end;

    node := root.Find('texture');
    if node <> nil then
    begin
      ReadNodeValue(node, 'filter', Integer(FTextureFilter));
      ReadNodeValue(node, 'wrap', Integer(FTextureWrap));
      ReadNodeValue(node, 'upscale', Integer(FUpscaleMode));
      ReadNodeValue(node, 'downscale', Integer(FDownscaleMode));
      ReadNodeValue(node, 'colorSpace', Integer(FColorSpace));
    end;

    node := root.Find('bloom');
    if node <> nil then
    begin
      ReadNodeValue(node, 'enabled', FBloomEnabled);
      ReadNodeValue(node, 'intensity', FBloomIntensity);
      ReadNodeValue(node, 'threshold', FBloomThreshold);
    end;

    node := root.Find('tonemap');
    if node <> nil then
    begin
      ReadNodeValue(node, 'mode', Integer(FTonemapMode));
      ReadNodeValue(node, 'exposure', FTonemapExposure);
      ReadNodeValue(node, 'white', FTonemapWhite);
    end;

    node := root.Find('color');
    if node <> nil then
    begin
      ReadNodeValue(node, 'brightness', FBrightness);
      ReadNodeValue(node, 'contrast', FContrast);
      ReadNodeValue(node, 'saturation', FSaturation);
    end;

    node := root.Find('ssao');
    if node <> nil then
    begin
      ReadNodeValue(node, 'enabled', FSSAOEnabled);
      ReadNodeValue(node, 'intensity', FSSAOIntensity);
    end;

    node := root.Find('ssr');
    if node <> nil then
      ReadNodeValue(node, 'enabled', FSSREnabled);

    node := root.Find('autoExposure');
    if node <> nil then
    begin
      ReadNodeValue(node, 'enabled', FAutoExposureEnabled);
      ReadNodeValue(node, 'minEV', FAutoExposureMinEV);
      ReadNodeValue(node, 'maxEV', FAutoExposureMaxEV);
    end;

    node := root.Find('dof');
    if node <> nil then
      ReadNodeValue(node, 'enabled', FDoFEnabled);

    node := root.Find('fog');
    if node <> nil then
      ReadNodeValue(node, 'enabled', FFogEnabled);

    node := root.Find('skybox');
    if node <> nil then
    begin
      ReadNodeValue(node, 'skyEnergy', FSkyEnergy);
      ReadNodeValue(node, 'ambientEnergy', FAmbientEnergy);
      ReadNodeValue(node, 'skyBlur', FSkyBlur);
    end;

    // Применяем загруженные настройки
    Apply;

  finally
    root.Free; // Освобождаем память, как в Test2..Test7
  end;
end;

end.
