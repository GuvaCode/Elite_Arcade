unit uGalaxychar;
{$mode ObjFPC}{$H+}
interface
uses
  Classes, SysUtils, raylib, raygui, EliteUniverse, Math;

type
  { TPlanetChar }
  TGalaxyChar = class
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
    FOffsetX: Single;
    FOffsetY: Single;
    FDragging: Boolean;
    FDragStartX: Single;
    FDragStartY: Single;
    FDragOffsetStartX: Single;
    FDragOffsetStartY: Single;

    // Масштабирование
    FZoom: Single;

    // Поиск
    FSearchText: string;
    FSearchResults: array of Integer;
    FSearchResultsCount: Integer;
    FSearchScrollOffset: Integer;
    FSearchActive: Boolean;

    procedure CalcChartArea;
    function GalaxyToScreen(GalX, GalY: Integer; out SX, SY: Single): Boolean;
    function FindNearestPlanet(SX, SY: Single): Integer;
    procedure DrawChart;
    procedure DrawInfoPanel;
    procedure DrawSearchPanel(InfoX, InfoY, PanelW, PanelH: Integer);
    procedure UpdateSearchResults;
    function EconomyColor(Economy: Integer): TColorB;
    function GovernmentColor(Gov: Integer): TColorB;
    function FormatCash(Cash: Integer): string;
    procedure DrawCrosshair(SX, SY: Single; Size: Single; Color: TColorB);
    procedure SetVisible(AValue: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Toggle;
    procedure Update(DeltaTime: Single);
    procedure Render;
    property Visible: Boolean read FVisible write SetVisible;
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
  FZoom := 1.0; // Начальный масштаб 100%
  FSearchText := '';
  FSearchResultsCount := 0;
  FSearchScrollOffset := 0;
  FSearchActive := False;
  SetLength(FSearchResults, GALAXY_SIZE);
  FWindowRect := RectangleCreate(
    (GetScreenWidth - 800) div 2,
    (GetScreenHeight - 600) div 2,
    800, 600
  );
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

procedure TGalaxyChar.Update(DeltaTime: Single);
begin
end;

function TGalaxyChar.FormatCash(Cash: Integer): string;
begin
  Result := FormatFloat('0.0', Cash / 10.0);
end;

function TGalaxyChar.EconomyColor(Economy: Integer): TColorB;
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

function TGalaxyChar.GovernmentColor(Gov: Integer): TColorB;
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

procedure TGalaxyChar.CalcChartArea;
begin
  FChartLeft := Round(FWindowRect.x) + 10;
  FChartTop := Round(FWindowRect.y) + 38;
  FChartW := 480;
  FChartH := Round(FWindowRect.height) - 50;

  // Масштаб рассчитывается с учетом FZoom (0.5 - 5.0)
  FScaleX := FChartW / (256.0 * FZoom);
  FScaleY := FChartH / (256.0 * FZoom);
end;

function TGalaxyChar.GalaxyToScreen(GalX, GalY: Integer; out SX, SY: Single): Boolean;
var
  DX, DY: Single;
begin
  DX := GalX * FScaleX + FOffsetX;
  DY := GalY * FScaleY + FOffsetY;
  SX := FChartLeft + DX;
  SY := FChartTop + DY;
  Result := (SX >= FChartLeft - 20) and (SX <= FChartLeft + FChartW + 20) and
            (SY >= FChartTop - 20) and (SY <= FChartTop + FChartH + 20);
end;

function TGalaxyChar.FindNearestPlanet(SX, SY: Single): Integer;
var
  i, BestIdx: Integer;
  BestDist, D: Single;
  ScrX, ScrY: Single;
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

procedure TGalaxyChar.DrawCrosshair(SX, SY: Single; Size: Single; Color: TColorB);
begin
  DrawLine(Trunc(SX - Size), Trunc(SY), Trunc(SX + Size), Trunc(SY), Color);
  DrawLine(Trunc(SX), Trunc(SY - Size), Trunc(SX), Trunc(SY + Size), Color);
end;

procedure TGalaxyChar.SetVisible(AValue: Boolean);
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
  i: Integer;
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

procedure TGalaxyChar.DrawSearchPanel(InfoX, InfoY, PanelW, PanelH: Integer);
var
  SearchRect: TRectangle;
  SearchTextBuf: array[0..255] of AnsiChar;
  i, DisplayCount: Integer;
  ItemH: Integer;
  PlanetIdx: Integer;
  PlanetName: string;
  MousePos: TVector2;
  ItemRect: TRectangle;
  Dist01: Integer;
  DistLY: Single;
  CurrentSearchText: string;
begin
  ItemH := 20;

  // Поле ввода для поиска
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

    // Прокрутка списка работает ТОЛЬКО если курсор над списком
    if CheckCollisionPointRec(MousePos, RectangleCreate(InfoX, InfoY, PanelW, DisplayCount * ItemH)) then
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

      GuiLabel(RectangleCreate(InfoX + 5, InfoY + i * ItemH, PanelW - 60, ItemH), PChar(PlanetName));
      GuiLabel(RectangleCreate(InfoX + PanelW - 60, InfoY + i * ItemH, 60, ItemH), PChar(Format('%.1f LY', [DistLY])));
    end;

    if FSearchResultsCount > DisplayCount then
    begin
      GuiLabel(RectangleCreate(InfoX, InfoY + DisplayCount * ItemH + 5, PanelW, 18),
        PChar(Format('Scroll: %d/%d', [FSearchScrollOffset + 1, FSearchResultsCount - DisplayCount + 1])));
    end;
  end
  else if Length(FSearchText) > 0 then
  begin
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), 'No systems found');
  end;
end;

procedure TGalaxyChar.DrawChart;
var
  i: Integer;
  P: TPlanet;
  SX, SY: Single;
  CurSX, CurSY: Single;
  MousePos: TVector2;
  NameStr: string;
  TextSize: TVector2;
  DotColor: TColorB;
  BlobSize: Single;
  PanelRect: TRectangle;
  PX, PY, PW, PH: Integer;

  // Переменные для зума
  Wheel: Single;
  OldScaleX, OldScaleY: Single;
  MouseGalX, MouseGalY: Single;
begin
  PX := Round(FWindowRect.x) + 10;
  PY := Round(FWindowRect.y) + 38;
  PW := 490;
  PH := Round(FWindowRect.height) - 50;
  PanelRect := RectangleCreate(PX, PY, PW, PH);
  GuiPanel(PanelRect, 'GALAXY MAP');

  FChartLeft := PX + 4;
  FChartTop := PY + 28;
  FChartW := PW - 8;
  FChartH := PH - 32;

  BeginScissorMode(FChartLeft, FChartTop, FChartW, FChartH);

  MousePos := GetMousePosition;

  // === ОБРАБОТКА ЗУМА КОЛЕСОМ МЫШИ (только над картой) ===
  if CheckCollisionPointRec(MousePos, RectangleCreate(FChartLeft, FChartTop, FChartW, FChartH)) then
  begin
    Wheel := GetMouseWheelMove;
    if Wheel <> 0 then
    begin
      OldScaleX := FScaleX;
      OldScaleY := FScaleY;

      // Изменяем зум (шаг 0.25, пределы 0.5 - 5.0)
      FZoom := FZoom + Wheel * 0.25;
      if FZoom < 0.5 then FZoom := 0.5;
      if FZoom > 5.0 then FZoom := 5.0;

      CalcChartArea; // Пересчитываем FScaleX и FScaleY

      // Корректируем смещение, чтобы зум происходил в точку курсора
      MouseGalX := (MousePos.x - FChartLeft - FOffsetX) / OldScaleX;
      MouseGalY := (MousePos.y - FChartTop - FOffsetY) / OldScaleY;

      FOffsetX := MousePos.x - FChartLeft - MouseGalX * FScaleX;
      FOffsetY := MousePos.y - FChartTop - MouseGalY * FScaleY;
    end;
  end;

  // Начало перетаскивания (ПРАВАЯ кнопка мыши)
  if IsMouseButtonPressed(MOUSE_RIGHT_BUTTON) then
  begin
    if CheckCollisionPointRec(MousePos, RectangleCreate(FChartLeft, FChartTop, FChartW, FChartH)) then
    begin
      FDragging := True;
      FDragStartX := MousePos.x;
      FDragStartY := MousePos.y;
      FDragOffsetStartX := FOffsetX;
      FDragOffsetStartY := FOffsetY;
    end;
  end;

  // Процесс перетаскивания
  if FDragging and IsMouseButtonDown(MOUSE_RIGHT_BUTTON) then
  begin
    FOffsetX := FDragOffsetStartX + (MousePos.x - FDragStartX);
    FOffsetY := FDragOffsetStartY + (MousePos.y - FDragStartY);
  end;

  // Конец перетаскивания
  if IsMouseButtonReleased(MOUSE_RIGHT_BUTTON) then
  begin
    FDragging := False;
  end;

  // Рисуем все планеты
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

    if (i = FSelectedPlanet) or (i = FHoverPlanet) or (i = Universe.GetCurrentPlanetIndex) then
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

  // Обработка мыши для выбора планеты (ЛЕВАЯ кнопка, только если не перетаскиваем)
  if not FDragging then
  begin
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
  OX, OY, InfoX, InfoY, PanelW, PanelH: Integer;
  Planet: TPlanet;
  InfoText: string;
  PanelRect: TRectangle;
  SearchPanelHeight: Integer;
begin
  OX := Round(FWindowRect.x);
  OY := Round(FWindowRect.y);
  PanelW := Round(FWindowRect.width) - 490 - 30;
  PanelH := Round(FWindowRect.height) - 50;
  InfoX := OX + 490 + 20;
  InfoY := OY + 38;

  PanelRect := RectangleCreate(InfoX, InfoY, PanelW, PanelH);
  GuiPanel(PanelRect, 'SYSTEM INFO');

  InfoY += 28;
  InfoX += 10;
  PanelW -= 20;

  // 1. Панель поиска с фиксированной компактной высотой (220 пикселей)
  SearchPanelHeight := 240;
  DrawSearchPanel(InfoX, InfoY, PanelW, SearchPanelHeight);

  // 2. Панель информации располагается СТРОГО ПОД поиском
  InfoY := InfoY + SearchPanelHeight + 30; // 10px отступ

  GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), '--- SELECTED SYSTEM ---');
  InfoY += 22;

  if FSelectedPlanet >= 0 then
  begin
    Planet := Universe.GetPlanet(FSelectedPlanet);

    InfoText := Format('Name: %s', [Planet.Name]);
    GuiLabel(RectangleCreate(InfoX, InfoY, PanelW, 18), PChar(InfoText));
    InfoY += 20;

    InfoText := Format('Distance: %.1f LY', [Universe.DistanceBetween(Universe.GetCurrentPlanetIndex, FSelectedPlanet) / 10.0]);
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

  // 3. Текущая система и деньги всегда прижаты к низу окна
  InfoY := OY + Round(FWindowRect.height) - 85;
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
  OX, OY: Integer;
  result: Integer;
begin
  if not FVisible then Exit;

  OX := Round(FWindowRect.x);
  OY := Round(FWindowRect.y);
  result := GuiWindowBox(FWindowRect, 'GALAXY CHART');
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
