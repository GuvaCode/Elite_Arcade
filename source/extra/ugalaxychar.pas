unit uGalaxychar;
{$mode ObjFPC}{$H+}
interface

uses
  Classes, SysUtils, raylib, raygui, EliteUniverse, Math;

type
  // === ДОБАВЛЕННЫЙ ТИП ДЛЯ ДИНАМИЧЕСКОГО МАССИВА ===
  TIntegerArray = array of integer;

  { TGalaxyChar }
  TGalaxyChar = class
  private
    FVisible: boolean;
    FWindowRect: TRectangle;
    FSelectedPlanet: integer;
    FHoverPlanet: integer;
    FChartLeft: integer;
    FChartTop: integer;
    FChartW: integer;
    FChartH: integer;
    FScaleX: single;
    FScaleY: single;
    FOffsetX: single;
    FOffsetY: single;
    FDragging: boolean;
    FDragStartX: single;
    FDragStartY: single;
    FDragOffsetStartX: single;
    FDragOffsetStartY: single;
    // Масштабирование
    FZoom: single;
    // Поиск
    FSearchText: string;
    FSearchResults: array of integer;
    FSearchResultsCount: integer;
    FSearchScrollOffset: integer;
    FSearchActive: boolean;
    // Маршрут
    FRoute: TIntegerArray;
    FLastSelectedPlanet: integer;
    procedure CalcChartArea;
    function GalaxyToScreen(GalX, GalY: integer; out SX, SY: single): boolean;
    function FindNearestPlanet(SX, SY: single): integer;
    procedure DrawChart;
    procedure DrawInfoPanel;
    procedure DrawSearchPanel(InfoX, InfoY, PanelW, PanelH: integer);
    procedure UpdateSearchResults;
    function EconomyColor(Economy: integer): TColorB;
    function GovernmentColor(Gov: integer): TColorB;
    function FormatCash(Cash: integer): string;
    procedure DrawCrosshair(SX, SY: single; Size: single; Color: TColorB);
    procedure SetVisible(AValue: boolean);
    function CalculateRoute(StartIdx, EndIdx: integer): TIntegerArray;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Toggle;
    procedure Update(DeltaTime: single);
    procedure Render;
    property Visible: boolean read FVisible write SetVisible;
  end;

implementation

uses global;

constructor TGalaxyChar.Create;
begin
  inherited Create;
  FVisible := False;
  FSelectedPlanet := -1;
  FHoverPlanet := -1;
  FOffsetX := 0;
  FOffsetY := 0;
  FDragging := False;
  FZoom := 1.0;
  FSearchText := '';
  FSearchResultsCount := 0;
  FSearchScrollOffset := 0;
  FSearchActive := False;
  SetLength(FSearchResults, GALAXY_SIZE);
  FLastSelectedPlanet := -2;
  SetLength(FRoute, 0);
  FWindowRect := RectangleCreate((GetScreenWidth - 800) div 2,
    (GetScreenHeight - 600) div 2, 800, 600);
end;

destructor TGalaxyChar.Destroy;
begin
  inherited Destroy;
end;

procedure TGalaxyChar.Toggle;
begin
  FVisible := not FVisible;
  if FVisible then
    ShowCursor
  else
    HideCursor;
end;

procedure TGalaxyChar.Update(DeltaTime: single);
begin
end;

function TGalaxyChar.FormatCash(Cash: integer): string;
begin
  Result := FormatFloat('0.0', Cash / 10.0);
end;

function TGalaxyChar.EconomyColor(Economy: integer): TColorB;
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

function TGalaxyChar.GovernmentColor(Gov: integer): TColorB;
const
  GovColors: array[0..7] of TColorB = (
    (R: 128; G: 0; B: 178; A: 255),
    (R: 178; G: 128; B: 77; A: 255),
    (R: 0; G: 255; B: 77; A: 255),
    (R: 255; G: 204; B: 26; A: 255),
    (R: 255; G: 0; B: 0; A: 255),
    (R: 26; G: 128; B: 255; A: 255),
    (R: 178; G: 178; B: 178; A: 255),
    (R: 178; G: 255; B: 255; A: 255));
begin
  if (Gov >= 0) and (Gov <= 7) then
    Result := GovColors[Gov]
  else
    Result := WHITE;
end;

procedure TGalaxyChar.CalcChartArea;
begin
  FChartLeft := Round(FWindowRect.x) + 10;
  FChartTop := Round(FWindowRect.y) + 38;
  FChartW := 480;
  FChartH := Round(FWindowRect.Height) - 50;
  FScaleX := FChartW / (256.0 * FZoom);
  FScaleY := FChartH / (256.0 * FZoom);
end;

function TGalaxyChar.GalaxyToScreen(GalX, GalY: integer; out SX, SY: single): boolean;
var
  DX, DY: single;
begin
  DX := GalX * FScaleX + FOffsetX;
  DY := GalY * FScaleY + FOffsetY;
  SX := FChartLeft + DX;
  SY := FChartTop + DY;
  Result := (SX >= FChartLeft - 20) and (SX <= FChartLeft + FChartW + 20) and
    (SY >= FChartTop - 20) and (SY <= FChartTop + FChartH + 20);
end;

function TGalaxyChar.FindNearestPlanet(SX, SY: single): integer;
var
  i, BestIdx: integer;
  BestDist, D: single;
  ScrX, ScrY: single;
  P: TPlanet;
begin
  BestIdx := -1;
  BestDist := 15.0;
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

procedure TGalaxyChar.DrawCrosshair(SX, SY: single; Size: single; Color: TColorB);
begin
  DrawLine(Trunc(SX - Size), Trunc(SY), Trunc(SX + Size), Trunc(SY), Color);
  DrawLine(Trunc(SX), Trunc(SY - Size), Trunc(SX), Trunc(SY + Size), Color);
end;

procedure TGalaxyChar.SetVisible(AValue: boolean);
begin
  if FVisible = AValue then Exit;
  FVisible := AValue;
  if FVisible then
    ShowCursor
  else
    HideCursor;
end;

procedure TGalaxyChar.UpdateSearchResults;
var
  i: integer;
  UpperSearch: string;
  P: TPlanet;
begin
  FSearchResultsCount := 0;
  if Length(FSearchText) = 0 then
    Exit;
  UpperSearch := UpperCase(FSearchText);
  for i := 0 to GALAXY_SIZE - 1 do
  begin
    P := Universe.GetPlanet(i);
    if Pos(UpperSearch, UpperCase(P.Name)) > 0 then
    begin
      if FSearchResultsCount < Length(FSearchResults) then
      begin
        FSearchResults[FSearchResultsCount] := i;
        Inc(FSearchResultsCount);
      end;
    end;
  end;
end;

procedure TGalaxyChar.DrawSearchPanel(InfoX, InfoY, PanelW, PanelH: integer);
var
  SearchRect: TRectangle;
  SearchTextBuf: array[0..255] of ansichar;
  i, DisplayCount: integer;
  ItemH: integer;
  PlanetIdx: integer;
  PlanetName: string;
  MousePos: TVector2;
  ItemRect: TRectangle;
  Dist01: integer;
  DistLY: single;
  CurrentSearchText: string;
begin
  ItemH := 20;
  SearchRect := RectangleCreate(InfoX, InfoY, PanelW, 24);
  MousePos := GetMousePosition;
  if IsMouseButtonPressed(MOUSE_LEFT_BUTTON) then
  begin
    if CheckCollisionPointRec(MousePos, SearchRect) then
      FSearchActive := True
    else
      FSearchActive := False;
  end;
  StrPCopy(SearchTextBuf, FSearchText);
  if GuiTextBox(SearchRect, @SearchTextBuf[0], 255, FSearchActive) <> 0 then
  begin
    FSearchText := StrPas(@SearchTextBuf[0]);
    UpdateSearchResults;
    FSearchScrollOffset := 0;
  end;
  if FSearchActive then
  begin
    CurrentSearchText := StrPas(@SearchTextBuf[0]);
    if FSearchText <> CurrentSearchText then
    begin
      FSearchText := CurrentSearchText;
      UpdateSearchResults;
      FSearchScrollOffset := 0;
    end;
  end;
  InfoY += 30;
  if FSearchResultsCount > 0 then
  begin
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18),
      PChar(Format('Found: %d systems', [FSearchResultsCount])));
    InfoY += 22;
    DisplayCount := (PanelH - 60) div ItemH;
    if DisplayCount < 1 then DisplayCount := 1;
    if DisplayCount > FSearchResultsCount then
      DisplayCount := FSearchResultsCount;
    if CheckCollisionPointRec(MousePos, RectangleCreate(InfoX, InfoY,
      PanelW, DisplayCount * ItemH)) then
    begin
      FSearchScrollOffset := FSearchScrollOffset - Round(GetMouseWheelMove);
      if FSearchScrollOffset < 0 then FSearchScrollOffset := 0;
      if FSearchScrollOffset > FSearchResultsCount - DisplayCount then
        FSearchScrollOffset := FSearchResultsCount - DisplayCount;
      if FSearchScrollOffset < 0 then FSearchScrollOffset := 0;
    end;
    for i := 0 to DisplayCount - 1 do
    begin
      PlanetIdx := FSearchResults[i + FSearchScrollOffset];
      PlanetName := Universe.GetPlanetName(PlanetIdx);
      Dist01 := Universe.DistanceBetween(Universe.GetCurrentPlanetIndex, PlanetIdx);
      DistLY := Dist01 / 10.0;
      ItemRect := RectangleCreate(InfoX, InfoY + i * ItemH, PanelW, ItemH);
      if CheckCollisionPointRec(MousePos, ItemRect) then
      begin
        DrawRectangleRec(ItemRect, ColorCreate(60, 60, 60, 100));
        if IsMouseButtonPressed(MOUSE_LEFT_BUTTON) then
          FSelectedPlanet := PlanetIdx;
      end;
      if PlanetIdx = FSelectedPlanet then
        DrawRectangleRec(ItemRect, ColorCreate(80, 80, 120, 150));
      GuiLabel(RectangleCreate(InfoX + 5, InfoY + i * ItemH, PanelW - 60, ItemH),
        PChar(PlanetName));
      GuiLabel(RectangleCreate(InfoX + PanelW - 60, InfoY + i * ItemH, 60, ItemH),
        PChar(Format('%.1f LY', [DistLY])));
    end;
    if FSearchResultsCount > DisplayCount then
    begin
      GuiLabel(RectangleCreate(InfoX, InfoY + DisplayCount * ItemH + 5, PanelW, 18),
        PChar(Format('Scroll: %d/%d', [FSearchScrollOffset + 1, FSearchResultsCount -
        DisplayCount + 1])));
    end;
  end
  else if Length(FSearchText) > 0 then
  begin
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), 'No systems found');
  end;
end;

function TGalaxyChar.CalculateRoute(StartIdx, EndIdx: integer): TIntegerArray;
var
  Queue: array of integer;
  Visited: array[0..GALAXY_SIZE - 1] of boolean;
  Parent: array[0..GALAXY_SIZE - 1] of integer;
  Head, Tail, Current, i: integer;
  Dist: integer;
  Path: TIntegerArray;
begin
  SetLength(Result, 0);
  if (StartIdx < 0) or (EndIdx < 0) or (StartIdx = EndIdx) then Exit;

  SetLength(Queue, GALAXY_SIZE);
  FillChar(Visited, SizeOf(Visited), 0);
  for i := 0 to GALAXY_SIZE - 1 do
    Parent[i] := -1;

  Head := 0;
  Tail := 0;
  Queue[Tail] := StartIdx;
  Inc(Tail);
  Visited[StartIdx] := True;

  // Поиск в ширину (BFS)
  while Head < Tail do
  begin
    Current := Queue[Head];
    Inc(Head);

    if Current = EndIdx then
      Break;

    // Все прыжки ограничены максимальным запасом топлива 7.0 LY
    for i := 0 to GALAXY_SIZE - 1 do
    begin
      if not Visited[i] then
      begin
        Dist := Universe.DistanceBetween(Current, i);
        if Dist <= MAX_FUEL then
        begin
          Visited[i] := True;
          Parent[i] := Current;
          Queue[Tail] := i;
          Inc(Tail);
        end;
      end;
    end;
  end;

  // Если путь не найден
  if not Visited[EndIdx] then
    Exit;

  // Восстанавливаем путь от конца к началу
  Current := EndIdx;
  SetLength(Path, 0);
  while Current <> -1 do
  begin
    SetLength(Path, Length(Path) + 1);
    Path[High(Path)] := Current;
    Current := Parent[Current];
  end;

  // Переворачиваем массив
  for i := 0 to (Length(Path) div 2) - 1 do
  begin
    Current := Path[i];
    Path[i] := Path[High(Path) - i];
    Path[High(Path) - i] := Current;
  end;

  Result := Path;
end;

procedure TGalaxyChar.DrawChart;
var
  i: integer;
  P: TPlanet;
  SX, SY: single;
  CurSX, CurSY: single;
  MousePos: TVector2;
  NameStr: string;
  TextSize: TVector2;
  DotColor: TColorB;
  BlobSize: single;
  PanelRect: TRectangle;
  PX, PY, PW, PH: integer;
  Wheel: single;
  OldScaleX, OldScaleY: single;
  MouseGalX, MouseGalY: single;
begin
  PX := Round(FWindowRect.x) + 10;
  PY := Round(FWindowRect.y) + 38;
  PW := 490;
  PH := Round(FWindowRect.Height) - 50;
  PanelRect := RectangleCreate(PX, PY, PW, PH);
  GuiPanel(PanelRect, 'GALAXY MAP');
  FChartLeft := PX + 4;
  FChartTop := PY + 28;
  FChartW := PW - 8;
  FChartH := PH - 32;
  BeginScissorMode(FChartLeft, FChartTop, FChartW, FChartH);
  MousePos := GetMousePosition;
  if CheckCollisionPointRec(MousePos, RectangleCreate(FChartLeft,
    FChartTop, FChartW, FChartH)) then
  begin
    Wheel := GetMouseWheelMove;
    if Wheel <> 0 then
    begin
      OldScaleX := FScaleX;
      OldScaleY := FScaleY;
      FZoom := FZoom + Wheel * 0.25;
      if FZoom < 0.5 then FZoom := 0.5;
      if FZoom > 5.0 then FZoom := 5.0;
      CalcChartArea;
      MouseGalX := (MousePos.x - FChartLeft - FOffsetX) / OldScaleX;
      MouseGalY := (MousePos.y - FChartTop - FOffsetY) / OldScaleY;
      FOffsetX := MousePos.x - FChartLeft - MouseGalX * FScaleX;
      FOffsetY := MousePos.y - FChartTop - MouseGalY * FScaleY;
    end;
  end;
  if IsMouseButtonPressed(MOUSE_RIGHT_BUTTON) then
  begin
    if CheckCollisionPointRec(MousePos, RectangleCreate(FChartLeft,
      FChartTop, FChartW, FChartH)) then
    begin
      FDragging := True;
      FDragStartX := MousePos.x;
      FDragStartY := MousePos.y;
      FDragOffsetStartX := FOffsetX;
      FDragOffsetStartY := FOffsetY;
    end;
  end;
  if FDragging and IsMouseButtonDown(MOUSE_RIGHT_BUTTON) then
  begin
    FOffsetX := FDragOffsetStartX + (MousePos.x - FDragStartX);
    FOffsetY := FDragOffsetStartY + (MousePos.y - FDragStartY);
  end;
  if IsMouseButtonReleased(MOUSE_RIGHT_BUTTON) then
  begin
    FDragging := False;
  end;

  // === ОТРИСОВКА МАРШРУТА СЕРЫМИ ЛИНИЯМИ ===
  if Length(FRoute) > 1 then
  begin
    for i := 0 to High(FRoute) - 1 do
    begin
      if GalaxyToScreen(Universe.GetPlanet(FRoute[i]).X,
        Universe.GetPlanet(FRoute[i]).Y, SX, SY) and GalaxyToScreen(
        Universe.GetPlanet(FRoute[i + 1]).X, Universe.GetPlanet(FRoute[i + 1]).Y, CurSX, CurSY) then
      begin
        DrawLine(Trunc(SX), Trunc(SY), Trunc(CurSX), Trunc(CurSY),
          ColorCreate(150, 150, 150, 200));
      end;
    end;
  end;

  for i := 0 to GALAXY_SIZE - 1 do
  begin
    P := Universe.GetPlanet(i);
    if not GalaxyToScreen(P.X, P.Y, SX, SY) then
      Continue;
    DotColor := EconomyColor(P.Economy);
    BlobSize := 2.0;
    if (i = FSelectedPlanet) or (i = FHoverPlanet) then
      BlobSize := 4.0;
    if i = Universe.GetCurrentPlanetIndex then
    begin
      BlobSize := 5.0;
      DrawCircle(Trunc(SX), Trunc(SY), BlobSize + 2, ColorCreate(0, 255, 0, 100));
      DrawCircle(Trunc(SX), Trunc(SY), BlobSize, DotColor);
    end
    else
    begin
      DrawCircle(Trunc(SX), Trunc(SY), BlobSize, DotColor);
    end;
    if (i = FSelectedPlanet) or (i = FHoverPlanet) or
      (i = Universe.GetCurrentPlanetIndex) then
    begin
      NameStr := Universe.GetPlanetName(i);
      TextSize := MeasureTextEx(GameFont, PChar(NameStr), FONT_SIZE, 1);
      DrawTextEx(GameFont, PChar(NameStr),
        Vector2Create(SX + 10, SY - TextSize.y / 2),
        FONT_SIZE, 1, ColorCreate(255, 255, 200, 255));
    end;
  end;
  P := Universe.GetPlanet(Universe.GetCurrentPlanetIndex);
  if GalaxyToScreen(P.X, P.Y, CurSX, CurSY) then
    DrawCrosshair(CurSX, CurSY, 10, GREEN);
  if not FDragging then
  begin
    if CheckCollisionPointRec(MousePos, RectangleCreate(FChartLeft,
      FChartTop, FChartW, FChartH)) then
    begin
      FHoverPlanet := FindNearestPlanet(MousePos.x, MousePos.y);
    end
    else
      FHoverPlanet := -1;
    if IsMouseButtonPressed(MOUSE_LEFT_BUTTON) then
    begin
      if CheckCollisionPointRec(MousePos, RectangleCreate(FChartLeft,
        FChartTop, FChartW, FChartH)) then
      begin
        if (FHoverPlanet >= 0) then
          FSelectedPlanet := FHoverPlanet
        else
          FSelectedPlanet := -1;
      end;
    end;
  end
  else
  begin
    FHoverPlanet := -1;
  end;
  EndScissorMode;
end;

procedure TGalaxyChar.DrawInfoPanel;
var
  OX, OY, InfoX, InfoY, PanelW, PanelH: integer;
  Planet: TPlanet;
  InfoText: string;
  PanelRect: TRectangle;
  SearchPanelHeight: integer;
begin
  OX := Round(FWindowRect.x);
  OY := Round(FWindowRect.y);
  PanelW := Round(FWindowRect.Width) - 490 - 30;
  PanelH := Round(FWindowRect.Height) - 50;
  InfoX := OX + 490 + 20;
  InfoY := OY + 38;
  PanelRect := RectangleCreate(InfoX, InfoY, PanelW, PanelH);
  GuiPanel(PanelRect, 'SYSTEM INFO');
  InfoY += 28;
  InfoX += 10;
  PanelW -= 20;
  SearchPanelHeight := 240;
  DrawSearchPanel(InfoX, InfoY, PanelW, SearchPanelHeight);
  InfoY := InfoY + SearchPanelHeight + 30;
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), '--- SELECTED SYSTEM ---');
  InfoY += 22;
  if FSelectedPlanet >= 0 then
  begin
    Planet := Universe.GetPlanet(FSelectedPlanet);
    InfoText := Format('Name: %s', [Planet.Name]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 20;
    InfoText := Format('Distance: %.1f LY',
      [Universe.DistanceBetween(Universe.GetCurrentPlanetIndex, FSelectedPlanet) / 10.0]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 20;
    InfoText := Format('Economy: %s', [Universe.GetPlanetEconomy(FSelectedPlanet)]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 20;
    InfoText := Format('Government: %s', [Universe.GetPlanetGovernment(FSelectedPlanet)]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 20;
    InfoText := Format('Tech Level: %d', [Planet.TechLevel]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 20;
    InfoText := Format('Population: %.1f B', [Planet.Population / 8.0]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 20;
    InfoText := Format('Productivity: %d', [Planet.Productivity]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
  end
  else
  begin
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), 'No system selected.');
    InfoY += 20;
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), 'Click a planet on the map');
    InfoY += 20;
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), 'or use the search above.');
  end;
  InfoY := OY + Round(FWindowRect.Height) - 85;
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), '--- CURRENT SYSTEM ---');
  InfoY += 20;
  InfoText := Universe.GetPlanetName(Universe.GetCurrentPlanetIndex);
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
  InfoY += 20;
  InfoText := Format('Cash: %s CR', [FormatCash(Universe.GetCash)]);
  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
end;

procedure TGalaxyChar.Render;
var
  OX, OY: integer;
  Result: integer;
begin
  if not FVisible then Exit;

  // Пересчет маршрута при изменении выбора
  if FSelectedPlanet <> FLastSelectedPlanet then
  begin
    FLastSelectedPlanet := FSelectedPlanet;
    if FSelectedPlanet >= 0 then
      FRoute := CalculateRoute(Universe.GetCurrentPlanetIndex, FSelectedPlanet)
    else
      SetLength(FRoute, 0);
  end;

  OX := Round(FWindowRect.x);
  OY := Round(FWindowRect.y);
  Result := GuiWindowBox(FWindowRect, 'GALAXY CHART');
  if Result = 1 then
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
