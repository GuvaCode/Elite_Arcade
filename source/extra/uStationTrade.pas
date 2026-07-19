unit uStationTrade;

{$mode ObjFPC}{$H+}

interface

uses
  Classes, SysUtils, raylib, raygui, global, EliteUniverse;

const
  TRADE_TAB_MARKET = 0;
  TRADE_TAB_FUEL = 1;
  TRADE_TAB_STATUS = 2;
  TRADE_TAB_SHIPYARD = 3;

  PANEL_W = 800;
  PANEL_H = 600;

  STATION_SOUND_COUNT = 5;
  StationSoundFiles: array[0..STATION_SOUND_COUNT - 1] of string = (
    'data/sound/station/bgs-ambi_station1.ogg',
    'data/sound/station/bgs-ambi_station2.ogg',
    'data/sound/station/bgs-ambi_station3.ogg',
    'data/sound/station/bgs-ambi_station4.ogg',
    'data/sound/station/bgs-ambi_station5.ogg'
  );

type
  TStationTradeScreen = class
  private
    FActiveTab: Integer;
    FSelectedGood: Integer;
    FBuyAmount: Integer;
    FSellAmount: Integer;
    FMarketListStr: string;
    FCargoListStr: string;
    FScrollIndex: Integer;
    FCargoScrollIndex: Integer;
    FStationName: string;
    FBgTexture: TTexture;
    FStationSound: TMusic;
    FSoundIndex: Integer;

    function PX: Integer;
    function PY: Integer;
    procedure DrawBackground;
    procedure DrawMarketTab;
    procedure DrawFuelTab;
    procedure DrawStatusTab;
    procedure DrawShipyardTab;
    procedure BuildMarketList;
    procedure BuildCargoList;
    function FormatPrice(Price: Integer): string;
    function FormatCash(Cash: Integer): string;
  public
    constructor Create(const AStationName: string);
    destructor Destroy; override;
    procedure Update(DeltaTime: Single);
    procedure Render;
  end;

implementation

constructor TStationTradeScreen.Create(const AStationName: string);
begin
  inherited Create;
  FActiveTab := TRADE_TAB_MARKET;
  FSelectedGood := -1;
  FBuyAmount := 1;
  FSellAmount := 1;
  FScrollIndex := 0;
  FCargoScrollIndex := 0;
  FStationName := AStationName;

  FBgTexture := LoadTexture('data/textures/background/Bridge.png');

  FSoundIndex := Random(STATION_SOUND_COUNT);
  FStationSound := LoadMusicStream(PChar(StationSoundFiles[FSoundIndex]));
  SetMusicVolume(FStationSound, 0.4);
  PlayMusicStream(FStationSound);

  BuildMarketList;
  BuildCargoList;
end;

destructor TStationTradeScreen.Destroy;
begin
  StopMusicStream(FStationSound);
  UnloadMusicStream(FStationSound);
  if FBgTexture.Id > 0 then
    UnloadTexture(FBgTexture);
  inherited Destroy;
end;

function TStationTradeScreen.PX: Integer;
begin
  Result := (GetScreenWidth - PANEL_W) div 2;
end;

function TStationTradeScreen.PY: Integer;
begin
  Result := (GetScreenHeight - PANEL_H) div 2;
end;

function TStationTradeScreen.FormatPrice(Price: Integer): string;
begin
  Result := FormatFloat('0.0', Price / 10.0);
end;

function TStationTradeScreen.FormatCash(Cash: Integer): string;
begin
  Result := FormatFloat('0.0', Cash / 10.0);
end;

procedure TStationTradeScreen.BuildMarketList;
var
  i: Integer;
  GName, GUnit: string;
  Price, Qty: Integer;
  Line: string;
begin
  FMarketListStr := '';
  for i := 0 to Universe.GetTradeGoodCount - 1 do
  begin
    GName := Universe.GetTradeGoodName(i);
    GUnit := Universe.GetTradeGoodUnit(i);
    Price := Universe.GetPrice(i);
    Qty := Universe.GetQuantity(i);
    Line := Format('%-14s %5s  %3d  %6s CR',
      [GName, GUnit, Qty, FormatPrice(Price)]);
    if FMarketListStr <> '' then
      FMarketListStr := FMarketListStr + ';' + Line
    else
      FMarketListStr := Line;
  end;
end;

procedure TStationTradeScreen.BuildCargoList;
var
  i: Integer;
  GName, GUnit: string;
  Amount: Integer;
  Line: string;
begin
  FCargoListStr := '';
  for i := 0 to Universe.GetTradeGoodCount - 1 do
  begin
    Amount := Universe.GetCargoAmount(i);
    if Amount > 0 then
    begin
      GName := Universe.GetTradeGoodName(i);
      GUnit := Universe.GetTradeGoodUnit(i);
      Line := Format('%-14s %5s  %3d', [GName, GUnit, Amount]);
      if FCargoListStr <> '' then
        FCargoListStr := FCargoListStr + ';' + Line
      else
        FCargoListStr := Line;
    end;
  end;
  if FCargoListStr = '' then
    FCargoListStr := '(empty)';
end;

procedure TStationTradeScreen.Update(DeltaTime: Single);
begin
  UpdateMusicStream(FStationSound);
  BuildMarketList;
  BuildCargoList;
end;

procedure TStationTradeScreen.DrawBackground;
var
  SourceRect, DestRect: TRectangle;
  ScaleX, ScaleY, Scale: Single;
  DestW, DestH: Integer;
begin
  if FBgTexture.Id = 0 then Exit;

  ScaleX := GetScreenWidth / FBgTexture.Width;
  ScaleY := GetScreenHeight / FBgTexture.Height;
  if ScaleX > ScaleY then
    Scale := ScaleX
  else
    Scale := ScaleY;

  DestW := Round(FBgTexture.Width * Scale);
  DestH := Round(FBgTexture.Height * Scale);

  SourceRect := RectangleCreate(0, 0, FBgTexture.Width, FBgTexture.Height);
  DestRect := RectangleCreate(
    (GetScreenWidth - DestW) div 2,
    (GetScreenHeight - DestH) div 2,
    DestW, DestH
  );

  DrawTexturePro(FBgTexture, SourceRect, DestRect, Vector2Create(0, 0), 0, WHITE);
end;

procedure TStationTradeScreen.DrawMarketTab;
var
  R, BtnR: TRectangle;
  InfoText: string;
  OX, OY, Y, ColW, RightX: Integer;
  GoodName: string;
  Price, Qty, CargoAmt: Integer;
  CanPlayerBuy, CanPlayerSell: Boolean;
begin
  OX := PX;
  OY := PY;
  ColW := (PANEL_W - 40) div 2 - 10;

  Y := OY + 70;
  GuiLabel(RectangleCreate(OX + 16, Y, ColW, 18), 'MARKET');
  Y += 20;
  R := RectangleCreate(OX + 16, Y, ColW, 260);
  if GuiListView(R, PChar(FMarketListStr), @FScrollIndex, @FSelectedGood) >= 0 then
  begin
    if FSelectedGood >= 0 then
    begin
      FBuyAmount := 1;
      FSellAmount := 1;
    end;
  end;

  RightX := OX + 16 + ColW + 20;
  Y := OY + 70;

  if (FSelectedGood >= 0) and (FSelectedGood <= Universe.GetTradeGoodCount - 1) then
  begin
    GoodName := Universe.GetTradeGoodName(FSelectedGood);
    Price := Universe.GetPrice(FSelectedGood);
    Qty := Universe.GetQuantity(FSelectedGood);
    CargoAmt := Universe.GetCargoAmount(FSelectedGood);
    CanPlayerBuy := Universe.CanBuy(FSelectedGood, 1);
    CanPlayerSell := Universe.CanSell(FSelectedGood, 1);

    InfoText := Format('Good: %s', [GoodName]);
    GuiLabel(RectangleCreate(RightX, Y, ColW, 18), PChar(InfoText));
    Y += 22;

    InfoText := Format('Price: %s CR', [FormatPrice(Price)]);
    GuiLabel(RectangleCreate(RightX, Y, ColW, 18), PChar(InfoText));
    Y += 22;

    InfoText := Format('Available: %d', [Qty]);
    GuiLabel(RectangleCreate(RightX, Y, ColW, 18), PChar(InfoText));
    Y += 22;

    InfoText := Format('In Cargo: %d', [CargoAmt]);
    GuiLabel(RectangleCreate(RightX, Y, ColW, 18), PChar(InfoText));
    Y += 28;

    GuiLabel(RectangleCreate(RightX, Y, ColW, 18), 'BUY');
    Y += 20;
    R := RectangleCreate(RightX, Y, ColW - 110, 22);
    GuiSpinner(R, 'Amount:', @FBuyAmount, 1, Qty, True);
    Y += 26;

    BtnR := RectangleCreate(RightX, Y, 110, 28);
    if not CanPlayerBuy then GuiDisable;
    if GuiButton(BtnR, 'Buy') = 1 then
    begin
      Universe.BuyGoods(FSelectedGood, FBuyAmount);
      BuildMarketList;
      BuildCargoList;
    end;
    GuiEnable;
    Y += 38;

    GuiLabel(RectangleCreate(RightX, Y, ColW, 18), 'SELL');
    Y += 20;
    R := RectangleCreate(RightX, Y, ColW - 110, 22);
    GuiSpinner(R, 'Amount:', @FSellAmount, 1, CargoAmt, True);
    Y += 26;

    BtnR := RectangleCreate(RightX, Y, 110, 28);
    if not CanPlayerSell then GuiDisable;
    if GuiButton(BtnR, 'Sell') = 1 then
    begin
      Universe.SellGoods(FSelectedGood, FSellAmount);
      BuildMarketList;
      BuildCargoList;
    end;
    GuiEnable;
  end
  else
  begin
    GuiLabel(RectangleCreate(RightX, Y, ColW, 18),
      'Select a good from the market list');
  end;

  Y := OY + PANEL_H - 150;
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), 'YOUR CARGO');
  Y += 20;
  R := RectangleCreate(OX + 16, Y, PANEL_W - 32, 120);
  GuiListView(R, PChar(FCargoListStr), @FCargoScrollIndex, @FSelectedGood);
end;

procedure TStationTradeScreen.DrawFuelTab;
var
  R, BtnR: TRectangle;
  OX, OY, Y: Integer;
  FuelCost, MaxBuy: Integer;
  FuelAmount: Integer;
  InfoText: string;
begin
  OX := PX;
  OY := PY;
  Y := OY + 70;

  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), 'FUEL STATION');
  Y += 30;

  InfoText := Format('Fuel in tank: %.1f / 7.0 LY', [Universe.GetFuel]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 24;

  InfoText := Format('Cash: %s CR', [FormatCash(Universe.GetCash)]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 30;

  FuelCost := FUEL_COST;
  MaxBuy := MAX_FUEL - Universe.Player.Fuel;
  if MaxBuy > (Universe.GetCash div FuelCost) then
    MaxBuy := Universe.GetCash div FuelCost;
  if MaxBuy < 0 then MaxBuy := 0;

  FuelAmount := MaxBuy;
  R := RectangleCreate(OX + 16, Y, PANEL_W - 220, 22);
  InfoText := Format('%d = %.1f LY = %s CR',
    [FuelAmount, FuelAmount / 10.0, FormatPrice(FuelAmount * FuelCost)]);
  GuiSliderBar(R, 'Fuel (0.1 LY)',
    PChar(InfoText),
    @FuelAmount, 0, MaxBuy);
  Y += 40;

  BtnR := RectangleCreate(OX + 16, Y, 150, 30);
  if MaxBuy <= 0 then GuiDisable;
  if GuiButton(BtnR, 'Buy Fuel') = 1 then
    Universe.BuyFuel(FuelAmount);
  GuiEnable;
  Y += 50;

  InfoText := Format('Cost: %s CR per 0.1 LY', [FormatPrice(FUEL_COST)]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
end;

procedure TStationTradeScreen.DrawStatusTab;
var
  OX, OY, Y: Integer;
  Planet: TPlanet;
  InfoText: string;
begin
  OX := PX;
  OY := PY;
  Y := OY + 70;
  Planet := Universe.GetCurrentPlanet;

  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), 'PILOT STATUS');
  Y += 28;

  InfoText := Format('Cash: %s CR', [FormatCash(Universe.GetCash)]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 22;

  InfoText := Format('Fuel: %.1f / 7.0 LY', [Universe.GetFuel]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 22;

  InfoText := Format('Cargo: %d / %d t', [Universe.GetCargoTotal, Universe.Player.CargoCapacity]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 22;

  InfoText := Format('Galaxy: %d', [Universe.GetGalaxyNumber]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 36;

  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), 'PLANET INFORMATION');
  Y += 24;

  InfoText := Format('Name: %s', [Planet.Name]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 22;

  InfoText := Format('Economy: %s', [Universe.GetPlanetEconomy(Universe.GetCurrentPlanetIndex)]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 22;

  InfoText := Format('Government: %s', [Universe.GetPlanetGovernment(Universe.GetCurrentPlanetIndex)]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 22;

  InfoText := Format('Tech Level: %d', [Planet.TechLevel]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 22;

  InfoText := Format('Population: %.1f billion', [Planet.Population / 8.0]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 22;

  InfoText := Format('Type: %s', [Universe.GetPlanetTypeName(Universe.GetCurrentPlanetIndex)]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
  Y += 22;

  InfoText := Format('Station: %s', [Universe.GetStationTypeName(Universe.GetCurrentPlanetIndex)]);
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), PChar(InfoText));
end;

procedure TStationTradeScreen.DrawShipyardTab;
var
  OX, OY, Y: Integer;
begin
  OX := PX;
  OY := PY;
  Y := OY + 70;

  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), 'SHIPYARD');
  Y += 30;
  GuiLabel(RectangleCreate(OX + 16, Y, PANEL_W - 32, 18), 'Coming soon...');
end;

procedure TStationTradeScreen.Render;
var
  R: TRectangle;
  OX, OY: Integer;
  Tabs: array[0..3] of PAnsiChar;
  TabNames: array[0..3] of string;
  HeaderText: string;
begin
  DrawBackground;

  OX := PX;
  OY := PY;

  DrawRectangle(OX, OY, PANEL_W, PANEL_H, ColorCreate(20, 20, 50, 200));
  DrawRectangleLines(OX, OY, PANEL_W, PANEL_H, ColorCreate(80, 120, 200, 255));

  HeaderText := FStationName + ' - Trading Post';
  GuiSetStyle(DEFAULT, TEXT_ALIGNMENT, TEXT_ALIGN_CENTER);
  GuiLabel(RectangleCreate(OX, OY + 8, PANEL_W, 28), PChar(HeaderText));
  GuiSetStyle(DEFAULT, TEXT_ALIGNMENT, TEXT_ALIGN_LEFT);

  TabNames[0] := 'Market';
  TabNames[1] := 'Fuel';
  TabNames[2] := 'Status';
  TabNames[3] := 'Shipyard';
  Tabs[0] := PAnsiChar(TabNames[0]);
  Tabs[1] := PAnsiChar(TabNames[1]);
  Tabs[2] := PAnsiChar(TabNames[2]);
  Tabs[3] := PAnsiChar(TabNames[3]);

  R := RectangleCreate(OX + 16, OY + 38, PANEL_W - 32, 24);
  if GuiTabBar(R, @Tabs[0], 4, @FActiveTab) >= 0 then
    FSelectedGood := -1;

  case FActiveTab of
    TRADE_TAB_MARKET:   DrawMarketTab;
    TRADE_TAB_FUEL:     DrawFuelTab;
    TRADE_TAB_STATUS:   DrawStatusTab;
    TRADE_TAB_SHIPYARD: DrawShipyardTab;
  end;

  GuiSetStyle(DEFAULT, TEXT_ALIGNMENT, TEXT_ALIGN_CENTER);
  GuiLabel(RectangleCreate(OX, OY + PANEL_H - 26, PANEL_W, 20),
    'Press [E] to undock');
  GuiSetStyle(DEFAULT, TEXT_ALIGNMENT, TEXT_ALIGN_LEFT);
end;

end.
