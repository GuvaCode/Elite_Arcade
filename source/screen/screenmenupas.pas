unit screenmenupas;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, ScreenManager, raylib, raygui, r3d, global, SpaceEngine, EliteUniverse, GameSounds;

type
  TScreenMenu= class(TGameScreen)
  private
    FLoadingStarted: Boolean;
    FLoadingComplete: Boolean;
    FCurrentIndex: Integer;
    FTotalResources: Integer;
  //  FBgTexture: TTexture;
    FLoaderName: string;
    FLoadAccumulator: Double;   // Аккумулятор времени вместо FLastLoadTime
    FLoadDelay: Double;
  public
    procedure Init; override;
    procedure Shutdown; override;
    procedure Update(MoveCount: Single); override;
    procedure Render; override;
    procedure Show; override;
    procedure Hide; override;
  end;

implementation

// Список текстур планет
const
  TexturePlanetsFiles: array[0..0] of string = (
    'data/textures/clouds/Earth-Clouds-Map-min.png'
  );

{ TScreenLoader }

procedure TScreenMenu.Init;
begin
  FLoadingStarted := False;
  FLoadingComplete := False;
  FCurrentIndex := 0;
  FTotalResources := Length(SoundFiles) + Length(TexturePlanetsFiles);

  //TraceLog(LOG_INFO, '=== ScreenLoader Init ===');
  //TraceLog(LOG_INFO,'Total resources to load: ', FTotalResources);

  FLoaderName := 'Preparing to load...';
  FLoadAccumulator := 0;
  FLoadDelay := 0.016; // ~60 FPS - задержка между загрузками

  BgTexture := LoadTexture('data/textures/background/Bridge.png');
  ExpoTexture := LoadTexture('data/textures/gfx/Explosion.png');

  GameFont := LoadFont('data/fonts/monocode-medium.ttf');
  LoadFontWithPreset(GameFont, 'data/fonts/monocode-medium.ttf', 3);
  SetTextureFilter(GameFont.texture, TEXTURE_FILTER_POINT);
  GuiLoadStyle('data/style_cyber.rgs');
  GuiSetFont(GameFont);


  NebulaSkybox := TNebulaSkybox.Create(GetScreenWidth, GetScreenHeight);
  NebulaSkybox.SetNebulaIndex(Universe.GetCurrentPlanetIndex);



end;

procedure TScreenMenu.Shutdown;
begin
  // if FBgTexture.Id > 0 then
  //  UnloadTexture(FBgTexture);
  UnloadTextures;
end;

procedure TScreenMenu.Update(MoveCount: Single);
var
  idx: Integer;
begin
  if not FLoadingStarted then
  begin
    //TraceLog(LOG_INFO,'ScreenLoader: Starting load process...');
    FLoadingStarted := True;
    FCurrentIndex := 0;
    FLoadAccumulator := 0;
    Exit;
  end;

  if not FLoadingComplete then
  begin
    FLoadAccumulator := FLoadAccumulator + MoveCount;

    if (FLoadAccumulator >= FLoadDelay) and (FCurrentIndex < FTotalResources) then
    begin
      FLoadAccumulator := FLoadAccumulator - FLoadDelay;

      //// // Writeln(Format('Loading resource %d/%d', [FCurrentIndex + 1, FTotalResources]));

      if FCurrentIndex < Length(SoundFiles) then
      begin
        FLoaderName := 'Loading sounds...';
        // TraceLog(LOG_INFO,'  -> Loading all sounds via GameSounds');
        LoadAllSounds;
        FCurrentIndex := Length(SoundFiles);
      end
      else
      begin
        idx := FCurrentIndex - Length(SoundFiles);

        if idx < Length(TexturePlanetsFiles) then
        begin
          FLoaderName := 'Loading planet texture: ' + ExtractFileName(TexturePlanetsFiles[idx]);
          //TraceLog(LOG_INFO, PAnsiChar('> ' + FLoaderName) );
          PlanetTexture[idx] := LoadTexture(PChar(TexturePlanetsFiles[idx]));
          Inc(FCurrentIndex);
        end;
      end;
    end;

    if FCurrentIndex >= FTotalResources then
    begin
      // TraceLog(LOG_INFO,'All resources loaded successfully!');
      FLoadingComplete := True;
      FLoaderName := 'Loading complete!';
      //TraceLog(LOG_INFO,'Exiting to space screen...');
      Self.ExitScreen(SCREEN_SPACE);
    end;
  end;
end;

procedure TScreenMenu.Render;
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

  CenterX := GetScreenWidth div 2;
  CenterY := GetScreenHeight - 100;

  if not FLoadingComplete then
  begin
    Progress := (FCurrentIndex / FTotalResources) * 100;
    ProgressText := Format('Loading progress: %.0f%% (%d/%d)',
      [Progress, FCurrentIndex, FTotalResources]);

    if FLoaderName <> '' then
    begin
      TextSize := MeasureTextEx(GameFont, PChar(FLoaderName), FONT_SIZE, 1);
      DrawTextEx(GameFont, PChar(FLoaderName),
               Vector2Create(CenterX - TextSize.x / 2,
               CenterY - 30), FONT_SIZE, 1, WHITE);
    end;

    TextSize := MeasureTextEx(GameFont, PChar(ProgressText), FONT_SIZE, 1);
    DrawTextEx(GameFont, PChar(ProgressText),
      Vector2Create(CenterX - TextSize.x / 2, CenterY + 10), FONT_SIZE, 1, SKYBLUE);
  end
  else
  begin
    TextSize := MeasureTextEx(GameFont, 'LOADING COMPLETE!', FONT_SIZE, 1);
    DrawTextEx(GameFont, 'LOADING COMPLETE!',
      Vector2Create(CenterX - TextSize.x / 2, CenterY - 10), FONT_SIZE, 1, GREENYELLOW);

    // todo


  end;
end;

procedure TScreenMenu.Show;
begin
  inherited Show;
end;

procedure TScreenMenu.Hide;
begin
  inherited Hide;
end;

end.
