unit uPlanetChart;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, ScreenManager, raylib, raygui, global, EliteUniverse, Math;

const
  SCREEN_PLANETCHART = $0004;

type
  TScreenChart = class(TGameScreen)
  private
    FSelectedPlanet: Integer;
    FHoverPlanet: Integer;

    FChartLeft: Integer;
    FChartTop: Integer;
    FChartW: Integer;
    FChartH: Integer;
    FScaleX: Single;
    FScaleY: Single;
    FChartCenterX: Single;
    FChartCenterY: Single;

    procedure CalcChartArea;
    function GalaxyToScreen(GalX, GalY: Integer; out SX, SY: Single): Boolean;
    function FindNearestPlanet(SX, SY: Single): Integer;
    procedure DrawChart;
    procedure DrawInfoPanel;
    function EconomyColor(Economy: Integer): TColorB;
    function GovernmentColor(Gov: Integer): TColorB;
    function FormatCash(Cash: Integer): string;
    procedure DrawCrosshair(SX, SY: Single; Size: Single; Color: TColorB);
  public
    procedure Init; override;
    procedure Shutdown; override;
    procedure Update(MoveCount: Single); override;
    procedure Render; override;
    procedure Show; override;
    procedure Hide; override;
  end;

implementation

procedure TScreenChart.Init;
begin
  FSelectedPlanet := -1;
  FHoverPlanet := -1;
end;

procedure TScreenChart.Shutdown;
begin
end;

function TScreenChart.FormatCash(Cash: Integer): string;
begin
  Result := FormatFloat('0.0', Cash / 10.0);
end;

function TScreenChart.EconomyColor(Economy: Integer): TColorB;
begin
  case Economy of
    0: Result := ColorCreate(255, 255, 255, 255);
    1: Result := ColorCreate(255, 234, 0, 255);
    2: Result := ColorCreate(255, 218, 0, 255);
    3: Result := ColorCreate(255, 202, 0, 255);
    4: Result := ColorCreate(255, 186, 0, 255);
    5: Result := ColorCreate(255, 170, 0, 255);
    6: Result := ColorCreate(255, 154, 0, 255);
    7: Result := ColorCreate(255, 138, 0, 255);
  else
    Result := WHITE;
  end;
end;

function TScreenChart.GovernmentColor(Gov: Integer): TColorB;
const
  GovColors: array[0..7] of TColorB = (
    (R:128; G:0;   B:178; A:255),
    (R:178; G:128; B:77;  A:255),
    (R:0;   G:255; B:77;  A:255),
    (R:255; G:204; B:26;  A:255),
    (R:255; G:0;   B:0;   A:255),
    (R:26;  G:128; B:255; A:255),
    (R:178; G:178; B:178; A:255),
    (R:178; G:255; B:255; A:255)
  );
begin
  if (Gov >= 0) and (Gov <= 7) then
    Result := GovColors[Gov]
  else
    Result := WHITE;
end;

procedure TScreenChart.CalcChartArea;
var
  P: TPlanet;
  Zoom: Single;
begin
  FChartLeft := (GetScreenWidth - 800) div 2 + 16;
  FChartTop := (GetScreenHeight - 600) div 2 + 60;
  FChartW := 480;
  FChartH := 600 - 80;

  P := Universe.GetPlanet(Universe.GetCurrentPlanetIndex);
  FChartCenterX := P.X;
  FChartCenterY := P.Y;

  Zoom := 1.0;
  FScaleX := FChartW / (64.0 * Zoom);
  FScaleY := FChartH / (2.0 * 64.0 * Zoom);
end;

function TScreenChart.GalaxyToScreen(GalX, GalY: Integer; out SX, SY: Single): Boolean;
var
  DX, DY: Single;
begin
  DX := (GalX - FChartCenterX) * FScaleX;
  DY := (GalY - FChartCenterY) * FScaleY;
  SX := FChartLeft + FChartW / 2 + DX;
  SY := FChartTop + FChartH / 2 + DY;
  Result := (SX >= FChartLeft - 10) and (SX <= FChartLeft + FChartW + 10) and
            (SY >= FChartTop - 10) and (SY <= FChartTop + FChartH + 10);
end;

function TScreenChart.FindNearestPlanet(SX, SY: Single): Integer;
var
  i, BestIdx: Integer;
  BestDist, D: Single;
  ScrX, ScrY: Single;
  P: TPlanet;
begin
  BestIdx := -1;
  BestDist := 12.0;

  for i := 0 to GALAXY_SIZE - 1 do
  begin
    P := Universe.GetPlanet(i);
    if GalaxyToScreen(P.X, P.Y, ScrX, ScrY) then
    begin
      D := Sqrt((SX - ScrX) * (SX - ScrX) + (SY - ScrY) * (SY - ScrY));
      if D < BestDist then
      begin
        BestDist := D;
        BestIdx := i;
      end;
    end;
  end;

  Result := BestIdx;
end;

procedure TScreenChart.DrawCrosshair(SX, SY: Single; Size: Single; Color: TColorB);
begin
  DrawLine(Trunc(SX - Size), Trunc(SY), Trunc(SX + Size), Trunc(SY), Color);
  DrawLine(Trunc(SX), Trunc(SY - Size), Trunc(SX), Trunc(SY + Size), Color);
end;

procedure TScreenChart.DrawChart;
var
  i: Integer;
  P: TPlanet;
  SX, SY: Single;
  FuelRadiusX, FuelRadiusY: Single;
  CurSX, CurSY: Single;
  MousePos: TVector2;
  NameStr: string;
  TextSize: TVector2;
  DotColor: TColorB;
  Dist01: Integer;
  InRange: Boolean;
  BlobSize: Single;
begin
  DrawRectangle(FChartLeft, FChartTop, FChartW, FChartH, ColorCreate(5, 5, 20, 255));
  DrawRectangleLines(FChartLeft, FChartTop, FChartW, FChartH, ColorCreate(60, 100, 160, 255));

  P := Universe.GetPlanet(Universe.GetCurrentPlanetIndex);
  if not GalaxyToScreen(P.X, P.Y, CurSX, CurSY) then
    Exit;

  FuelRadiusX := (Universe.Player.Fuel / 4.0) * FScaleX;
  DrawCircleLines(Trunc(CurSX), Trunc(CurSY), FuelRadiusX, ColorCreate(0, 255, 0, 120));
  DrawCircleLines(Trunc(CurSX), Trunc(CurSY), FuelRadiusX + 1, ColorCreate(0, 120, 0, 60));

  for i := 0 to GALAXY_SIZE - 1 do
  begin
    P := Universe.GetPlanet(i);
    if not GalaxyToScreen(P.X, P.Y, SX, SY) then
      Continue;

    if i = Universe.GetCurrentPlanetIndex then
      Continue;

    Dist01 := Universe.DistanceBetween(Universe.GetCurrentPlanetIndex, i);
    InRange := Dist01 <= Universe.Player.Fuel;

    if InRange then
      DotColor := EconomyColor(P.Economy)
    else
      DotColor := ColorCreate(80, 80, 80, 180);

    BlobSize := 2.0;
    if InRange then
      BlobSize := 3.0;
    if (i = FSelectedPlanet) or (i = FHoverPlanet) then
      BlobSize := 4.0;

    DrawCircle(Trunc(SX), Trunc(SY), BlobSize, DotColor);

    if InRange then
    begin
      NameStr := Universe.GetPlanetName(i);
      TextSize := MeasureTextEx(GameFont, PChar(NameStr), FONT_SIZE, 1);
      DrawTextEx(GameFont, PChar(NameStr),
        Vector2Create(SX + 10, SY - TextSize.y / 2),
        FONT_SIZE, 1, ColorCreate(255, 255, 200, 255));
    end;
  end;

  if (FSelectedPlanet >= 0) and (FSelectedPlanet <> Universe.GetCurrentPlanetIndex) then
  begin
    P := Universe.GetPlanet(FSelectedPlanet);
    if GalaxyToScreen(P.X, P.Y, SX, SY) then
    begin
      DrawLine(Trunc(CurSX), Trunc(CurSY), Trunc(SX), Trunc(SY),
        ColorCreate(255, 255, 0, 80));

      DrawCircleLines(Trunc(SX), Trunc(SY), 7, YELLOW);
      DrawCircleLines(Trunc(SX), Trunc(SY), 8, YELLOW);

      NameStr := Universe.GetPlanetName(FSelectedPlanet);
      TextSize := MeasureTextEx(GameFont, PChar(NameStr), FONT_SIZE, 1);
      DrawTextEx(GameFont, PChar(NameStr),
        Vector2Create(SX + 10, SY - TextSize.y / 2),
        FONT_SIZE, 1, GREEN);
    end;
  end;

  DrawCrosshair(CurSX, CurSY, 8, GREEN);

  DotColor := EconomyColor(Universe.GetPlanet(Universe.GetCurrentPlanetIndex).Economy);
  DrawCircle(Trunc(CurSX), Trunc(CurSY), 4, DotColor);

  MousePos := GetMousePosition;
  if CheckCollisionPointRec(MousePos, RectangleCreate(FChartLeft, FChartTop, FChartW, FChartH)) then
  begin
    FHoverPlanet := FindNearestPlanet(MousePos.x, MousePos.y);
  end
  else
    FHoverPlanet := -1;

  if IsMouseButtonPressed(MOUSE_LEFT_BUTTON) then
  begin
    if CheckCollisionPointRec(MousePos, RectangleCreate(FChartLeft, FChartTop, FChartW, FChartH)) then
    begin
      if (FHoverPlanet >= 0) and (FHoverPlanet <> Universe.GetCurrentPlanetIndex) then
      begin
        FSelectedPlanet := FHoverPlanet;
        if Universe.DistanceBetween(Universe.GetCurrentPlanetIndex, FSelectedPlanet) <= Universe.Player.Fuel then
          TargetPlanet := FSelectedPlanet
        else
          TargetPlanet := -1;
      end
      else
      begin
        FSelectedPlanet := -1;
        TargetPlanet := -1;
      end;
    end;
  end;
end;

procedure TScreenChart.DrawInfoPanel;
var
  OX, OY, InfoX, InfoY, PanelW: Integer;
  Planet: TPlanet;
  InfoText: string;
  Dist01: Integer;
  DistLY: Single;
  CanJump: Boolean;
begin
  OX := (GetScreenWidth - 800) div 2;
  OY := (GetScreenHeight - 600) div 2;
  PanelW := 800;
  InfoX := OX + 16 + 480 + 20;
  InfoY := OY + 60;

  InfoText := Format('Fuel: %.1f LY', [Universe.GetFuel]);
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), PChar(InfoText));

  if FSelectedPlanet >= 0 then
  begin
    Planet := Universe.GetPlanet(FSelectedPlanet);
    Dist01 := Universe.DistanceBetween(Universe.GetCurrentPlanetIndex, FSelectedPlanet);
    DistLY := Dist01 / 10.0;
    CanJump := Dist01 <= Universe.Player.Fuel;

    InfoY += 30;
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), 'SYSTEM DATA');
    InfoY += 24;

    InfoText := Format('Name: %s', [Planet.Name]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Distance: %.1f LY', [DistLY]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Economy: %s', [Universe.GetPlanetEconomy(FSelectedPlanet)]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Government: %s', [Universe.GetPlanetGovernment(FSelectedPlanet)]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Tech Level: %d', [Planet.TechLevel]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Population: %.1f B', [Planet.Population / 8.0]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Productivity: %d', [Planet.Productivity]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), PChar(InfoText));
    InfoY += 30;

    if CanJump then
      GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), 'Reachable - press G to jump')
    else
      GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), 'Out of range');
  end
  else
  begin
    InfoY += 30;
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18),
      'Click a planet on the chart');
  end;

  InfoY := OY + 600 - 80;
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), 'CURRENT');
  InfoY += 22;
  InfoText := Universe.GetPlanetName(Universe.GetCurrentPlanetIndex);
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), PChar(InfoText));
  InfoY += 22;
  InfoText := Format('Cash: %s CR', [FormatCash(Universe.GetCash)]);
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW - 32 - 480 - 20, 18), PChar(InfoText));
end;

procedure TScreenChart.Update(MoveCount: Single);
begin
  if IsKeyReleased(KEY_TAB) then
    ExitScreen(SCREEN_SPACE);
end;

procedure TScreenChart.Render;
var
  OX, OY: Integer;
begin
  ClearBackground(ColorCreate(10, 10, 30, 255));

  OX := (GetScreenWidth - 800) div 2;
  OY := (GetScreenHeight - 600) div 2;

  DrawRectangle(OX, OY, 800, 600, ColorCreate(20, 20, 50, 255));
  DrawRectangleLines(OX, OY, 800, 600, ColorCreate(80, 120, 200, 255));

  GuiSetStyle(DEFAULT, TEXT_ALIGNMENT, TEXT_ALIGN_CENTER);
  GuiLabel(RectangleCreate(OX, OY + 8, 800, 28), 'GALACTIC CHART');
  GuiSetStyle(DEFAULT, TEXT_ALIGNMENT, TEXT_ALIGN_LEFT);

  CalcChartArea;
  DrawChart;
  DrawInfoPanel;

  GuiSetStyle(DEFAULT, TEXT_ALIGNMENT, TEXT_ALIGN_CENTER);
  GuiLabel(RectangleCreate(OX, OY + 600 - 26, 800, 20),
    'Press [TAB] to close');
  GuiSetStyle(DEFAULT, TEXT_ALIGNMENT, TEXT_ALIGN_LEFT);

  DrawFPS(10, 10);
end;

procedure TScreenChart.Show;
begin
  inherited Show;
  ShowCursor;
  FSelectedPlanet := -1;
  FHoverPlanet := -1;
end;

procedure TScreenChart.Hide;
begin
  inherited Hide;
end;

end.
