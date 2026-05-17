unit ScreenLoader;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, ScreenManager, raylib, r3d, global, ModelManager, SpaceEngine, EliteUniverse;

type
  TScreenLoader = class(TGameScreen)
  private
    FLoadingStarted: Boolean;
    FLoadingComplete: Boolean;
    FCurrentIndex: Integer;
    FTotalResources: Integer;
    FBgTexture: TTexture;
    FLoaderName: string;
    FLoadTimer: Single;
    FExitTimer: Single;
  public
    procedure Init; override;
    procedure Shutdown; override;
    procedure Update(MoveCount: Single); override;
    procedure Render; override;
    procedure Show; override;
    procedure Hide; override;
  end;

implementation

// Список загружаемых звуков
const
  SoundFiles: array[0..8] of string = (
    'data/sound/bgs-m_fx_engineup1.ogg',
    'data/sound/bgs-m_fx_enginedown1.ogg',
    'data/sound/bgs-m_ambi_engine1.ogg',
    'data/sound/bgs-c_laser.ogg',
    'data/sound/bgs-c_hit.ogg',
    'data/sound/bgs-c_laserhits.ogg',
    'data/sound/bgs-c_energylow.ogg',
    'data/sound/bgs-c_cloak_fail.ogg',
    'data/sound/bgs-c_warning.ogg'
  );

// Список текстур планет
const
  TexturePlanetsFiles: array[0..36] of string = (
  'data/textures/planets/pack2_body1.png',
  'data/textures/planets/pack2_body2.png',
  'data/textures/planets/pack2_body3.png',
  'data/textures/planets/pack2_body4.png',
  'data/textures/planets/pack2_body5.png',
  'data/textures/planets/pack2_body6.png',
  'data/textures/planets/pack2_body7.png',
  'data/textures/planets/pack2_body8.png',
  'data/textures/planets/pack2_body9.png',
  'data/textures/planets/pack2_body10.png',
  'data/textures/planets/pack2_body11.png',
  'data/textures/planets/pack2_body12.png',
  'data/textures/planets/pack2_body13.png',
  'data/textures/planets/pack2_body14.png',
  'data/textures/planets/pack2_body15.png',
  'data/textures/planets/pack2_body16.png',
  'data/textures/planets/pack2_body17.png',
  'data/textures/planets/pack2_body18.png',
  'data/textures/planets/pack2_body19.png',
  'data/textures/planets/pack2_body20.png',
  'data/textures/planets/pack2_body21.png',
  'data/textures/planets/pack2_body22.png',
  'data/textures/planets/pack2_body23.png',
  'data/textures/planets/pack2_body24.png',
  'data/textures/planets/pack2_body25.png',
  'data/textures/planets/pack2_body26.png',
  'data/textures/planets/pack2_body27.png',
  'data/textures/planets/pack2_body28.png',
  'data/textures/planets/pack2_body29.png',
  'data/textures/planets/pack2_body30.png',
  'data/textures/planets/pack2_body31.png',
  'data/textures/planets/pack2_body32.png',
  'data/textures/planets/pack2_body33.png',
  'data/textures/planets/pack2_body34.png',
  'data/textures/planets/pack2_body35.png',
  'data/textures/planets/pack2_body36.png',
  'data/textures/clouds/Earth-Clouds-Map-min.png'
  );

// Список загружаемых моделей (без упрощённых версий)
const
  ModelFiles: array[0..46] of string = (
    'data/models/ships/asp_mk2.glb',
    'data/models/ships/boomber_01.glb',
    'data/models/ships/escape.glb',
    'data/models/ships/ferdelance.glb',
    'data/models/ships/krait.glb',
    'data/models/ships/python.glb',
    'data/models/ships/thargoid.glb',
    'data/models/ships/thargon.glb',
    'data/models/ships/viper.glb',
    'data/models/ships/missle.glb',
    'data/models/objects/asteroid/asteroid_1.glb',
    'data/models/objects/asteroid/asteroid_2.glb',
    'data/models/objects/asteroid/asteroid_3.glb',
    'data/models/objects/asteroid/asteroid_4.glb',
    'data/models/objects/asteroid/asteroid_5.glb',
    'data/models/objects/asteroid/asteroid_6.glb',
    'data/models/objects/asteroid/asteroid_7.glb',
    'data/models/objects/asteroid/asteroid_8.glb',
    'data/models/objects/asteroid/asteroid_9.glb',
    'data/models/objects/asteroid/asteroid_10.glb',
    'data/models/objects/asteroid/asteroid_11.glb',
    'data/models/objects/asteroid/asteroid_12.glb',
    'data/models/objects/asteroid/asteroid_13.glb',
    'data/models/objects/asteroid/asteroid_14.glb',
    'data/models/objects/asteroid/asteroid_15.glb',
    'data/models/objects/asteroid/boulder_1.glb',
    'data/models/objects/asteroid/boulder_2.glb',
    'data/models/objects/asteroid/boulder_3.glb',
    'data/models/objects/asteroid/boulder_4.glb',
    'data/models/objects/asteroid/boulder_5.glb',
    'data/models/objects/asteroid/boulder_6.glb',
    'data/models/objects/asteroid/boulder_7.glb',
    'data/models/objects/asteroid/boulder_8.glb',
    'data/models/objects/asteroid/boulder_9.glb',
    'data/models/objects/asteroid/rockchunk_1.glb',
    'data/models/objects/asteroid/rockchunk_2.glb',
    'data/models/objects/asteroid/rockchunk_3.glb',
    'data/models/objects/asteroid/rockchunk_4.glb',
    'data/models/objects/asteroid/rockchunk_5.glb',
    'data/models/objects/asteroid/rockchunk_6.glb',
    'data/models/objects/asteroid/splinter_1.glb',
    'data/models/objects/asteroid/splinter_2.glb',
    'data/models/objects/asteroid/splinter_3.glb',
    'data/models/objects/asteroid/splinter_4.glb',
    'data/models/objects/asteroid/splinter_5.glb',
    'data/models/objects/asteroid/splinter_6.glb',
    'data/models/objects/asteroid/splinter_7.glb'

  );

// Список моделей с коллайдерами (основная модель, упрощенная модель для коллайдера)
const
  ModelFilesWithCollider: array[0..3, 0..1] of string = (
    ('data/models/stations/coriolis.glb', 'data/models/stations/coriolis_collider.glb'),
    ('data/models/stations/dodo.glb', 'data/models/stations/dodo_collider.glb'),
    ('data/models/stations/hermit.glb', 'data/models/stations/hermit_collider.glb'),
    ('data/models/stations/ico.glb', 'data/models/stations/ico_collider.glb')
  );

{ TScreenLoader }

procedure TScreenLoader.Init;
begin
  FLoadingStarted := False;
  FLoadingComplete := False;
  FCurrentIndex := 0;
  // Общее количество ресурсов: звуки + текстуры планет + обычные модели + модели с коллайдерами
  FTotalResources := Length(SoundFiles) +
  Length(TexturePlanetsFiles) +
  Length(ModelFiles) +
  Length(ModelFilesWithCollider);

  FLoaderName := 'Preparing to load...';
  FLoadTimer := 0;
  FExitTimer := 0;

 // R3D_GetEnvironment()^.color.brightness:= 1.0;

  // Configure rendering effects
 // R3D_GetEnvironment()^.bloom.intensity:=0.1;
 // R3D_GetEnvironment()^.bloom.mode:=R3D_BLOOM_ADDITIVE;

 // R3D_ENVIRONMENT_SET('tonemap.mode', R3D_TONEMAP_AGX);

  FBgTexture := LoadTexture('data/textures/background/Bridge.png');
  ExpoTexture := LoadTexture('data/textures/gfx/Explosion.png');

  // Начальная загрузка шрифта (только ASCII)
  GameFont := LoadFont('data/fonts/Chakra Petch Rus/ChakraPetch-Regular.otf');
  LoadFontWithPreset(GameFont, 'data/fonts/Chakra Petch Rus/ChakraPetch-Regular.otf', 3);
end;

procedure TScreenLoader.Shutdown;
begin
  if FBgTexture.Id > 0 then
    UnloadTexture(FBgTexture);
end;

procedure TScreenLoader.Update(MoveCount: Single);
var
  i: Integer;
  idx: Integer;
  ModelIdx: Integer;
  SoundIdx: Integer;
  TextureIdx: Integer;
begin
  if not FLoadingStarted then
  begin
    FLoadingStarted := True;
    FCurrentIndex := 0;
    FLoadTimer := 0;
    FExitTimer := 0;
    Exit;
  end;

  if not FLoadingComplete then
  begin
    FLoadTimer := FLoadTimer + MoveCount;

    if (FLoadTimer >= 0.01) and (FCurrentIndex < FTotalResources) then
    begin
      // Определяем, какой ресурс загружать
      if FCurrentIndex < Length(SoundFiles) then
      begin
        // Загружаем звуки
        FLoaderName := 'Loading sound: ' + ExtractFileName(SoundFiles[FCurrentIndex]);
        case FCurrentIndex of
          0: EngineSound[0] := LoadSound(PChar(SoundFiles[FCurrentIndex]));
          1: EngineSound[1] := LoadSound(PChar(SoundFiles[FCurrentIndex]));
          2: EngineAmbient := LoadMusicStream(PChar(SoundFiles[FCurrentIndex]));
          3: LaserSound[0] := LoadSound(PChar(SoundFiles[FCurrentIndex]));
          4: ShipHit := LoadSound(PChar(SoundFiles[FCurrentIndex]));
          5: LaserHit := LoadSound(PChar(SoundFiles[FCurrentIndex]));
          6: EnergyLow := LoadSound(PChar(SoundFiles[FCurrentIndex]));
          7: LaserOverheat := LoadSound(PChar(SoundFiles[FCurrentIndex]));
          8: Warning := LoadSound(PChar(SoundFiles[FCurrentIndex]));
        end;
      end
      else
      begin
        // Индекс после звуков
        SoundIdx := FCurrentIndex - Length(SoundFiles);

        // Загружаем текстуры планет
        if SoundIdx < Length(TexturePlanetsFiles) then
        begin
          FLoaderName := 'Loading planet texture: ' + ExtractFileName(TexturePlanetsFiles[SoundIdx]);
          PlanetTexture[SoundIdx] := LoadTexture(PChar(TexturePlanetsFiles[SoundIdx]));
        end
        else
        begin
          // Индекс после текстур планет
          TextureIdx := SoundIdx - Length(TexturePlanetsFiles);

          // Проверяем, относится ли текущий индекс к моделям с коллайдерами
          if TextureIdx < Length(ModelFilesWithCollider) then
          begin
            // Загружаем модель с коллайдером
            FLoaderName := 'Loading model with collider: ' + ExtractFileName(ModelFilesWithCollider[TextureIdx, 0]);
            if Assigned(GlobalModelManager) then
              GlobalModelManager.AcquireModelWithEnhanced(
                ModelFilesWithCollider[TextureIdx, 0],  // основная модель
                ModelFilesWithCollider[TextureIdx, 1],  // упрощенная модель для коллайдера
                0                                 // флаги импорта
              );
          end
          else
          begin
            // Загружаем обычную модель без коллайдера
            ModelIdx := TextureIdx - Length(ModelFilesWithCollider);
            if ModelIdx < Length(ModelFiles) then
            begin
              FLoaderName := 'Loading model: ' + ExtractFileName(ModelFiles[ModelIdx]);
              if Assigned(GlobalModelManager) then
                GlobalModelManager.AcquireModel(ModelFiles[ModelIdx], 0);
            end;
          end;
        end;
      end;

      Inc(FCurrentIndex);
      FLoadTimer := 0;
    end;

    if FCurrentIndex >= FTotalResources then
    begin
      FLoadingComplete := True;
      FLoaderName := 'Loading complete!';
      FExitTimer := 0;
    end;
  end
  else if FLoadingComplete then
  begin
    // Создаём алиасы для лазерных звуков
    for i := 1 to MAX_LASER_SOUND - 1 do
      LaserSound[i] := LoadSoundAlias(LaserSound[0]);

    /// ГРОМКОСТЬ ЭФЕКТОВ
    SetFXVolume(0.5);

    // Выходим в космос
    Self.ExitScreen(SCREEN_SPACE);
  end;
end;

procedure TScreenLoader.Render;
var
  CenterX, CenterY: Integer;
  Progress: Single;
  ProgressText: string;
  SourceRect, DestRect: TRectangle;
  ScaleX, ScaleY: Single;
  DestWidth, DestHeight: Integer;
  TextSize: TVector2;
begin
  inherited Render;

  if FBgTexture.Id > 0 then
  begin
    ScaleX := GetScreenWidth / FBgTexture.Width;
    ScaleY := GetScreenHeight / FBgTexture.Height;

    if ScaleX > ScaleY then
    begin
      DestWidth := GetScreenWidth;
      DestHeight := Round(FBgTexture.Height * ScaleX);
    end
    else
    begin
      DestWidth := Round(FBgTexture.Width * ScaleY);
      DestHeight := GetScreenHeight;
    end;

    DestRect := RectangleCreate(
      (GetScreenWidth - DestWidth) div 2,
      (GetScreenHeight - DestHeight) div 2,
      DestWidth, DestHeight
    );

    SourceRect := RectangleCreate(0, 0, FBgTexture.Width, FBgTexture.Height);
    DrawTexturePro(FBgTexture, SourceRect, DestRect, Vector2Create(0, 0), 0, WHITE);
  end;

  CenterX := GetScreenWidth div 2;
  CenterY := GetScreenHeight - 100;

  if not FLoadingComplete then
  begin
    Progress := (FCurrentIndex / FTotalResources) * 100;
    ProgressText := Format('Прогресс загрузки: %.0f%% (%d/%d)',
      [Progress, FCurrentIndex, FTotalResources]);

    // Отрисовка названия текущего загружаемого ресурса
    if FLoaderName <> '' then
    begin
      TextSize := MeasureTextEx(GameFont, PChar(FLoaderName), FONT_SIZE, 1);
      DrawTextEx(GameFont, PChar(FLoaderName),
               Vector2Create(CenterX - TextSize.x / 2,
               CenterY - 30), FONT_SIZE, 1, WHITE);
    end;

    // Отрисовка прогресса загрузки
    TextSize := MeasureTextEx(GameFont, PChar(ProgressText), FONT_SIZE, 1);
    DrawTextEx(GameFont, PChar(ProgressText),
      Vector2Create(CenterX - TextSize.x / 2, CenterY + 10), FONT_SIZE, 1, SKYBLUE);
  end
  else
  begin
    // LOADING COMPLETE!
    TextSize := MeasureTextEx(GameFont, 'ЗАГРУЗКА ЗАВЕРШЕНА!', FONT_SIZE, 1);
    DrawTextEx(GameFont, 'ЗАГРУЗКА ЗАВЕРШЕНА!',
      Vector2Create(CenterX - TextSize.x / 2, CenterY - 10), FONT_SIZE, 1, GREENYELLOW);
  end;
end;

procedure TScreenLoader.Show;
begin
  inherited Show;
end;

procedure TScreenLoader.Hide;
begin
  inherited Hide;
end;

end.
