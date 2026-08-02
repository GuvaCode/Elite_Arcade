unit uLocalChart;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, raylib, raygui, global, EliteUniverse, Math;

type

  { TLocalChart }

  TLocalChart = class
  private
    FVisible: Boolean;
    FWindowRect: TRectangle;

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
    procedure SetVisible(AValue: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Toggle;
    function isToggle: Boolean;
    procedure Update(DeltaTime: Single);
    procedure Render;
    property Visible: Boolean read FVisible write SetVisible;
  end;

implementation

constructor TLocalChart.Create;
begin
  inherited Create;
  FVisible := False;
  FSelectedPlanet := -1;
  FHoverPlanet := -1;
  FWindowRect := RectangleCreate(
    (GetScreenWidth - 800) div 2,
    (GetScreenHeight - 600) div 2,
    800, 600
  );
end;

destructor TLocalChart.Destroy;
begin
  inherited Destroy;
end;

procedure TLocalChart.Toggle;
begin
  FVisible := not FVisible;
  if FVisible then
    ShowCursor
  else
    HideCursor;
end;

function TLocalChart.isToggle: Boolean;
begin
  FVisible := not FVisible;
  if FVisible then
    ShowCursor
  else
    HideCursor;
  result:= FVisible;
end;

procedure TLocalChart.Update(DeltaTime: Single);
begin
end;

function TLocalChart.FormatCash(Cash: Integer): string;
begin
  Result := FormatFloat('0.0', Cash / 10.0);
end;

function TLocalChart.EconomyColor(Economy: Integer): TColorB;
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

function TLocalChart.GovernmentColor(Gov: Integer): TColorB;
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

procedure TLocalChart.CalcChartArea;
var
  P: TPlanet;
  Zoom: Single;
begin
  FChartLeft := Round(FWindowRect.x) + 10;
  FChartTop := Round(FWindowRect.y) + 38;
  FChartW := 480;
  FChartH := Round(FWindowRect.height) - 50;

  P := Universe.GetPlanet(Universe.GetCurrentPlanetIndex);
  FChartCenterX := P.X;
  FChartCenterY := P.Y;

  Zoom := 1.0;
  FScaleX := FChartW / (64.0 * Zoom);
  FScaleY := FChartH / (2.0 * 64.0 * Zoom);
end;

function TLocalChart.GalaxyToScreen(GalX, GalY: Integer; out SX, SY: Single): Boolean;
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

function TLocalChart.FindNearestPlanet(SX, SY: Single): Integer;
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

procedure TLocalChart.DrawCrosshair(SX, SY: Single; Size: Single; Color: TColorB);
begin
  DrawLine(Trunc(SX - Size), Trunc(SY), Trunc(SX + Size), Trunc(SY), Color);
  DrawLine(Trunc(SX), Trunc(SY - Size), Trunc(SX), Trunc(SY + Size), Color);
end;

procedure TLocalChart.SetVisible(AValue: Boolean);
begin
  if FVisible=AValue then Exit;
  FVisible:=AValue;
    if FVisible then
    ShowCursor
  else
    HideCursor;
end;

procedure TLocalChart.DrawChart;
var
  i: Integer;
  P: TPlanet;
  SX, SY: Single;
  FuelRadiusX: Single;
  CurSX, CurSY: Single;
  MousePos: TVector2;
  NameStr: string;
  TextSize: TVector2;
  DotColor: TColorB;
  Dist01: Integer;
  InRange: Boolean;
  BlobSize: Single;
  PanelRect: TRectangle;
  PX, PY, PW, PH: Integer;
begin
  PX := Round(FWindowRect.x) + 10;
  PY := Round(FWindowRect.y) + 38;
  PW := 490;
  PH := Round(FWindowRect.height) - 50;

  PanelRect := RectangleCreate(PX, PY, PW, PH);
  GuiPanel(PanelRect, 'MAP');

  FChartLeft := PX + 4;
  FChartTop := PY + 28;
  FChartW := PW - 8;
  FChartH := PH - 32;

  BeginScissorMode(FChartLeft, FChartTop, FChartW, FChartH);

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

  EndScissorMode;
end;

procedure TLocalChart.DrawInfoPanel;
var
  OX, OY, InfoX, InfoY, PanelW, PanelH: Integer;
  Planet: TPlanet;
  InfoText: string;
  Dist01: Integer;
  DistLY: Single;
  CanJump: Boolean;
  PanelRect: TRectangle;
begin
  OX := Round(FWindowRect.x);
  OY := Round(FWindowRect.y);
  PanelW := Round(FWindowRect.width) - 490 - 30;
  PanelH := Round(FWindowRect.height) - 50;
  InfoX := OX + 490 + 20;
  InfoY := OY + 38;

  PanelRect := RectangleCreate(InfoX, InfoY, PanelW, PanelH);
  GuiPanel(PanelRect, 'INFORMATION');

  InfoY += 28;
  InfoX += 10;
  PanelW -= 20;

  InfoText := Format('Fuel: %.1f LY', [Universe.GetFuel]);
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));

  if FSelectedPlanet >= 0 then
  begin
    Planet := Universe.GetPlanet(FSelectedPlanet);
    Dist01 := Universe.DistanceBetween(Universe.GetCurrentPlanetIndex, FSelectedPlanet);
    DistLY := Dist01 / 10.0;
    CanJump := Dist01 <= Universe.Player.Fuel;

    InfoY += 30;
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), 'SYSTEM DATA');
    InfoY += 24;

    InfoText := Format('Name: %s', [Planet.Name]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Distance: %.1f LY', [DistLY]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Economy: %s', [Universe.GetPlanetEconomy(FSelectedPlanet)]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Government: %s', [Universe.GetPlanetGovernment(FSelectedPlanet)]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Tech Level: %d', [Planet.TechLevel]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Population: %.1f B', [Planet.Population / 8.0]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 22;

    InfoText := Format('Productivity: %d', [Planet.Productivity]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 30;

    if CanJump then
      GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), 'Reachable - press G to jump')
    else
      GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), 'Out of range');
  end
  else
  begin
    InfoY += 30;
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18),
      'Click a planet on the chart');
  end;

  InfoY := OY + Round(FWindowRect.height) - 80;
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), 'CURRENT');
  InfoY += 22;
  InfoText := Universe.GetPlanetName(Universe.GetCurrentPlanetIndex);
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
  InfoY += 22;
  InfoText := Format('Cash: %s CR', [FormatCash(Universe.GetCash)]);
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
end;

procedure TLocalChart.Render;
var
  OX, OY: Integer;
  result: Integer;
begin
  if not FVisible then Exit;

  OX := Round(FWindowRect.x);
  OY := Round(FWindowRect.y);

  result := GuiWindowBox(FWindowRect, 'LOCAL CHART');
  if result = 1 then
  begin
    FVisible := False;
    HideCursor;
    Exit;
  end;

  CalcChartArea;
  DrawChart;
  DrawInfoPanel;
end;

end.
