unit ScreenMenu;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, ScreenManager, raylib, raygui, raymath, r3d,
  SkyBox, global, SpaceEngine, EliteUniverse, GameSounds;

type

  { TScreenMenu }

  TScreenMenu = class(TGameScreen)
  private
    FLogoModel: TR3D_Model;
    FLogoCamera: TCamera3D;
    // FLogoLight: Integer;
    FLogoAngle: single;
    FSkyAngle: single;
    FSkyBasePos: TVector3;
    FSkyBaseTarget: TVector3;
    FTextLines: array[0..31] of string;
    FDemoStartTime: double;
    procedure DrawZatichka;
  public
    procedure Init; override;
    procedure Shutdown; override;
    procedure Update(MoveCount: single); override;
    procedure Render; override;
    procedure Show; override;
    procedure Hide; override;
  end;

implementation

procedure TScreenMenu.DrawZatichka;
var
  lineHeight, lineSpacing: single;
  fadeProgress, alpha: single;
  demoStartTime: single;
  i: integer;
  charsToShow: integer;
  lineProgress: single;
  lineY: single;
  color: TColor;
begin

  // Инициализируем время начала демо при первом вызове
  if FDemoStartTime = 0 then
    FDemoStartTime := GetTime;
  // Инициализируем время начала демо при первом вызове
  if FDemoStartTime = 0 then
    FDemoStartTime := GetTime;

  demoStartTime := GetTime - FDemoStartTime;

  //FramesCounter := FramesCounter + 1;

  // Вычисляем высоту одной строки и межстрочный интервал
  lineHeight := MeasureTextEx(GameFont, 'A', FONT_SIZE, 1).y;
  lineSpacing := lineHeight * 1.1;

  // Прогресс появления текста (0..1)
  fadeProgress := demoStartTime / 20.0;
  // Полное появление за 20 секунд
  if fadeProgress > 1.0 then
    fadeProgress := 1.0;

  // Рисуем каждую строку текста с эффектом печатания
  for i := 0 to High(FtextLines) do
  begin
    if FtextLines[i] <> '' then
    begin
      // textSize := FONT_SIZE;//MeasureTextEx(GameFont, PChar(FtextLines[i]), 22, 1);

      // Вычисляем прогресс для текущей строки

      if fadeProgress > (i * 0.025) then
      begin
        lineProgress := (fadeProgress - (i * 0.025)) * 6.0;
        if lineProgress > 1.0 then lineProgress := 1.0;
        if lineProgress < 0.0 then lineProgress := 0.0;
      end
      else
        lineProgress := 0.0;

      // Количество символов для отображения (эффект печатания)
      charsToShow := Trunc(lineProgress * Length(FtextLines[i]));

      // Альфа-канал для плавного появления
      alpha := lineProgress;
      if alpha > 1.0 then alpha := 1.0;

      // Фиксированная позиция строки сверху
      lineY := 30 + (i * lineSpacing);

      // Разные цвета для разных секций
      if (i = 0) then
        color := ColorAlpha(SKYBLUE, alpha) // Заголовок
      else if (i = 2) or (i = 9) or (i = 12) or (i = 15) or (i = 18) or (i = 25) then
        color := ColorAlpha(RED, alpha) // Подзаголовки
     // else if (i >= 32) then
     //   color := ColorAlpha(GREEN, alpha) // Подпись
      else
        color := ColorAlpha(WHITE, alpha); // Основной текст

      // Рисуем текст с эффектом печатания (только если помещается на экран)
      if (charsToShow > 0) and (lineY < GetScreenHeight - 50) then
      begin
        DrawTextPro(GameFont, TextSubtext(PChar(FtextLines[i]), 0, charsToShow),
          Vector2Create(50, lineY),
          Vector2Create(0, 0), 0, FONT_SIZE, 1, color);
      end;
    end;
  end;

end;

procedure TScreenMenu.Init;
begin

  // Текст в стиле release notes
  FtextLines[0] := 'ELITE Arcade Version 0.1 pre alpha.';
  FtextLines[1] := '';
  FtextLines[2] := 'The following opensource tools were used:';
  FtextLines[3] := 'raylib: github.com/raysan5/raylib';
  FtextLines[4] := 'raygui: github.com/raysan5/raygui';
  FtextLines[5] := 'R3D:    github.com/Bigfoot71/r3d';
  FtextLines[6] := 'Lazarus Ide: lazarus-ide.org';
  FtextLines[7] := 'Free pascal: freepascal.org ';
  FtextLines[8] := ' ';
  FtextLines[9] := 'Music:';
  FtextLines[10] := 'alkakrab';
  FtextLines[11] := '';
  FtextLines[12] := 'SFX:';
  FtextLines[13] := 'P.A.Groove and Svengali.';
  FtextLines[14] := '';
  FtextLines[15] := '2D Artist:';
  FtextLines[16] := ' Cat''s Tooth Studio';
  FtextLines[17] := '';
  FtextLines[18] := '3D Artist';
  FtextLines[19] := 'Griff';
  FtextLines[20] := 'Thomas Nalevaiko';
  FtextLines[21] := 'Katrin Korsun';
  FtextLines[22] := 'June Zhang';
  FtextLines[23] := 'RidgyTheFox';
  FtextLines[24] := '';
  FtextLines[25] := 'Control keys:';
  FtextLines[26] := 'Movement: w,s,a,q,e, left ctrl, space, and cursor keys';
  FtextLines[27] := 'Shot: left shift, and f - for missle';
  FtextLines[28] := 'Others: l - toogle light, t - target object, u - untarget object';
  FtextLines[29] := '+ or - for zoom radar';
  FtextLines[30] := 'h - for hyper jump, j - for boost';
  FtextLines[31] := '6 or 7 for show planet map';



  FLogoModel := R3D_LoadModelEx(pansichar('data/models/UI/logo.glb'),
    R3D_IMPORT_MESH_DATA);
  FLogoAngle := 0;
  FSkyAngle := 0;
  FSkyBasePos := Vector3Create(0, 0, -25.5);
  FSkyBaseTarget := Vector3Create(0, 0, 0);

  FLogoCamera.position := FSkyBasePos;
  FLogoCamera.target := FSkyBaseTarget;
  FLogoCamera.up := Vector3Create(0, 1, 0);
  FLogoCamera.fovy := 45;
  FLogoCamera.projection := CAMERA_PERSPECTIVE;

  // FLogoLight := R3D_CreateLight(R3D_LIGHT_DIR);
  // R3D_SetLightDirection(FLogoLight, Vector3Normalize(Vector3Create(-0.3, -1.0, 0.5)));
  //  R3D_SetLightRange(FLogoLight, 30.0);
  // R3D_SetLightEnergy(FLogoLight, 2.0);
  // R3D_SetLightColor(FLogoLight, ColorCreate(255, 240, 220, 255));
  // R3D_EnableLight(FLogoLight);
  PlayRandomMusic;
end;

procedure TScreenMenu.Shutdown;
begin

  UnloadTextures;
end;

procedure TScreenMenu.Update(MoveCount: single);
begin
  if IsKeyReleased(KEY_SPACE) then
  begin
    NewGame := True;
    GameClock := 3284 * 365 * 86400.0;
    Self.ExitScreen(SCREEN_SPACE);
  end;

  FLogoAngle := FLogoAngle - MoveCount * 0.3;
  FSkyAngle := FSkyAngle - MoveCount * 0.05;

  if Assigned(NebulaSkybox) then
    NebulaSkybox.Update;


  UpdateBackgroundMusic;
end;

procedure TScreenMenu.Render;
var
  CenterX: integer;
  TextSize: TVector2;
  LogoTransform: TMatrix;
  RotQuat: TQuaternion;
begin
  inherited Render;


  RotQuat := QuaternionFromEuler(0, FLogoAngle, 0);
  LogoTransform := QuaternionToMatrix(RotQuat);

  FLogoCamera.position := Vector3RotateByQuaternion(FSkyBasePos,
    QuaternionFromEuler(0, FSkyAngle, 0));
  FLogoCamera.target := Vector3RotateByQuaternion(FSkyBaseTarget,
    QuaternionFromEuler(0, FSkyAngle, 0));

  R3D_Begin(FLogoCamera);
  R3D_DrawModelPro(FLogoModel, LogoTransform);
  R3D_End();

  CenterX := GetScreenWidth div 2;

 { TextSize := MeasureTextEx(GameFont, 'NEW ELITE', FONT_SIZE * 3, 1);
  DrawTextEx(GameFont, 'NEW ELITE',
    Vector2Create(CenterX - TextSize.x / 2, GetScreenHeight - 150),
    FONT_SIZE * 3, 1, GREENYELLOW);  }
 // DrawZatichka;

  TextSize := MeasureTextEx(GameFont, 'PRESS SPACE TO START', FONT_SIZE, 1);
  DrawTextEx(GameFont, 'PRESS SPACE TO START',
    Vector2Create(CenterX - TextSize.x / 2, GetScreenHeight - 80),
    FONT_SIZE, 1, WHITE);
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
